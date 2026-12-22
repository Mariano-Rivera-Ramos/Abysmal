## Foco visual de una explosión, un impacto o la carga del Aliento: alumbra de
## verdad los cascos y la roca de alrededor. Sigue a la luz de siempre (color,
## energía y alcance) multiplicada.
##
## Va aparte porque la luz de siempre también decide cuánta niebla se abre
## (SistemaVision.luz_reveladora): subirla cambiaría quién ve a quién. Este foco
## no está en ese grupo y no toca las reglas.
class_name FocoLuz
extends OmniLight3D

## Apagar para comparar (herramientas/medir_focos.tscn).
static var activo := true
## Focos de estallido a la vez. Al pasar del tope se apaga el más flojo. Con el
## GestorLuces, que reparte por lo que cuesta cada uno, es solo un seguro.
const TOPE := 48
const TOPE_SIN_GESTOR := 12
static var _vivos: Array[FocoLuz] = []

var origen: OmniLight3D
var por_energia := 8.0
var por_alcance := 2.5
## Separación del casco (mundo): pegada a la chapa, la luz solo la roza.
var separacion := Vector3.ZERO


static func seguir(luz: OmniLight3D, energia: float, alcance: float, separar: Vector3, halo := 4.0, fijo := false) -> FocoLuz:
	if not activo:
		return null
	var f := FocoLuz.new()
	f.origen = luz
	f.por_energia = energia
	f.por_alcance = alcance
	f.separacion = separar
	f.omni_attenuation = 1.0
	f.shadow_enabled = false
	f.light_volumetric_fog_energy = halo
	f.light_energy = 0.0
	luz.add_child(f)
	# El foco alumbra mucho más que su luz de origen: si no caben las dos, sobra
	# la de origen (sigue abriendo la niebla, que eso no se dibuja).
	GestorLuces.registrar(f)
	GestorLuces.registrar(luz, 0.25)
	if not fijo:
		_vivos.append(f)
		if _vivos.size() > (TOPE if GestorLuces.activo else TOPE_SIN_GESTOR):
			var flojo: FocoLuz = _vivos[0]
			for o in _vivos:
				if o.fuerza() < flojo.fuerza():
					flojo = o
			_vivos.erase(flojo)
			flojo.queue_free()
	return f


## Lo que alumbra ahora mismo, para elegir a quién apagar.
func fuerza() -> float:
	return origen.light_energy * por_energia * origen.omni_range * por_alcance


func _exit_tree() -> void:
	_vivos.erase(self)


func _process(_delta: float) -> void:
	global_position = origen.global_position + separacion
	light_color = origen.light_color
	light_energy = origen.light_energy * por_energia
	omni_range = origen.omni_range * por_alcance
