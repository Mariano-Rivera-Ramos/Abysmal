## Prueba de la interfaz de batalla "Mando clásico" (boceto A), al estilo
## Total War, sobre la prueba de ataque al Arca: el mismo mapa y la misma flota
## de la Forja, con la niebla en Línea y otro despliegue enemigo:
##   - avanzada (1 Martillo y 2 Ascuas) al oeste de la meseta central, a unos
##     750 m de la salida de tu flota
##   - armada (el Crisol y 2 Martillos) en la llanura del este, detrás de la meseta
## Las enemigas esperan quietas, sin disparar. En cuanto disparas a una (aunque
## falles), pelea su grupo entero con la IA estándar (nucleo/ia/); el otro sigue
## esperando. El Crisol no se mueve: dispara desde su sitio. X despierta a los dos
## grupos o los vuelve a dormir. Un Ascua de la avanzada lanza un ping cada
## PING_CADA segundos: así sabes que hay alguien.
##
## Todo lo de la prueba de ataque funciona igual (teclas y ratón); la interfaz
## (nucleo/interfaz/hud_batalla.gd) añade:
##   - medidor de sonar de la flota, arriba a la izquierda
##   - reloj y estado del Arca enemiga, arriba en el centro
##   - minimapa con el barrido del sonar: clic izq. lleva la cámara, clic der.
##     manda a las elegidas en sigilo (Mayús = en cola)
##   - tarjetas de las naves: clic elige, Mayús suma, doble clic va a la nave;
##     pestañas por grupo
##   - botones de formación, marcha y armas (con la tecla de cada uno en la
##     ayuda).
##   Esc pausa (seguir, repetir o volver al título). El botón Ayuda, arriba a la
##   derecha, pausa y abre el glosario; al cerrarlo sigue la batalla. H oculta la interfaz. Bengala: el botón (o B) deja poner varias zonas y
##   luego dispararlas todas (ver nucleo/interfaz/punteria_bengalas.gd).
##
## Tus naves llevan los módulos que elegiste en el astillero (FlotaJugador); las
## enemigas, los de fábrica. Empieza con 8 naves (1 Crisol, 3 Martillos y 4 Ascuas; T cambia entre 5, 8,
## 10 y 20), en la dificultad de AjustesBatalla (Línea si se abre sola), sin círculos de
## luz: solo alumbran gemas, motores, fogonazos y explosiones (O los vuelve a
## poner; ver prueba_ataque_arca.gd).
##
## Dificultad: tres botones arriba a la derecha (Armchair · Staff ·
## Línea) reinician el escenario con esa dificultad: niebla y luz de ese nivel
## (en Línea, sin círculos de luz), flota en su salida, enemigas nuevas en su
## sitio, memoria de la niebla y contactos borrados, reloj a cero.
##
## Final: el objetivo es hundir el Crisol enemigo (victoria, aunque queden otras
## a flote); se pierde al quedarse sin naves. El panel deja repetir la batalla o
## seguir mirando. Ver
## biblia/juego/batallas.md#final-de-la-batalla.
##
## Capturas: godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=<carpeta>
## Añade --solo-final para hacer solo los paneles de victoria y de derrota.
## Añade --solo-bengalas para hacer solo la puntería de bengalas en cada nivel.
## Añade --solo-apuntar-aliento para hacer solo el apuntado del Aliento con dos Arcas.
## Añade --solo-ayuda para hacer solo el glosario abierto sobre la batalla.
## Añade --solo-ping para hacer solo un ping tuyo y otro del enemigo.
## Puntería contra el Martillo de la avanzada, que en esta medición patrulla en
## círculo, sin y con tiro adelantado (añade --punteria):
## godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=<carpeta> --punteria
extends "res://escenas/prueba_ataque_arca.gd"

const TITULO := "res://escenas/titulo.tscn"

var hud: HudBatalla
## Pantalla donde se prepara esta batalla ("" = ninguna) y el botón que lleva a ella.
var pantalla_previa := ""
var texto_previa := ""
var nombre_objetivo := "Arca enemiga"
## Naves de tu flota al abrir la escena (clave de FLOTAS).
var tamano_inicial := 8

## La armada: detrás de la meseta central vista desde la salida de tu flota.
const POS_ARMADA := Vector3(1250, 40, -60)
## La escolta va delante del Crisol y no se aleja de su puesto más de esto (m).
const POS_ESCOLTA := POS_ARMADA + Vector3(-150, 0, 0)
const DEFENSA_ESCOLTA := 1200.0

