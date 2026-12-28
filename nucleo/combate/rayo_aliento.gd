## El Aliento de Batis en el agua: un chorro de lava que corre recto hasta topar
## con una nave o con la roca y estalla en ese mismo instante (`choca`). Si no
## topa con nada, se estrecha con la distancia hasta quedar en burbujas. Está
## hecho con las piezas de los demás ataques: la espuma ardiente de las
## explosiones, sus burbujas, sus chispas y el fogonazo de los cañones.
class_name RayoAliento
extends Node3D

## Topó con algo en `punto`, a `distancia` metros de la boca.
signal choca(punto: Vector3, distancia: float)

const SHADER_LAVA := preload("res://nucleo/combate/lava.gdshader")
const SHADER_RESPLANDOR := preload("res://nucleo/combate/resplandor_haz.gdshader")
## Radio del resplandor tenue respecto al del chorro.
const RESPLANDOR := 3.5
## Parte del alcance en la que el chorro empieza a estrecharse.
const INICIO_ESTRECHO := 0.55
## Segundos que sigue saliendo después de topar con algo, y los que tarda en irse
## según haya topado o se haya perdido en el agua.
const T_SOSTEN := 0.7
const T_CIERRE := 0.5
const T_DESHACERSE := 1.1
## Metros entre una bocanada de burbujas y la siguiente, y lo que viven.
const PASO_BURBUJAS := 12.0
const VIDA_BURBUJAS := 5.0
const LUCES := 8

enum Fase { AVANZA, SOSTIENE, CIERRA, FIN }

var arma: AlientoDef
var tirador: Node3D
var bando := 0
var desde := Vector3.ZERO
var direccion := Vector3.FORWARD
var color := Color(1.0, 0.42, 0.1)

var fase := Fase.AVANZA
## Metros desde la boca: hasta dónde ha llegado y desde dónde se ve.
var frente := 0.0
var cola := 0.0
## Si topó con algo (si no, se deshizo en el agua).
var ha_chocado := false

var _t := 0.0
var _t_chispas := 0.0
var _grosor := 1.0
var _mats: Array[ShaderMaterial] = []
var _luces: Array[OmniLight3D] = []
## Se mueve a lo largo del chorro para soltar burbujas y chispas donde toca.
var _sembrador: Node3D
var _sembrado := 0.0
var _sembrado_cierre := 0.0


func _ready() -> void:
	global_position = desde
	look_at(desde + direccion, Vector3.UP if absf(direccion.y) < 0.99 else Vector3.RIGHT)
	var malla := CylinderMesh.new()
	malla.top_radius = 1.0
	malla.bottom_radius = 1.0
	malla.height = 1.0
	malla.radial_segments = 24
	malla.rings = 48
	malla.cap_top = false
	malla.cap_bottom = false
	_capa(malla, SHADER_LAVA).set_shader_parameter("color_nucleo", color)
	# Una línea tenue alrededor del chorro: el agua que brilla a su paso.
	var resplandor := _capa(malla, SHADER_RESPLANDOR)
	resplandor.set_shader_parameter("color", color)
	resplandor.set_shader_parameter("veces", RESPLANDOR)
	resplandor.set_shader_parameter("punta", arma.ancho_haz * 2.5)
	# Luces repartidas por el tramo visible: alumbra todo lo que pasa cerca.
	for i in LUCES:
		var l := EfectosArmas.luz(color, arma.ancho_haz * 4.0, 0.0)
		add_child(l)
		_luces.append(l)
		# Foco visual (no abre más niebla): el rayo alumbra cascos y roca cercanos.
		FocoLuz.seguir(l, 8.0, 2.0, Vector3.ZERO, 1.5, true)
	_sembrador = Node3D.new()
	add_child(_sembrador)
	EfectosArmas.fogonazo(get_parent(), desde, arma.ancho_haz * 1.4, Color(1.0, 0.75, 0.4), arma.ancho_haz * 12.0, 0.5, 10.0, direccion)
	_dibujar()


