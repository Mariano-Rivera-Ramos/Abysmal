## Base de las escenas de prueba que se montan sobre el mapa: la cámara
## (MandoCamara), el punto bajo el ratón, la niebla de guerra con sus recuadros
## de contacto y las esperas y fotos de las capturas automáticas. La escena
## necesita los nodos MapaPrueba, Pivote/Brazo/Camara e Interfaz/Texto.
extends Node3D

## Altura del plano en el que se mueven las naves.
const PLANO := 30.0
## Píxeles mínimos alrededor de una nave para acertarle con un clic.
const RADIO_CLIC := 30.0

@onready var _mapa: Node3D = $MapaPrueba
@onready var camara: Camera3D = $Pivote/Brazo/Camara
@onready var _pivote: Node3D = $Pivote
@onready var _brazo: Node3D = $Pivote/Brazo
@onready var _texto: Label = $Interfaz/Texto
## La vista con la que se abre la escena: a ella vuelve el doble Retroceso.
@onready var _centro_inicial := _pivote.position
@onready var _distancia_inicial := camara.position.z
@onready var _inclinacion_inicial := _brazo.rotation_degrees.x

## Solo en las escenas que llaman a _montar_vision.
var vision: SistemaVision
var marcas: MarcasContacto
var nivel := 0
var _reglas: ReglasPartida
## Prueba: en Línea, quitar los círculos de luz (realce de lo que ves, luz de
## lectura) y dejar las luces del mundo sobre una luz general tenue.
var _solo_luz_natural := false

## Zoom: metros de la cámara a su pivote.
var _distancia: float:
	get:
		return camara.position.z
	set(v):
		camara.position.z = v
var _zoom_limites := MandoCamara.ZOOM
var _inclinacion_limites := MandoCamara.INCLINACION


# La escena que la sustituye puede haber puesto ya las suyas.
func _exit_tree() -> void:
	if _reglas and ReglasPartida.actual == _reglas:
		ReglasPartida.actual = ReglasPartida.new()


func relieve() -> MapaAbismo:
	return _mapa.get_node("Relieve")


# --- Niebla de guerra -----------------------------------------------------------

func _montar_vision(i: int) -> void:
	nivel = i
	vision = SistemaVision.new()
	vision.name = "Vision"
	vision.perfil = AjustesBatalla.PERFILES[i].duplicate()
	_reglas = ReglasPartida.new()
	_reglas.poner_dificultad(vision.perfil)
	ReglasPartida.actual = _reglas
	vision.mapa = relieve()
	add_child(vision)
	_solo_luz_natural = "--sin-circulos" in OS.get_cmdline_user_args()
	_aplicar_luz_natural()
	marcas = MarcasContacto.new()
	marcas.vision = vision
	$Interfaz.add_child(marcas)


func poner_nivel(i: int) -> void:
	nivel = i
	vision.perfil = AjustesBatalla.PERFILES[i].duplicate()
	_reglas.poner_dificultad(vision.perfil)
	_aplicar_luz_natural()


## Armchair y Staff llevan siempre la luz general tenue; quitar los
## círculos solo existe en Línea.
func _aplicar_luz_natural() -> void:
	var abisal := vision.perfil.vision == Tipos.Vision.CASI_NULA
	vision.sin_circulos = _solo_luz_natural and abisal
	_mapa.get_node("Atmosfera").solo_luz_natural = _solo_luz_natural or not abisal


## En el abismo no se ve nada: una luz para las escenas en las que se viene a mirar.
func _crear_luz_de_trabajo() -> DirectionalLight3D:
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-60, 30, 0)
	luz.light_energy = 1.2
	luz.light_color = Color(0.8, 0.9, 1.0)
	add_child(luz)
	return luz


# --- Cámara ---------------------------------------------------------------------

func _entrada_camara(e: InputEvent) -> void:
	MandoCamara.entrada(e, camara, _zoom_limites, _inclinacion_limites)
	if MandoCamara.doble_retroceso(e):
		_vista(_centro_predeterminado(), _distancia_inicial, _inclinacion_inicial)


## Adónde mira la cámara predeterminada (las escenas con flota, a la flota).
func _centro_predeterminado() -> Vector3:
	return _centro_inicial


## Punto del plano de las naves bajo el cursor; null si apunta al horizonte.
func punto_bajo_raton(pos: Vector2) -> Variant:
	var origen := camara.project_ray_origin(pos)
	var dir := camara.project_ray_normal(pos)
	if dir.y > -0.01:
		return null
	return origen + dir * ((PLANO - origen.y) / dir.y)


## Píxeles del cursor a algo de `radio` metros que está en `p`; INF si no lo toca.
func _distancia_clic(cursor: Vector2, p: Vector3, radio: float) -> float:
	if camara.is_position_behind(p):
		return INF
	var s := camara.unproject_position(p)
	var borde := camara.unproject_position(p + camara.global_basis.x * radio)
	var d := s.distance_to(cursor)
	return d if d < maxf(s.distance_to(borde), RADIO_CLIC) else INF


# --- Capturas automáticas -------------------------------------------------------

func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Espera a que se cumpla `condicion`, `tope` segundos como mucho. Devuelve los
## segundos que esperó.
func _hasta(condicion: Callable, tope := INF) -> float:
	var t := 0.0
	while t < tope and not condicion.call():
		await get_tree().process_frame
		t += get_process_delta_time()
	return t


func _foto(carpeta: String, nombre: String) -> void:
	await Capturas.foto(self, carpeta, nombre)


func _vista(centro: Vector3, distancia: float, inclinacion: float) -> void:
	MandoCamara.encuadrar(camara, centro, distancia, inclinacion)
