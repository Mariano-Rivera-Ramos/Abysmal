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
	super()
	_crear_enemigas()
	_texto.visible = false
	# Aquí se juzga cómo se ve la batalla: sin los círculos de luz.
	_solo_luz_natural = true
	_aplicar_luz_natural()
	if not _automatico:
		crear_flota(tamano_inicial)
		get_window().mode = Window.MODE_MAXIMIZED


# --- Dificultad -----------------------------------------------------------------------

## Las capturas, siempre en el mismo nivel, para poder compararlas.
func _nivel_inicial() -> int:
	return AjustesBatalla.dificultad if _argumento("--capturas") == "" else AjustesBatalla.POR_DEFECTO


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
	poner_nivel(i)  # cambia el perfil y borra lo explorado
	vision.activa = true
	vision.contactos.clear()
	vision.identificadas.clear()
	get_tree().call_group(PingSonar.GRUPO, &"queue_free")
	_atacantes.clear()
	_persecuciones.clear()
	_sueltas.clear()
	_automaticas.clear()
	Hundimiento.limpiar(self)
	if arca.esta_hundida:
		_crear_arca()
	arca.dano_recibido = 0.0
	arca.reiniciar_esperas()
	arca.fuego_libre = false
	_registro.clear()
	_impactos.clear()
	impactos_martillo = 0
	dano_martillo = 0.0
	# Lo que siga en el agua (disparos, torpedos, bengalas) se va con la flota que lo lanzó.
	for c in get_children():
		if c is DisparoArma or c is Torpedo or c is Bengala or c is BrasaBengala:
			c.queue_free()
	# Formación de salida y sin fuego libre, como al abrir la escena.
	tipo = FormacionFlota.Tipo.ESCOLTA
	crear_flota(_tamano)
	fuego_libre(false, motores)
	_reponer_enemigas()
	terminada = false
	bengalas.reiniciar()
	hud.reiniciar()


# --- Final de la batalla --------------------------------------------------------------

## Repite la batalla con la misma dificultad (botón del panel final).
func repetir_batalla() -> void:
	reiniciar_con_dificultad(_nivel)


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
	return PERFILES[i]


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
	add_child(oidos)
	_nodos_ia.append(oidos)


## Un grupo enemigo con la IA estándar, en el primero de `puntos` y mirando al
## oeste. `ya_creadas`: naves que ya están en la escena y se unen al grupo.
func _crear_ia(nombre: String, disenos: Array, puntos: Array[Vector3], formacion := FormacionFlota.Tipo.CUNA, separacion_ := 120.0, ya_creadas: Array[MotorNave] = []) -> IaFlota:
	var lista: Array[MotorNave] = []
	for i in disenos.size():
		var d: DisenoNave = disenos[i]
		var n: Node3D = d.casco.modelo.instantiate()
		n.name = "%s enemiga %s %d" % [nombre, d.casco.nombre, i + 1]
		add_child(n)
		n.global_position = Vector3(puntos[0].x + i * 60.0, PLANO, puntos[0].z)
		n.rotation.y = PI * 0.5
		var arm := ArmamentoNave.montar(n, d, 1, _afinacion_enemiga())
		arm.impacto.connect(_al_impacto.bind(n.name))
		var m := MotorNave.montar(n, d.casco)
		m.mapa = _mapa.get_node("Relieve")
		arm.giro_grados_s = m.giro_grados_s
		arm.hundida.connect(_al_hundirse_enemiga)
		arm.herida.connect(_alertar)
		lista.append(m)
	enemigas.append_array(lista)
	lista.append_array(ya_creadas)
	var g := GrupoFlota.new()
	add_child(g)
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
	add_child(ia)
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
	return FlotaJugador.equipar(super(n), _argumento("--capturas") != "")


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