## Naves enemigas aparte del Crisol (también las que ya se han hundido): primero
## la avanzada, luego la escolta.
var enemigas: Array[MotorNave] = []
## Lo que oye y ve el enemigo, y la IA de cada grupo.
var oidos: OidosBando
var ias: Array[IaFlota] = []
## Grupos que aún esperan: IaFlota -> sus naves. Si disparan a una, despiertan.
var _dormidas := {}
var _nodos_ia: Array[Node] = []
## Martillo de la avanzada (en las mediciones patrulla: blanco en movimiento).
var martillo_enemigo: MotorNave
## Ascua de la avanzada que busca con el sonar activo y así se delata.
var ascua_ping: MotorNave
## Segundos entre sus pings, y hasta el primero.
const PING_CADA := 12.0
const PRIMER_PING := 4.0
var _t_ping := PRIMER_PING
## Impactos que ha recibido el Martillo enemigo (para las capturas).
var impactos_martillo := 0
## Daño que recibe el Martillo enemigo (para comparar andanadas).
var dano_martillo := 0.0
## Patrulla del Martillo: círculo entre la salida de la flota y el Arca.
const PATRULLA_CENTRO := Vector3(-1100, 0, -420)
const PATRULLA_RADIO := 260.0
const PATRULLA_PUNTOS := 8
var _punto_patrulla := 0
var _patrullando := false
## La batalla ya tiene resultado.
var terminada := false


func _ready() -> void:
	hud = HudBatalla.new()
	hud.name = "HudBatalla"
	hud.escena = self
	$Interfaz.add_child(hud)
	if Capturas.argumento("--capturas") == "":
		_tamano = tamano_inicial
	super()
	_crear_enemigas()
	_texto.visible = false
	# Aquí se juzga cómo se ve la batalla: sin los círculos de luz.
	_solo_luz_natural = true
	_aplicar_luz_natural()
	if not _automatico:
		get_window().mode = Window.MODE_MAXIMIZED


# --- Dificultad -----------------------------------------------------------------------

## Las capturas, siempre en el mismo nivel, para poder compararlas.
func _nivel_inicial() -> int:
	return AjustesBatalla.dificultad if Capturas.argumento("--capturas") == "" else AjustesBatalla.POR_DEFECTO


## El jugador cambia de dificultad desde la batalla: queda elegida y se reinicia.
func elegir_dificultad(i: int) -> void:
	_guardar_dificultad(i)
	reiniciar_con_dificultad(i)


func _guardar_dificultad(i: int) -> void:
	AjustesBatalla.dificultad = i


## Reinicia el escenario con la dificultad `i` (0 Armchair · 1 Staff ·
## 2 Línea): la niebla y la luz de ese nivel, y todo como al empezar.
func reiniciar_con_dificultad(i: int) -> void:
	# En Línea, como al abrir la escena: sin círculos de luz.
	_solo_luz_natural = true
	poner_nivel(i)
	vision.activa = true
	relieve().reparar()
	_vaciar()
	# Formación de salida y sin fuego libre, como al abrir la escena.
	tipo = FormacionFlota.Tipo.ESCOLTA
	crear_flota(_tamano)
	fuego_libre(false, motores)
	_crear_enemigas()
	terminada = false
	hud.reiniciar()


func _vaciar() -> void:
	super()
	enemigas.clear()
	ias.clear()
	_dormidas.clear()
	_nodos_ia.clear()
	impactos_martillo = 0
	dano_martillo = 0.0


# --- Final de la batalla --------------------------------------------------------------

## Repite la batalla con la misma dificultad (botón del panel final).
func repetir_batalla() -> void:
	reiniciar_con_dificultad(nivel)


## ¿Está cumplido el objetivo de la batalla? Aquí, hundir el Crisol enemigo.
func _objetivo_cumplido() -> bool:
	return arca.esta_hundida


func _texto_victoria() -> String:
	return "Crisol enemigo destruido"


## Las naves que hay que hundir (la interfaz enseña su casco).
func objetivos() -> Array[ArmamentoNave]:
	return [arca]


## Deja la batalla y va a la pantalla de título.
func volver_al_titulo() -> void:
	_salir_a(TITULO)


## Vuelve a la pantalla donde se preparó, con lo elegido tal como estaba.
func volver_a_preparar() -> void:
	_salir_a(pantalla_previa)


func _salir_a(escena: String) -> void:
	get_tree().paused = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	get_tree().change_scene_to_file(escena)


## Termina al cumplir el objetivo o al quedarte sin naves. Si pasan las dos
## cosas a la vez, es victoria.
func _revisar_final() -> void:
	var cumplido := _objetivo_cumplido()
	if terminada:
		# R o T han repuesto las naves: empieza otra.
		if not cumplido and not motores.is_empty():
			terminada = false
			hud.reiniciar()
		return
	if not cumplido and not motores.is_empty():
		return
	terminada = true
	if cumplido:
		var perdidas := _cuantas(_tamano) - motores.size()
		hud.mostrar_final(true, "%s\nNaves perdidas: %d de %d" % [_texto_victoria(), perdidas, _cuantas(_tamano)])
	else:
		hud.mostrar_final(false, "Has perdido toda tu flota\nNaves enemigas a flote: %d" % enemigos().size())


