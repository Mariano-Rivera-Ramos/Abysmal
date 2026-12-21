## Bengala: ilumina sin hacer daño (biblia: armas). Sale hacia un punto, se
## enciende al llegar y baja despacio mientras arde. Su luz abre la niebla de
## guerra para todos: lo que alumbra lo ve también el enemigo. Al encenderse
## suelta una brasa que cae parpadeando hasta apagarse (BrasaBengala).
##   Bengala.lanzar(padre, desde, hacia, load("res://datos/proyectiles/bengala.tres"))
class_name Bengala
extends Node3D

const COLOR := Color(1.0, 0.92, 0.72)

var proyectil: ProyectilDef
var destino := Vector3.ZERO

var _t := 0.0
var _encendida := false
var _luz: OmniLight3D
var _nucleo: MeshInstance3D
var _humo: CPUParticles3D


## Ya llegó a su punto y alumbra.
func encendida() -> bool:
	return _encendida


static func lanzar(padre: Node, desde: Vector3, hacia: Vector3, def: ProyectilDef) -> Bengala:
	var b := Bengala.new()
	b.proyectil = def
	b.destino = hacia
	padre.add_child(b)
	b.global_position = desde
	return b


func _ready() -> void:
	_nucleo = MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	_nucleo.mesh = esfera
	_nucleo.material_override = EfectosArmas.material_aditivo(COLOR, 2.0)
	_nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nucleo.scale = Vector3.ONE * 0.8
	add_child(_nucleo)


func _process(delta: float) -> void:
	_t += delta
	if not _encendida:
		var paso := proyectil.velocidad * delta
		var falta := destino - global_position
		if falta.length() <= paso:
			global_position = destino
			_encender()
		else:
			global_position += falta.normalized() * paso
		return
	var vida := proyectil.duracion_luz_impacto
	var k := clampf(_t / vida, 0.0, 1.0)
	# Arde con un temblor de magnesio y se apaga al final.
	var temblor := 0.85 + 0.15 * sin(_t * 23.0) * sin(_t * 7.3)
	var final := 1.0 - smoothstep(0.8, 1.0, k)
	_luz.light_energy = 4.0 * temblor * final
	_luz.omni_range = proyectil.radio_luz_impacto * (0.6 + 0.4 * final)
	_nucleo.scale = Vector3.ONE * 2.2 * temblor * maxf(final, 0.1)
	global_position.y -= 1.2 * delta
	if k >= 1.0:
		_humo.emitting = false
		_luz.visible = false
		_nucleo.visible = false
		if _t > vida + 4.0:
			queue_free()


func _encender() -> void:
	_encendida = true
	_t = 0.0
	_luz = OmniLight3D.new()
	_luz.light_color = COLOR
	_luz.omni_range = proyectil.radio_luz_impacto
	_luz.omni_attenuation = 0.8
	_luz.light_energy = 4.0
	_luz.shadow_enabled = false
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)
	_humo = EfectosArmas.burbujas(80, 4.0, 0.8, COLOR * 0.5)
	add_child(_humo)
	_humo.emitting = true
	EfectosArmas.destello(get_parent(), global_position, 4.0, COLOR, 40.0, 0.25, 6.0)
	if proyectil.duracion_brasa > 0.0:
		BrasaBengala.soltar(get_parent(), global_position, proyectil)
