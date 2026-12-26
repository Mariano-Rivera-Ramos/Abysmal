## Pantallita de la selección de rango: tu flota y una enemiga de verdad, con la luz
## y la niebla de esa dificultad. Enseña en bucle cuándo ataca el enemigo
## (RangoDef.Conducta): hace su ronda, te descubre, se pelean y vuelta a empezar. Tu
## flota se manda como en el glosario, y el enemigo responde a lo que hagas.
##
## La conducta es una demostración: la IA de las batallas (IaFlota) es hoy la misma
## en los tres rangos.
class_name PracticaRango
extends PracticaFormaciones

enum Fase { RONDA, ATAQUE, REINICIO }

const NAVES: Array[DisenoNave] = [
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
]
const AFINACION_ENEMIGA := preload("res://datos/afinaciones/zafiro_hielo.tres")
## La del fondo abierto del mapa de prueba.
const ATMOSFERA := preload("res://datos/atmosferas/trinchera.tres")
const SEPARACION := 60.0
## Metros entre el agua de una pantallita y la de la siguiente: más que el sonar.
const ENTRE_PANTALLAS := 10000.0
const LADO_NIEBLA := 1600.0
## salida: donde empieza tu flota. ronda: por dónde anda el enemigo, desde el último
## punto. ancho: metros de agua que se ven de lado a lado.
const GUIONES := {
	RangoDef.Conducta.AL_ENTRAR_EN_ALCANCE: {
		"salida": Vector3(-130, 0, 30), "ancho": 560.0,
		"ronda": [Vector3(70, 0, -110), Vector3(210, 0, 110)],
	},
	RangoDef.Conducta.AL_ENTERARSE: {
		# La ronda pasa a más de lo que ve (perfil.radio_vision): sin ruido, no te encuentra.
		"salida": Vector3(-245, 0, 40), "ancho": 700.0,
		"ronda": [Vector3(250, 0, -130), Vector3(250, 0, 130)],
	},
	RangoDef.Conducta.BUSCA_Y_DESTRUYE: {
		"salida": Vector3(-170, 0, 50), "ancho": 640.0,
		"ronda": [Vector3(170, 0, 70), Vector3(110, 0, -60), Vector3(230, 0, -150)],
	},
}
## A esta distancia (m) ataca el de AL_ENTRAR_EN_ALCANCE.
const ALCANCE := 240.0
## El que te busca abre fuego desde aquí (m).
const A_TIRO := 260.0
## Se planta a esta distancia para pelear (m).
const COMBATE := 170.0
## Segundos que tarda en saber de ti cuando te oye.
const OIR := 1.0
## Segundos hasta que tu flota se pone en marcha y se la oye, si no la mandas tú.
const HACER_RUIDO := 8.0
const DURACION_ATAQUE := 10.0
const FUNDIDO := 0.4
## Segundos entre decisiones del enemigo.
const REVISION := 0.5

var conducta: RangoDef.Conducta
var perfil: PerfilDificultad
var fase := Fase.RONDA
var enemigas: Array[MotorNave] = []
var grupo_enemigo := GrupoFlota.new()

var _guion: Dictionary
var _vision := SistemaVision.new()
var _aro_alcance: MeshInstance3D
var _velo := ColorRect.new()
var _t := 0.0
var _t_revision := 0.0
var _t_oida := 0.0
var _paso_ronda := 0
## Has dado una orden en esta vuelta: tu flota ya no se mueve sola.
var _mandas := false


