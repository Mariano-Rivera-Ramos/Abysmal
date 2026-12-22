## Campo de luces vivas del Abismo: tapetes de microorganismos, vida pegada a la
## roca o gemas en bruto. Reparte luces pequeñas y puntos que brillan sobre el
## fondo, y las hace latir despacio.
##
## Las reparte el GestorLuces con una parte reservada del presupuesto, así que
## ni frenan la batalla ni se apagan porque haya explosiones. Son decorado: no
## abren la niebla de guerra ni delatan a nadie.
##
## Regla de la biblia (biblia/mundo/abismo.md, ecologia.md): puntos de luz
## localizados, nunca una luz general. Ninguna en las zonas muertas.
@tool
class_name LucesAmbiente
extends Node3D

## Verde: microorganismos de la fumarola. Azul: la poca vida pegada a la roca del
## lado oscuro. Violeta: gemas sin afinar.
enum Tipo { TAPETE_DE_VIDA, VIDA_DE_ROCA, GEMAS_EN_BRUTO }

const COLORES := {
	Tipo.TAPETE_DE_VIDA: Color(0.45, 1.0, 0.35),
	Tipo.VIDA_DE_ROCA: Color(0.5, 0.8, 1.0),
	Tipo.GEMAS_EN_BRUTO: Color(0.65, 0.35, 1.0),
}

@export var tipo := Tipo.TAPETE_DE_VIDA:
	set(v):
		tipo = v
		_pedir()
## Mapa sobre el que se apoyan. Vacío: a la altura de este nodo.
@export var mapa: MapaAbismo:
	set(v):
		mapa = v
		_pedir()
@export_range(1, 200, 1) var cantidad := 20:
	set(v):
		cantidad = v
		_pedir()
## Radio del campo.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var radio := 250.0:
	set(v):
		radio = v
		_pedir()
@export_group("Cada luz")
@export_range(0.0, 200.0, 0.5) var energia := 40.0:
	set(v):
		energia = v
		_pedir()
@export_range(5.0, 300.0, 1.0, "suffix:m") var alcance := 70.0:
	set(v):
		alcance = v
		_pedir()
## Halo en el agua de alrededor.
@export_range(0.0, 10.0, 0.1) var halo := 0.5:
	set(v):
		halo = v
		_pedir()
## Cuánto se apaga en cada latido (0 = luz fija).
@export_range(0.0, 1.0, 0.01) var latido := 0.4
## Puntos que brillan alrededor de cada luz.
@export_range(0, 60, 1) var puntos := 14:
	set(v):
		puntos = v
		_pedir()
@export var semilla := 1:
	set(v):
		semilla = v
		_pedir()

var _luces: Array[OmniLight3D] = []
var _fases := PackedFloat32Array()
var _brillos: MultiMeshInstance3D
var _t := 0.0
var _pedido := false


func _ready() -> void:
	recolocar()
	if mapa and not mapa.regenerado.is_connected(_pedir):
		mapa.regenerado.connect(_pedir)


func _process(delta: float) -> void:
	if latido <= 0.0:
		return
	_t += delta
	for i in _luces.size():
		# Entre 6 y 10 segundos por latido, cada una a su ritmo.
		var onda := 0.5 + 0.5 * sin(_t * (0.63 + 0.4 * fmod(_fases[i], 1.0)) + _fases[i])
		_luces[i].light_energy = energia * (1.0 - latido * onda)


func luces() -> Array[OmniLight3D]:
	return _luces


func _pedir() -> void:
	if is_node_ready() and not _pedido:
		_pedido = true
		recolocar.call_deferred()


## Vuelve a repartir las luces (con la misma semilla, siempre igual).
func recolocar() -> void:
	_pedido = false
	for l in _luces:
		l.queue_free()
	_luces.clear()
	_fases.clear()
	if _brillos:
		_brillos.queue_free()
		_brillos = null
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var color: Color = COLORES[tipo]
	var sitios: Array[Transform3D] = []
	for i in cantidad:
		var p := Vector3.ZERO
		for intento in 8:
			var a := azar.randf() * TAU
			var r := sqrt(azar.randf()) * radio
			p = global_position + Vector3(cos(a) * r, 0.0, sin(a) * r)
			# En el suelo abierto, no en lo alto de las mesetas.
			if mapa == null or mapa.es_navegable(p):
				break
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = energia
		l.omni_range = alcance * azar.randf_range(0.7, 1.3)
		l.omni_attenuation = 1.2
		l.light_specular = 0.2
		l.light_volumetric_fog_energy = halo
		l.shadow_enabled = false
		add_child(l, false, Node.INTERNAL_MODE_BACK)
		l.global_position = _sobre_el_fondo(p, alcance * 0.2)
		_luces.append(l)
		_fases.append(azar.randf() * TAU)
		if not Engine.is_editor_hint():
			GestorLuces.registrar(l, 1.0, true)
		for k in puntos:
			var b := azar.randf() * TAU
			var d := azar.randf() * alcance * 0.5
			var s := azar.randf_range(0.6, 2.0)
			var q := _sobre_el_fondo(p + Vector3(cos(b) * d, 0.0, sin(b) * d), s * 0.5)
			sitios.append(Transform3D(Basis.from_scale(Vector3.ONE * s), q - global_position))
	if not sitios.is_empty():
		_crear_brillos(sitios, color)


func _sobre_el_fondo(p: Vector3, altura: float) -> Vector3:
	var suelo := mapa.altura_en(p) if mapa else global_position.y
	return Vector3(p.x, (global_position.y if is_nan(suelo) else suelo) + altura, p.z)


## Todos los puntos del campo en una sola llamada de dibujo.
func _crear_brillos(sitios: Array[Transform3D], color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = Atmosfera._textura_punto()
	mat.albedo_color = Color(color.r * 2.0, color.g * 2.0, color.b * 2.0)
	var quad := QuadMesh.new()
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, sitios[i])
	_brillos = MultiMeshInstance3D.new()
	_brillos.multimesh = mm
	_brillos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_brillos, false, Node.INTERNAL_MODE_BACK)