func _capa(malla: Mesh, shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("alcance", arma.alcance_max)
	mat.set_shader_parameter("radio", arma.ancho_haz * 0.5)
	mat.set_shader_parameter("inicio_estrecho", INICIO_ESTRECHO)
	_mats.append(mat)
	var m := EfectosArmas.malla_sin_sombra(malla, mat)
	# El +Y de la malla, hacia delante. El shader la estira: la caja va a mano.
	m.rotation_degrees.x = -90.0
	var r := arma.ancho_haz * 0.5 * RESPLANDOR
	m.custom_aabb = AABB(Vector3(-r, 0.0, -r), Vector3(r * 2.0, arma.alcance_max + r, r * 2.0))
	add_child(m)
	return mat


## Fracción del ancho que le queda al chorro a `distancia` de la boca. Lo mismo
## que dibuja chorro_aliento.gdshaderinc.
static func grosor_a(distancia: float, alcance: float) -> float:
	return 1.0 - smoothstep(INICIO_ESTRECHO, 1.0, distancia / alcance)


func _process(delta: float) -> void:
	_t += delta
	match fase:
		Fase.AVANZA:
			_avanzar(delta)
		Fase.SOSTIENE:
			_t_chispas -= delta
			if _t_chispas <= 0.0:
				_t_chispas = 0.12
				_chispas(frente, 40)
			if _t >= T_SOSTEN:
				_pasar_a(Fase.CIERRA)
		Fase.CIERRA:
			var k := clampf(_t / (T_CIERRE if ha_chocado else T_DESHACERSE), 0.0, 1.0)
			# La boca deja de empujar: el chorro se afina y su cola corre hacia el
			# final; donde había lava quedan burbujas.
			_grosor = 1.0 - k
			cola = frente * k * k
			while _sembrado_cierre < cola:
				_burbujas(_sembrado_cierre, 16)
				_sembrado_cierre += PASO_BURBUJAS
			if k >= 1.0:
				_pasar_a(Fase.FIN)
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
	var a := desde + direccion * frente
	var hasta := minf(frente + arma.proyectil.velocidad * delta, arma.alcance_max)
	var b := desde + direccion * hasta
	# Lo primero que encuentre en este tramo: la roca o, antes que ella, una nave.
	var punto = RocaBatalla.corte_proyectil(a, b, frente)
	if punto != null:
		b = punto
	var margen := arma.ancho_haz * 0.5 * grosor_a(frente, arma.alcance_max)
	var golpe := ArmamentoNave.choque_segmento(get_tree(), a, b, tirador if is_instance_valid(tirador) else null, bando, margen)
	if not golpe.is_empty():
		punto = golpe.punto
	if punto != null:
		hasta = desde.distance_to(punto)
	while _sembrado < hasta:
		_burbujas(_sembrado, 10)
		_sembrado += PASO_BURBUJAS
	frente = hasta
	if punto != null:
		_chocar(punto)
	elif frente >= arma.alcance_max:
		_pasar_a(Fase.CIERRA)


func _chocar(punto: Vector3) -> void:
	ha_chocado = true
	_pasar_a(Fase.SOSTIENE)
	EfectosArmas.explosion(get_parent(), punto, arma.radio_explosion_a(frente) * 0.75, color,
			arma.radio_luz_a_distancia(frente), arma.duracion_luz_a_distancia(frente))
	Sonidos.tocar(self, punto, arma.proyectil.sonido)
	choca.emit(punto, frente)


func _dibujar() -> void:
	# Al topar entra un poco en lo que toca, para que no quede agua en medio.
	var fin := frente + (arma.ancho_haz * 0.5 if ha_chocado else 0.0)
	for m in _mats:
		m.set_shader_parameter("cola", cola)
		m.set_shader_parameter("frente", maxf(fin, cola + 0.1))
		m.set_shader_parameter("grosor", _grosor)
	var parpadeo := 0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.04)
	for i in LUCES:
		var d := lerpf(cola, frente, float(i) / (LUCES - 1))
		_luces[i].position.z = -d
		_luces[i].light_energy = 6.0 * parpadeo * _grosor * grosor_a(d, arma.alcance_max)


## El agua que hierve a `distancia` de la boca. Donde el chorro ya es más fino
## salen más: es en lo que se está convirtiendo.
func _burbujas(distancia: float, cantidad: int) -> void:
	# Un poco antes o después, para que la estela no salga a bolitas iguales.
	_sembrador.position.z = -maxf(distancia + randf_range(-0.5, 0.5) * PASO_BURBUJAS, 0.0)
	var r := arma.ancho_haz * 0.5
	var queda := grosor_a(distancia, arma.alcance_max)
	var b := EfectosArmas.burbujas_estallido(int(cantidad * (2.0 - queda)), VIDA_BURBUJAS, r * 0.22, color * 0.5 * queda,
			0.7, r, r * 0.9, Vector2(0.2, 0.9), Vector2(0.3, 0.9))
	RafagasParticulas.soltar(_sembrador, b, EfectosArmas.subida_burbujas(b.scale_amount_max))


func _chispas(distancia: float, cantidad: int) -> void:
	_sembrador.position.z = -distancia
	RafagasParticulas.soltar(_sembrador, EfectosArmas.chispas(cantidad, 0.5, arma.ancho_haz * 4.0, arma.ancho_haz * 0.05, color))