func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	if "--solo-final" in OS.get_cmdline_user_args():
		await _capturar_final(carpeta)
		get_tree().quit()
		return
	if "--solo-bengalas" in OS.get_cmdline_user_args():
		await _capturar_bengalas(carpeta)
		get_tree().quit()
		return
	if "--solo-apuntar-aliento" in OS.get_cmdline_user_args():
		await _capturar_apuntar_aliento(carpeta)
		get_tree().quit()
		return
	if "--solo-ayuda" in OS.get_cmdline_user_args():
		await _capturar_ayuda(carpeta)
		get_tree().quit()
		return
	if "--solo-ping" in OS.get_cmdline_user_args():
		await _capturar_ping(carpeta)
		get_tree().quit()
		return
	# Mide y fotografía con los blancos enteros.
	ArmamentoNave.naves_hundibles = false
	await _esperar(0.5)
	if "--punteria" in OS.get_cmdline_user_args():
		await _medir_punteria(carpeta)
		get_tree().quit()
		return
	_texto.visible = false
	crear_flota(tamano_inicial)
	await _esperar(1.5)
	# 1. Al empezar: flota quieta, oculta, todas elegidas.
	_vista(_centro_flota(), 1400.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "01_ui_inicio")
	# 2. Un grupo de cinco elegido y a toda máquina hacia la avanzada.
	seleccion.clear()
	seleccion.append_array(motores.slice(0, 5))
	_automatico = false
	poner_formacion(FormacionFlota.Tipo.CUNA)
	ordenar(_centro_flota().lerp(POS_ARCA, 0.45), NAN, false, GrupoFlota.TODA)
	await _esperar(4.0)
	_pivote.position = _centro_flota()
	await _esperar(0.5)
	await _foto(carpeta, "02_ui_grupo_toda_maquina")
	# 3. Todas atacan al Martillo de la avanzada: se acercan y disparan (el medidor sube a Delatada).
	seleccion = motores.duplicate()
	atacar(martillo_enemigo.nave, GrupoFlota.TODA)
	var t := 0.0
	while t < 40.0 and dano_martillo < 1.0:
		await _esperar(0.5)
		t += 0.5
		_pivote.position = _pivote.position.lerp(_centro_flota().lerp(POS_ARCA, 0.4), 0.3)
	await _esperar(4.0)
	print("Grupos enemigos despiertos tras atacar a la avanzada: ", ias.filter(func(ia): return ia.activa).map(func(ia): return ia.name))
	await _esperar(12.0)
	await _foto(carpeta, "03_ui_atacando")
	print("Disparos de la avanzada: ", enemigas.slice(0, 3).reduce(func(a, m): return a + ArmamentoNave.de(m.nave).disparos_hechos, 0))
	# 4. Una sola nave elegida desde su tarjeta.
	seleccion.clear()
	seleccion.append(motores[1])
	await _esperar(0.5)
	await _foto(carpeta, "04_ui_una_nave")
	# 5-7. Cada botón de dificultad reinicia el escenario con su niebla y su luz.
	var nombres := ["couch_general", "comandante", "abisal"]
	for i in 3:
		reiniciar_con_dificultad(i)
		await _esperar(3.0)
		_vista(_centro_flota().lerp(PATRULLA_CENTRO, 0.5), 1600.0, -60.0)
		await _esperar(1.0)
		await _foto(carpeta, "%02d_dificultad_%s" % [5 + i, nombres[i]])
	# 8. En Armchair, todas atacan al Martillo enemigo mientras se mueve.
	reiniciar_con_dificultad(0)
	_patrullar_martillo()
	await _esperar(1.0)
	seleccion = motores.duplicate()
	atacar(martillo_enemigo.nave, GrupoFlota.TODA)
	await _seguir_al_martillo(30.0)
	print("Impactos en el Martillo enemigo en 30 s: ", impactos_martillo)
	await _foto(carpeta, "08_atacando_martillo_en_movimiento")
	# 9-11. El despliegue enemigo sin niebla: todo, la avanzada y la armada.
	reiniciar_con_dificultad(0)
	vision.activa = false
	for v in [["09_despliegue", Vector3(-100, 0, 0), 3000.0], ["10_avanzada", POS_ARCA, 700.0], ["11_armada", POS_ARMADA, 1300.0]]:
		_vista(v[1], v[2], -60.0)
		await _esperar(1.5)
		await _foto(carpeta, v[0])
	get_tree().quit()


## La batalla con su botón de ayuda, el glosario abierto encima y la vuelta.
func _capturar_ayuda(carpeta: String) -> void:
	crear_flota(tamano_inicial)
	_vista(_centro_flota(), 900.0, -60.0)
	await _esperar(2.0)
	await _foto(carpeta, "01_boton_ayuda")
	hud.abrir_glosario()
	await _esperar(3.0)
	await _foto(carpeta, "02_glosario_sobre_la_batalla")
	hud.cerrar_glosario()
	await _esperar(0.5)
	await _foto(carpeta, "03_de_vuelta")


## Un ping tuyo, con lo que marca, y otro enemigo, que delata a quien lo lanza.
func _capturar_ping(carpeta: String) -> void:
	_texto.visible = false
	crear_flota(10)
	await _esperar(1.5)
	_vista(_centro_flota(), 2600.0, -65.0)
	ping()
	await _esperar(0.5)
	await _foto(carpeta, "01_ping_onda")
	await _esperar(1.5)
	await _foto(carpeta, "02_ping_marca_enemigos")
	print("Enemigas marcadas por el ping: %d de %d" % [vision.contactos_actuales().filter(func(c): return vision.identificadas.has(c.unidad)).size(), enemigos().size()])
	await _esperar(12.0)
	vision.contactos.clear()
	vision.identificadas.clear()
	var quien: Node3D = null
	for n in enemigos():
		if quien == null or MotorNave.distancia_plana(n.global_position, _centro_flota()) < MotorNave.distancia_plana(quien.global_position, _centro_flota()):
			quien = n
	var p := PingSonar.lanzar(quien)
	if p == null:
		p = PingSonar.ultimo_de(quien)  # acaba de hacer uno por su cuenta
	await _esperar(0.8)
	await _foto(carpeta, "03_ping_enemigo")
	print("Ping de %s, oído por tu flota: %s" % [quien.name, "sí" if p.oido_por.has(0) else "no"])


