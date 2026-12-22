## Luz compartida por las antiproximidades de un costado de la nave. Disparan
## tan seguido que una luz por fogonazo salía cara: esta salta a la boca de la
## última que tiró, alumbra el casco un instante y se apaga.
##
## Es solo para el ojo: la niebla la abre el fogonazo (Destello.sin_luz) con
## SistemaVision.destello_revelador.
class_name LuzCorta
extends OmniLight3D

const ENERGIA := 24.0
const ALCANCE := 40.0
const DURACION := 0.12
## Metros que se separa de la boca, hacia fuera y hacia arriba, para que dé de
## lleno en el costado.
const FUERA := 5.0
const ARRIBA := 3.0
## De las primeras que el GestorLuces apaga si no caben todas.
const IMPORTANCIA := 0.5

var _t := DURACION
var _color := Color.WHITE
var _semilla := 0.0


func _ready() -> void:
	omni_range = ALCANCE
	shadow_enabled = false
	visible = false
	set_process(false)
	GestorLuces.registrar(self, IMPORTANCIA)


func encender(boca: Vector3, direccion: Vector3, color: Color) -> void:
	global_position = boca + direccion * FUERA + Vector3.UP * ARRIBA
	_t = 0.0
	_color = color
	_semilla = randf() * TAU
	light_energy = ENERGIA
	light_color = color
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	light_energy = EfectosArmas.energia_luz(_t, DURACION, ENERGIA, _semilla)
	light_color = EfectosArmas.color_luz(_color, _t, DURACION)
	if _t >= DURACION:
		visible = false
		set_process(false)