func _init(conducta_: RangoDef.Conducta, perfil_: PerfilDificultad) -> void:
	conducta = conducta_
	perfil = perfil_
	centro = Vector3(conducta * ENTRE_PANTALLAS, 0.0, 0.0)
	_guion = GUIONES[conducta]
	super()
	# Coge el foco al pasar el ratón, pero las flechas del menú no se paran aquí.
	focus_mode = Control.FOCUS_CLICK
	resized.connect(encuadrar)
	_pantalla.add_child(grupo_enemigo)
	if conducta == RangoDef.Conducta.AL_ENTRAR_EN_ALCANCE:
		_aro_alcance = DibujoOrdenes.aro(ALCANCE, 2.0, DibujoOrdenes.material(Color(EfectosArmas.COLOR_ENEMIGO, 0.5)))
		_pantalla.add_child(_aro_alcance)
	var marcas := MarcasContacto.new()
	marcas.vision = _vision
	marcas.marcar_propias = false
	_pantalla.add_child(marcas)
	_velo.color = Color.BLACK
	_velo.modulate.a = 0.0
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_velo)


## La luz y la niebla de la batalla de ese nivel, pero en fondo llano: sin relieve no
## hay nada que tape la vista.
func _crear_luz() -> void:
	var atmosfera := Atmosfera.new()
	atmosfera.perfil_forzado = ATMOSFERA
	atmosfera.solo_luz_natural = true
	_pantalla.add_child(atmosfera)
	_vision.perfil = perfil
	_vision.zona = Rect2(centro.x - LADO_NIEBLA * 0.5, centro.z - LADO_NIEBLA * 0.5, LADO_NIEBLA, LADO_NIEBLA)
	_vision.sin_circulos = perfil.vision == Tipos.Vision.CASI_NULA
	_pantalla.add_child(_vision)


func _ready() -> void:
	var ficha := FichaGlosario.new()
	ficha.naves = NAVES
	ficha.formacion = FormacionFlota.Tipo.CUNA
	ficha.separacion = SEPARACION
	practicar(ficha)
	for d in NAVES:
		enemigas.append(_botar(d, 1, AFINACION_ENEMIGA))
	grupo_enemigo.formar(enemigas, FormacionFlota.Tipo.CUNA, SEPARACION)
	_empezar()


# Nadie se hunde en la demostración: el bucle repara a todas al empezar.
func _enter_tree() -> void:
	ArmamentoNave.naves_hundibles = false


func _exit_tree() -> void:
	ArmamentoNave.naves_hundibles = true


func _nave(d: DisenoNave) -> MotorNave:
	var m := super(d)
	ArmamentoNave.de(m.nave).set_physics_process(true)
	return m


## Caben las dos flotas sea cual sea la forma de la columna.
func encuadrar() -> void:
	var alto: float = _guion.ancho * (size.y / size.x if size.x > 0.0 else 1.0)
	MandoCamara.encuadrar(_camara, centro, alto * 0.5 / tan(deg_to_rad(_camara.fov) * 0.5), -58.0)


func ordenar(punto: Vector3, rumbo := NAN, marcha := GrupoFlota.SIGILO) -> void:
	_mandas = true
	super(punto, rumbo, marcha)


# --- El bucle -------------------------------------------------------------------

## Todas a su sitio, sin daño y sin disparos en el agua.
func _empezar() -> void:
	for n in _pantalla.get_children():
		if n is DisparoArma:
			n.queue_free()
	_formar(grupo.tipo, grupo.separacion)
	elegir_todas()
	var ronda: Array = _guion.ronda
	_colocar(grupo, centro + _guion.salida, MotorNave.rumbo_de(Vector3.RIGHT))
	grupo.poner_marcha(GrupoFlota.SIGILO)
	_colocar(grupo_enemigo, centro + ronda[-1], MotorNave.rumbo_de(ronda[0] - ronda[-1]))
	for m: MotorNave in motores + enemigas:
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = null
		arm.fuego_libre = false
		arm.dano_recibido = 0.0
	_vision.olvidar_todo()
	fase = Fase.RONDA
	_t = 0.0
	_t_oida = 0.0
	_paso_ronda = 0
	_mandas = false