func perfil_de(i: int) -> PerfilDificultad:
	return AjustesBatalla.PERFILES[i]


# --- Flota enemiga --------------------------------------------------------------------

func pos_arca() -> Vector3:
	return POS_ARMADA


## Sin orden de ataque, el blanco es el enemigo visible más cercano: el Crisol
## está lejos y no hay que apuntarle (ni delatarlo) sin haberlo visto.
func _objetivo_de(arm: ArmamentoNave) -> Node3D:
	if _atacantes.has(MotorNave.de(arm.nave)):
		return super(arm)
	return _visible_mas_cercana(arm)


## La avanzada y la escolta del Crisol, nuevas, en su puesto y esperando.
func _crear_enemigas() -> void:
	_patrullando = false
	_crear_oidos()
	var avanzada := _crear_ia("Avanzada", [MARTILLO, ASCUA, ASCUA], [POS_ARCA] as Array[Vector3], FormacionFlota.Tipo.LINEA, 110.0)
	martillo_enemigo = enemigas[0]
	ascua_ping = enemigas[1]
	_t_ping = PRIMER_PING
	var escolta := _crear_ia("Escolta", [MARTILLO, MARTILLO], [POS_ESCOLTA] as Array[Vector3], FormacionFlota.Tipo.LINEA, 360.0)
	escolta.radio_defensa = DEFENSA_ESCOLTA
	escolta.armas_fijas = [arca]
	_dormir(avanzada)
	_dormir(escolta)


func _crear_oidos() -> void:
	oidos = OidosBando.new()
	oidos.bando = 1
	oidos.perfil = vision.perfil
	partida.add_child(oidos)
	_nodos_ia.append(oidos)


## Un grupo enemigo con la IA estándar, en el primero de `puntos` y mirando al
## oeste. `ya_creadas`: naves que ya están en la escena y se unen al grupo.
func _crear_ia(nombre: String, disenos: Array, puntos: Array[Vector3], formacion := FormacionFlota.Tipo.CUNA, separacion_ := 120.0, ya_creadas: Array[MotorNave] = []) -> IaFlota:
	var lista: Array[MotorNave] = []
	for i in disenos.size():
		var d: DisenoNave = disenos[i]
		var arm := FabricaNaves.crear(partida, d, 1, Vector3(puntos[0].x + i * 60.0, PLANO, puntos[0].z), PI * 0.5,
				"%s enemiga %s %d" % [nombre, d.casco.nombre, i + 1], _afinacion_enemiga())
		arm.impacto.connect(_al_impacto.bind(arm.nave.name))
		var m := MotorNave.montar(arm.nave, d.casco)
		m.mapa = relieve()
		arm.giro_grados_s = m.giro_grados_s
		arm.hundida.connect(_al_hundirse_enemiga)
		arm.herida.connect(_alertar)
		lista.append(m)
	enemigas.append_array(lista)
	lista.append_array(ya_creadas)
	var g := GrupoFlota.new()
	partida.add_child(g)
	g.formar(lista, formacion, separacion_)
	# Que empiecen ya en su puesto.
	var puestos := g.puestos_mundo()
	for i in g.motores.size():
		g.motores[i].nave.global_position = puestos[i]
	var ia := IaFlota.new()
	ia.name = nombre
	ia.grupo = g
	ia.oidos = oidos
	ia.puntos = puntos.duplicate()
	ia.estado_cambiado.connect(func(e): print("%6.1f s  %s: %s" % [Time.get_ticks_msec() / 1000.0, nombre, IaFlota.NOMBRES[e]]))
	partida.add_child(ia)
	ias.append(ia)
	_nodos_ia.append_array([g, ia])
	return ia


## Quita las que queden, con su IA, y pone todas de nuevo.
func _reponer_enemigas() -> void:
	for n in _nodos_ia:
		n.name = "%s_borrada" % n.name
		n.queue_free()
	for m in enemigas:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			# Otro nombre ya, para que las nuevas puedan usar el suyo.
			m.nave.name = "%s_borrada" % m.nave.name
			m.nave.queue_free()
	_nodos_ia.clear()
	enemigas.clear()
	ias.clear()
	_dormidas.clear()
	_crear_enemigas()


func poner_nivel(i: int) -> void:
	super(i)
	if is_instance_valid(oidos):
		oidos.perfil = vision.perfil


