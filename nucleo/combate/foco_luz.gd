## Foco visual de una explosión, un impacto o la carga del Aliento: alumbra de
## verdad los cascos y la roca de alrededor. Sigue a la luz de siempre (color,
## energía y alcance) multiplicada.
##
## Va aparte porque la luz de siempre también decide cuánta niebla se abre
## (SistemaVision.luz_reveladora): subirla cambiaría quién ve a quién. Este foco
## no está en ese grupo y no toca las reglas.
class_name FocoLuz
extends OmniLight3D

var origen: OmniLight3D
var por_energia := 8.0
var por_alcance := 2.5
## Separación del casco (mundo): pegada a la chapa, la luz solo la roza.
var separacion := Vector3.ZERO


static func seguir(luz: OmniLight3D, energia: float, alcance: float, separar: Vector3, halo := 4.0) -> FocoLuz:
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
	return f


func _process(_delta: float) -> void:
	global_position = origen.global_position + separacion
	light_color = origen.light_color
	light_energy = origen.light_energy * por_energia
	omni_range = origen.omni_range * por_alcance