## Hunde el Crisol enemigo y luego tu flota, y fotografía cada resultado.
func _capturar_final(carpeta: String) -> void:
	crear_flota(5)
	_automatico = false
	await _esperar(1.0)
	arca.recibir_dano(1e6)
	await _esperar(2.0)
	await _foto(carpeta, "01_victoria")
	repetir_batalla()
	await _esperar(1.0)
	for m in motores.duplicate():
		ArmamentoNave.de(m.nave).recibir_dano(1e6)
	await _esperar(2.0)
	await _foto(carpeta, "02_derrota")


## Puntería de bengalas con el ratón, en Staff y en Línea: tres zonas
## puestas y el cursor en una cuarta; luego, la salva encendida.
func _capturar_bengalas(carpeta: String) -> void:
	crear_flota(5)
	for nivel in [1, 2]:
		reiniciar_con_dificultad(nivel)
		var nombre: String = ["", "comandante", "abisal"][nivel]
		_vista(_centro_flota(), 900.0, -60.0)
		await _esperar(2.0)
		bengalas.alternar()
		for p in [Vector2(760, 330), Vector2(960, 300), Vector2(1160, 330)]:
			_clic_bengala(p)
		var mover := InputEventMouseMotion.new()
		mover.position = Vector2(1330, 480)
		bengalas.entrada(mover)
		await _esperar(0.3)
		await _foto(carpeta, "bengalas_%s_1_zonas" % nombre)
		_clic_bengala(Vector2(1160, 330))
		var encendidas := func(): return get_children().filter(func(n): return n is Bengala and n.encendida()).size() == 3
		await _hasta(encendidas, 30.0)
		await _esperar(1.0)
		await _foto(carpeta, "bengalas_%s_2_encendidas" % nombre)


## Pasa por dos Arcas, un Crisol y un Tenebrario, y dispara el Crisol a un punto.
func _capturar_apuntar_aliento(carpeta: String) -> void:
	crear_flota(5)
	motores.append(_nave(TENEBRARIO, salida() + Vector3(0, 0, 500)))
	seleccion.clear()
	_vista(_centro_flota(), 1300.0, -60.0)
	await _esperar(2.0)
	var mover := InputEventMouseMotion.new()
	for nombre in ["1_crisol", "2_tenebrario", "3_crisol_otra_vez"]:
		punteria_aliento.siguiente()
		mover.position = Vector2(1350, 330)
		punteria_aliento.entrada(mover)
		await _esperar(0.5)
		await _foto(carpeta, "apuntar_%s" % nombre)
	disparar_aliento(punteria_aliento.arca, _punto_bajo_raton(mover.position))
	await _esperar(6.0)
	await _foto(carpeta, "apuntar_4_cargando")


func _clic_bengala(pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	for pulsado in [true, false]:
		e.pressed = pulsado
		bengalas.entrada(e)


## Deja correr el ataque con la cámara entre la flota y el Martillo enemigo.
func _seguir_al_martillo(segundos: float) -> void:
	for i in int(segundos / 0.5):
		await _esperar(0.5)
		_pivote.position = _pivote.position.lerp(_centro_flota().lerp(martillo_enemigo.nave.global_position, 0.5), 0.3)


## Toda la flota ataca al Martillo enemigo que patrulla, 40 s sin tiro
## adelantado y 40 s con él, desde el mismo reinicio en Armchair.
## Imprime impactos, disparos y porcentaje de acierto de cada vuelta.
func _medir_punteria(carpeta: String) -> void:
	_texto.visible = false
	crear_flota(10)
	for anticipar in [false, true]:
		ArmamentoNave.anticipar = anticipar
		reiniciar_con_dificultad(0)
		_patrullar_martillo()
		await _esperar(1.0)
		for m in motores:
			ArmamentoNave.de(m.nave).disparos_hechos = 0
		impactos_martillo = 0
		dano_martillo = 0.0
		seleccion = motores.duplicate()
		atacar(martillo_enemigo.nave, GrupoFlota.TODA)
		await _seguir_al_martillo(40.0)
		var disparos := 0
		for m in motores:
			disparos += ArmamentoNave.de(m.nave).disparos_hechos
		var nombre := "con_anticipacion" if anticipar else "sin_anticipacion"
		print("Puntería %s: %d impactos de %d disparos (%.1f %%), %.0f de daño en 40 s" % [nombre, impactos_martillo, disparos, 100.0 * impactos_martillo / maxf(disparos, 1.0), dano_martillo])
		await _foto(carpeta, "punteria_%s" % nombre)
	ArmamentoNave.anticipar = true