# --- Reacción a los disparos ------------------------------------------------------------

func _crear_arca() -> void:
	super()
	arca.herida.connect(_alertar)


## Tu flota del astillero, con los módulos que elegiste. Las capturas usan las de
## fábrica, para que salgan siempre igual.
func _disenos_flota(n: int) -> Array[DisenoNave]:
	return FlotaJugador.equipar(super(n), Capturas.argumento("--capturas") != "")


func _nombre_nave(diseno: DisenoNave) -> String:
	return diseno.nombre


func crear_flota(n: int) -> void:
	super(n)
	for m in motores:
		ArmamentoNave.de(m.nave).dispara.connect(_alertar)


## El grupo espera sin moverse ni disparar hasta que lo ataquen.
func _dormir(ia: IaFlota) -> void:
	ia.activa = false
	var naves: Array[Node3D] = []
	for m in ia.grupo.motores:
		if is_instance_valid(m):
			naves.append(m.nave)
	for arm in ia.armas_fijas:
		if is_instance_valid(arm):
			naves.append(arm.nave)
	_dormidas[ia] = naves


## Han disparado o herido a `nave`: si su grupo esperaba, pelea entero.
func _alertar(nave: Node3D) -> void:
	for ia: IaFlota in _dormidas.keys():
		if nave in _dormidas[ia]:
			_despertar(ia)


func _despertar(ia: IaFlota) -> void:
	_dormidas.erase(ia)
	ia.activa = true
	_anotar("%s: les disparan, atacan" % ia.name)


## Tecla X: despierta a los grupos que esperan; si ya pelean todos, los duerme.
func _alternar_enemigas() -> void:
	if _dormidas.is_empty():
		for ia in ias:
			_dormir(ia)
	else:
		for ia: IaFlota in _dormidas.keys():
			_despertar(ia)


## Al Crisol lo lleva la IA de la escolta: solo dispara a lo que su bando detecta.
func arca_dispara(_activo: bool) -> void:
	pass


## R: si falta alguna enemiga, vuelven todas.
func _reponer_arca() -> void:
	var faltan := enemigos().size() < enemigas.size() + 1
	super()
	if faltan:
		Hundimiento.limpiar(self, 1)
		_reponer_enemigas()


## Pone al Martillo de la avanzada a patrullar en círculo a toda máquina, sin que
## nadie responda a los disparos (para medir).
func _patrullar_martillo() -> void:
	_patrullando = true
	_dormidas.clear()
	ias[0].grupo.quitar(martillo_enemigo)
	martillo_enemigo.marcha = GrupoFlota.TODA
	var n := martillo_enemigo.nave
	n.global_position = _punto_de_patrulla(0)
	n.look_at(_punto_de_patrulla(1), Vector3.UP)
	_punto_patrulla = 1
	martillo_enemigo.ir_a(_punto_de_patrulla(1))


func _punto_de_patrulla(i: int) -> Vector3:
	var a := TAU * float(i % PATRULLA_PUNTOS) / PATRULLA_PUNTOS
	return PATRULLA_CENTRO + Vector3(cos(a), 0.0, sin(a)) * PATRULLA_RADIO + Vector3(0, PLANO, 0)


func _process(delta: float) -> void:
	super(delta)
	if _patrullando and is_instance_valid(martillo_enemigo) and martillo_enemigo.falta() < 80.0:
		_punto_patrulla += 1
		martillo_enemigo.ir_a(_punto_de_patrulla(_punto_patrulla))
	_t_ping -= delta
	if _t_ping <= 0.0:
		_t_ping = PING_CADA
		if is_instance_valid(ascua_ping):
			PingSonar.lanzar(ascua_ping.nave)
	if not _automatico:
		_revisar_final()


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	if is_instance_valid(martillo_enemigo) and blanco == martillo_enemigo.nave:
		impactos_martillo += 1
		dano_martillo += dano
	super(blanco, dano, distancia, arma, tirador)


func _unhandled_input(e: InputEvent) -> void:
	if not _automatico:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_H:
				hud.visible = not hud.visible
				get_viewport().set_input_as_handled()
				return
			if e.keycode == KEY_X:
				_alternar_enemigas()
				get_viewport().set_input_as_handled()
				return
			# Apuntando bengalas o el Aliento, Esc solo deja de apuntar (lo atiende super).
			if e.keycode == KEY_ESCAPE and not bengalas.activa and not punteria_aliento.activa():
				hud.pausar()
				get_viewport().set_input_as_handled()
				return
	super(e)


# --- Capturas ------------------------------------------------------------------------

func _guion_capturas() -> String:
	return "res://escenas/capturas/ui_batalla.gd"
