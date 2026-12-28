## El pulso de la Apagavelas en el agua: un anillo índigo con el centro a oscuras
## que se ensancha al avanzar. Avisa de cada nave que atraviesa (`alcanza`), para
## los torpedos y sigue hasta la roca o hasta su alcance. No estalla: se deshace.
class_name PulsoApagavelas
extends Node3D

## Atravesó `nave` a `distancia` metros de la boca. Una vez por nave.
signal alcanza(nave: Node3D, distancia: float)

const SHADER_ANILLO := preload("res://nucleo/combate/anillo_apagavelas.gdshader")
const SHADER_ESTELA := preload("res://nucleo/combate/estela_apagavelas.gdshader")
## Metros de velo oscuro que arrastra el anillo.
const LARGO_ESTELA := 110.0
const T_DESHACERSE := 1.2
## Metros entre una bocanada de burbujas y la siguiente, y lo que viven.
const PASO_BURBUJAS := 40.0
const VIDA_BURBUJAS := 4.0
## Metros por detrás del frente que aún cuentan: una nave que viene de cara se
## colaría entre dos fotogramas.
const HOLGURA := 3.0
const ENERGIA_LUZ := 2.5

enum Fase { AVANZA, SE_DESHACE, FIN }

var arma: ApagavelasDef
var tirador: Node3D
var bando := 0
var desde := Vector3.ZERO
var direccion := Vector3.FORWARD
var color := Color(0.2, 0.13, 1.0)

var fase := Fase.AVANZA
## Metros desde la boca.
var frente := 0.0

var _t := 0.0
var _sembrado := 0.0
## Naves y torpedos que ya atravesó (por id).
var _tocados := {}
var _anillo: Node3D
var _disco: MeshInstance3D
var _estela: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _luces: Array[OmniLight3D] = []


func _ready() -> void:
	global_position = desde
	look_at(desde + direccion, Vector3.UP if absf(direccion.y) < 0.99 else Vector3.RIGHT)
	_anillo = Node3D.new()
	add_child(_anillo)
	var cuadro := QuadMesh.new()
	cuadro.size = Vector2(2.0, 2.0)
	_disco = _capa(cuadro, SHADER_ANILLO)
	var tubo := CylinderMesh.new()
	tubo.top_radius = 1.0
	tubo.bottom_radius = 1.0
	tubo.height = 1.0
	tubo.radial_segments = 48
	tubo.rings = 6
	tubo.cap_top = false
	tubo.cap_bottom = false
	_estela = _capa(tubo, SHADER_ESTELA)
	# El +Y del tubo, hacia delante.
	_estela.rotation_degrees.x = -90.0
	# Poca luz y solo en el borde: una a cada lado, sobre el plano de las naves.
	for i in 2:
		var l := EfectosArmas.luz(color, arma.radio_inicial * 2.0, ENERGIA_LUZ)
		_anillo.add_child(l)
		_luces.append(l)
		FocoLuz.seguir(l, 4.0, 2.0, Vector3.ZERO, 1.0, true)
	EfectosArmas.fogonazo(get_parent(), desde, arma.radio_inicial * 0.6, color.lerp(Color.WHITE, 0.2), arma.luz_fogonazo, 0.5, 4.0, direccion)
	_dibujar()


func _capa(malla: Mesh, shader: Shader) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("color", color)
	_mats.append(mat)
	var m := EfectosArmas.malla_sin_sombra(malla, mat)
	_anillo.add_child(m)
	return m


func _process(delta: float) -> void:
	_t += delta
	match fase:
		Fase.AVANZA:
			_avanzar(delta)
		Fase.SE_DESHACE:
			if _t >= T_DESHACERSE:
				_pasar_a(Fase.FIN)
				_anillo.visible = false
		Fase.FIN:
			# Las burbujas van aparte (RafagasParticulas), salvo sin ráfagas.
			if RafagasParticulas.activo or _t > VIDA_BURBUJAS * 2.0:
				queue_free()
			return
	_dibujar()


func _pasar_a(f: Fase) -> void:
	fase = f
	_t = 0.0


func _avanzar(delta: float) -> void:
	var antes := frente
	var hasta := minf(antes + arma.proyectil.velocidad * delta, arma.alcance_max)
	var roca = RocaBatalla.corte_proyectil(_en_eje(antes), _en_eje(hasta), antes)
	if roca != null:
		hasta = desde.distance_to(roca)
	_atravesar(antes, hasta)
	frente = hasta
	while _sembrado < frente:
		_burbujas(_sembrado)
		_sembrado += PASO_BURBUJAS
	if roca != null or frente >= arma.alcance_max:
		_pasar_a(Fase.SE_DESHACE)


func _en_eje(distancia: float) -> Vector3:
	return desde + direccion * distancia


## Naves y torpedos que el anillo cruza al pasar de `antes` a `hasta` metros.
func _atravesar(antes: float, hasta: float) -> void:
	for n in RejillaEspacial.en_segmento(_en_eje(antes), _en_eje(hasta), arma.radio_a(hasta), RejillaEspacial.Capa.NAVE | RejillaEspacial.Capa.TORPEDO):
		if n == tirador or _tocados.has(n.get_instance_id()):
			continue
		var arm := ArmamentoNave.de(n)
		var torpedo := n as Torpedo
		if arm == null and torpedo == null:
			continue
		if (arm.bando if arm else torpedo.bando) == bando and not ReglasPartida.actual.fuego_amigo:
			continue
		# El punto del casco más cercano al eje del pulso.
		var punto := n.global_position
		if arm:
			var eje := _en_eje((arm.centro_global() - desde).dot(direccion))
			punto = n.global_transform * (n.global_transform.affine_inverse() * eje).clamp(arm.caja.position, arm.caja.end)
		var d := (punto - desde).dot(direccion)
		if d < maxf(antes - HOLGURA, 0.0) or d > hasta or _en_eje(d).distance_to(punto) > arma.radio_a(d):
			continue
		# La roca entre el eje y la nave la protege.
		if not RocaBatalla.libre(_en_eje(d), punto):
			continue
		_tocados[n.get_instance_id()] = true
		if torpedo:
			torpedo.apagar()
		else:
			alcanza.emit(n, d)


func _dibujar() -> void:
	var opacidad := 1.0 if fase == Fase.AVANZA else clampf(1.0 - _t / T_DESHACERSE, 0.0, 1.0)
	# Al deshacerse se abre un poco más, como un aro de humo.
	var r := arma.radio_a(frente) * (1.0 + 0.3 * (1.0 - opacidad))
	var largo := clampf(frente, 0.1, LARGO_ESTELA)
	_anillo.position.z = -frente
	_disco.scale = Vector3(r, r, 1.0)
	_estela.scale = Vector3(r, largo, r)
	_estela.position.z = largo * 0.5
	for m in _mats:
		m.set_shader_parameter("opacidad", opacidad)
	for i in _luces.size():
		_luces[i].position.x = r * (1.0 if i == 0 else -1.0)
		_luces[i].omni_range = r + arma.radio_inicial
		_luces[i].light_energy = ENERGIA_LUZ * opacidad


## El agua removida que deja a `distancia` de la boca: burbujas frías.
func _burbujas(distancia: float) -> void:
	_anillo.position.z = -distancia
	var b := EfectosArmas.burbujas_estallido(16, VIDA_BURBUJAS, 1.4, color * 0.25, 0.8, 10.0, arma.radio_a(distancia) * 0.8, Vector2(0.1, 0.5), Vector2(0.3, 0.9))
	RafagasParticulas.soltar(_anillo, b, EfectosArmas.subida_burbujas(b.scale_amount_max))
