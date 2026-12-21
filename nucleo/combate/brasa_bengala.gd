## Brasa de una bengala: el trozo de magnesio que se desprende al encenderse y
## cae hacia el fondo parpadeando hasta apagarse. Alumbra lo que va cruzando y,
## como toda luz, abre la niebla para los dos bandos (biblia: armas). Si toca el
## suelo antes de apagarse, termina de arder ahí. La suelta Bengala; los valores
## salen de su ProyectilDef (grupo Brasa).
class_name BrasaBengala
extends Node3D

## Al enfriarse, la luz pasa del blanco cálido de la bengala a este naranja.
const COLOR_FRIO := Color(1.0, 0.55, 0.25)
const ENERGIA := 40.0
## Lo más bajo del parpadeo. ENERGIA por esto no baja de 2, donde
## SistemaVision abre la niebla entera: parpadea la luz, no lo que se ve.
const PARPADEO_MIN := 0.27
## Parte final de su vida en la que se va apagando.
const APAGADO := 0.3
## Queda un poco sobre el suelo para que la luz no roce el terreno.
const SOBRE_SUELO := 2.0
const VIDA_BURBUJAS := 3.0

var proyectil: ProyectilDef

var _t := 0.0
var _semilla := 0.0
var _posada := false
var _luz: OmniLight3D
var _nucleo: MeshInstance3D
var _burbujas: CPUParticles3D


static func soltar(padre: Node, desde: Vector3, def: ProyectilDef) -> BrasaBengala:
	var b := BrasaBengala.new()
	b.proyectil = def
	b._semilla = randf() * TAU
	padre.add_child(b)
	b.global_position = desde
	return b


## Brillo del parpadeo en el instante `t`, de PARPADEO_MIN a 1: destellos
## irregulares (dos ritmos que no encajan), sin saltos bruscos.
static func parpadeo(t: float, semilla: float) -> float:
	var onda := sin(t * 9.0 + semilla) + 0.6 * sin(t * 20.7 + semilla * 1.7)
	return lerpf(PARPADEO_MIN, 1.0, smoothstep(-0.6, 0.9, onda))


## Sigue alumbrando.
func encendida() -> bool:
	return _t < proyectil.duracion_brasa


## Ya llegó al suelo.
func posada() -> bool:
	return _posada


func _ready() -> void:
	_nucleo = MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	_nucleo.mesh = esfera
	_nucleo.material_override = EfectosArmas.material_aditivo(Bengala.COLOR, 3.0)
	_nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nucleo)
	_luz = OmniLight3D.new()
	_luz.light_color = Bengala.COLOR
	_luz.omni_range = proyectil.radio_luz_brasa
	_luz.light_energy = ENERGIA
	_luz.shadow_enabled = false
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)
	_burbujas = EfectosArmas.burbujas(60, VIDA_BURBUJAS, 0.6, Bengala.COLOR * 0.5)
	add_child(_burbujas)
	_burbujas.emitting = true


func _process(delta: float) -> void:
	_t += delta
	if not encendida():
		_luz.visible = false
		_nucleo.visible = false
		_burbujas.emitting = false
		if _t > proyectil.duracion_brasa + VIDA_BURBUJAS:
			queue_free()
		return
	var k := _t / proyectil.duracion_brasa
	var final := 1.0 - smoothstep(1.0 - APAGADO, 1.0, k)
	var brillo := parpadeo(_t, _semilla) * final
	_luz.light_energy = ENERGIA * brillo
	_luz.light_color = Bengala.COLOR.lerp(COLOR_FRIO, k)
	_nucleo.scale = Vector3.ONE * lerpf(1.2, 5.0, brillo)
	if not _posada:
		_caer(delta)


func _caer(delta: float) -> void:
	# Cae con un vaivén suave, como algo que se hunde en el agua.
	var vaiven := Vector3(cos(_t * 1.3 + _semilla), 0.0, sin(_t * 0.9 + _semilla)) * 1.5
	var p := global_position + (vaiven + Vector3.DOWN * proyectil.velocidad_caida_brasa) * delta
	var suelo := RocaBatalla.altura_suelo(p)  # NAN si no hay mapa
	if not is_nan(suelo) and p.y <= suelo + SOBRE_SUELO:
		p.y = suelo + SOBRE_SUELO
		_posada = true
	global_position = p