func _physics_process(delta: float) -> void:
	if fase == Fase.REINICIO:
		return
	_t += delta
	if _aro_alcance:
		_aro_alcance.global_position = MotorNave.centro_de(enemigas) + Vector3(0, _dibujo.altura, 0)
	_t_oida = _t_oida + delta if _haces_ruido() else 0.0
	_t_revision -= delta
	if _t_revision > 0.0:
		return
	_t_revision = REVISION
	if fase == Fase.RONDA:
		_hacer_ronda()
		if _te_descubre():
			fase = Fase.ATAQUE
			_t = 0.0
	if fase == Fase.ATAQUE:
		_atacar()
		if _t > DURACION_ATAQUE:
			_volver_a_empezar()


func _hacer_ronda() -> void:
	if conducta == RangoDef.Conducta.AL_ENTERARSE and not _mandas and _t > HACER_RUIDO and not grupo.ocupado():
		grupo.mover_a(centro + _guion.salida + Vector3(100, 0, 0), NAN, GrupoFlota.TODA)
	if grupo_enemigo.ocupado():
		return
	var ronda: Array = _guion.ronda
	if conducta == RangoDef.Conducta.BUSCA_Y_DESTRUYE and _paso_ronda == ronda.size() - 1:
		# Acabó de rastrear: va a por ti, estés donde estés.
		grupo_enemigo.mover_a(MotorNave.centro_de(motores), NAN, GrupoFlota.TODA)
		return
	grupo_enemigo.mover_a(centro + ronda[_paso_ronda % ronda.size()], NAN, GrupoFlota.TODA)
	_paso_ronda += 1


func _te_descubre() -> bool:
	var d := INF
	for m in motores:
		for e in enemigas:
			d = minf(d, MotorNave.distancia_plana(m.nave.global_position, e.nave.global_position))
	match conducta:
		RangoDef.Conducta.AL_ENTRAR_EN_ALCANCE:
			return d < ALCANCE
		RangoDef.Conducta.AL_ENTERARSE:
			return d < perfil.radio_vision or _t_oida > OIR
	return d < A_TIRO


## Lo que oiría el sonar: alguna nave tuya en marcha y sin ir en sigilo.
func _haces_ruido() -> bool:
	return motores.any(func(m: MotorNave) -> bool: return absf(m.velocidad) > _vision.velocidad_ruidosa and not m.en_sigilo())


func _atacar() -> void:
	var tuya := MotorNave.centro_de(motores)
	var suya := MotorNave.centro_de(enemigas)
	if MotorNave.distancia_plana(tuya, suya) > COMBATE * 1.2 and MotorNave.distancia_plana(grupo_enemigo.destino, tuya) > COMBATE * 1.2:
		grupo_enemigo.mover_a(tuya + tuya.direction_to(suya) * COMBATE, MotorNave.rumbo_de(tuya - suya), GrupoFlota.TODA)
	for e in enemigas:
		_disparar(e, motores)
	# Tú solo tiras a lo que ves.
	var a_la_vista: Array[MotorNave] = []
	a_la_vista.assign(enemigas.filter(func(e: MotorNave) -> bool: return _vision.visibilidad_de(e.nave) > 0.5))
	for m in motores:
		_disparar(m, a_la_vista)


## `m` dispara al más cercano de `blancos`, si hay.
func _disparar(m: MotorNave, blancos: Array[MotorNave]) -> void:
	var arm := ArmamentoNave.de(m.nave)
	arm.objetivo = null
	var menor := INF
	for b in blancos:
		var d := MotorNave.distancia_plana(m.nave.global_position, b.nave.global_position)
		if d < menor:
			menor = d
			arm.objetivo = b.nave
	arm.fuego_libre = arm.objetivo != null


func _volver_a_empezar() -> void:
	fase = Fase.REINICIO
	var t := create_tween()
	t.tween_property(_velo, "modulate:a", 1.0, FUNDIDO)
	t.tween_callback(_empezar)
	t.tween_property(_velo, "modulate:a", 0.0, FUNDIDO)
