## Hasta dónde llega la roca alrededor de cada nave que escucha, para que la onda
## del barrido se dibuje frenada tras ella (niebla.gdshader). Solo es dibujo: lo
## que se oye lo decide RocaBatalla.distancia_sonar, con la misma regla.
##
## Una fila de la textura por nave y una columna por dirección, con los metros
## hasta la roca. Se reparte entre fotogramas: cada dirección se revisa una vez
## por barrido.
class_name PerfilRocaSonar
extends RefCounted

const DIRECCIONES := 128
## Metros que se guardan donde no hay roca: más que cualquier alcance.
const SIN_ROCA := 100000.0

var textura: ImageTexture

var _alcance := 0.0
var _filas := 0
## instance_id de la nave -> metros hasta la roca en cada dirección.
var _perfiles := {}
## Siguiente dirección por revisar, contando todas las naves.
var _turno := 0


func _init(filas: int, alcance: float) -> void:
	_filas = filas
	_alcance = alcance
	textura = ImageTexture.create_from_image(_imagen(PackedFloat32Array()))


## `naves`, en el orden de las filas. `parte`: fracción de barrido desde la última vez.
func actualizar(naves: Array[Node3D], parte: float) -> void:
	var previos := _perfiles
	_perfiles = {}
	for n in naves:
		var id := n.get_instance_id()
		_perfiles[id] = previos[id] if previos.has(id) else _perfil_entero(n.global_position)
	var total := naves.size() * DIRECCIONES
	for k in mini(ceili(total * parte), total):
		_turno = (_turno + 1) % total
		@warning_ignore("integer_division")
		var n := naves[_turno / DIRECCIONES]
		var dir := _turno % DIRECCIONES
		_perfiles[n.get_instance_id()][dir] = _metros(n.global_position, dir)
	var datos := PackedFloat32Array()
	for n in naves:
		datos.append_array(_perfiles[n.get_instance_id()])
	textura.update(_imagen(datos))


## Metros hasta la roca que se dibujan para una nave en una de las DIRECCIONES.
func metros_en(nave: Node3D, dir: int) -> float:
	return _perfiles[nave.get_instance_id()][dir]


func _perfil_entero(desde: Vector3) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	for dir in DIRECCIONES:
		p.append(_metros(desde, dir))
	return p


func _metros(desde: Vector3, dir: int) -> float:
	# El centro de cada columna de la textura.
	var a := TAU * (dir + 0.5) / DIRECCIONES
	return minf(RocaBatalla.metros_hasta_roca(desde, desde + Vector3(cos(a), 0.0, sin(a)) * _alcance), SIN_ROCA)


func _imagen(datos: PackedFloat32Array) -> Image:
	datos.resize(DIRECCIONES * _filas)
	return Image.create_from_data(DIRECCIONES, _filas, false, Image.FORMAT_RF, datos.to_byte_array())
