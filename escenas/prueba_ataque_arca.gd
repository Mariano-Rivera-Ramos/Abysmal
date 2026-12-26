## Prueba de ataques contra un Arca enemiga quieta, con la niebla de guerra.
## Junta tres pruebas: el movimiento y las formaciones (hereda de
## prueba_movimiento.gd, así que se mueve igual), los ataques de la Forja
## (ArmamentoNave) y la niebla (SistemaVision). El Arca de la Forja es el
## Crisol (biblia: tecnologia/naves.md#el-arca); la enemiga lleva la afinación
## zafiro y no se mueve.
##
## Todo disparo abre la niebla mientras brilla: fogonazos, trazos, impactos,
## explosiones de torpedo y el Aliento dejan ver un momento la zona.
##
## Órdenes de ataque, como en Age of Empires:
##   Clic derecho sobre un enemigo (que se vea, o su marca de sonar): las
##   elegidas lo atacan. Se acercan hasta tenerlo a tiro y disparan; si se mueve,
##   lo siguen. Doble clic: van a toda máquina. El objetivo dura hasta la
##   siguiente orden: un clic de movimiento lo suelta.
##   Sin objetivo marcado, cada nave dispara sola al enemigo visible más cercano
##   que tenga a tiro (en Línea, solo a lo que alumbra algo: no delata a ciegas).
##
## Teclas (además de las de la prueba de movimiento):
##   Espacio   fuego libre de las elegidas contra el Arca
##   Q         torpedos: las elegidas salen de la formación, giran y lanzan
##   E         superarma del Arca propia: Aliento de Batis o Apagavelas (gira,
##             carga 15 s y dispara). Sin naves elegidas, pasa de un Arca a otra
##             para elegir con el ratón a dónde dispara cada una
##             (nucleo/interfaz/punteria_aliento.gd)
##   P         purgar las torretas de las elegidas
##   X         el Arca enemiga abre fuego / deja de disparar
##   V         nivel de niebla: Armchair · Staff · Línea
##   N         niebla sí / no        C  recuadros de contacto sí / no
##   O         (Línea) sin círculos de luz: sin realce ni luz de lectura ni luz
##             ambiente; solo alumbran gemas, motores, disparos y explosiones
##   (las naves sin casco se hunden y quedan en el fondo; R las repone)
##   B         apuntar bengalas: clic izq. pone zonas (una por nave elegida con
##             la suya cargada), clic der. quita la última y otro clic izq.
##             sobre la última, o B, dispara; doble clic izq. repite la salva
##             anterior; Esc sale (nucleo/interfaz/punteria_bengalas.gd)
##   Z         cámara al Arca        R  reiniciar daño y esperas
##   K         ping de sonar activo de una de las elegidas (la de más alcance)
##   J         naves enemigas en sigilo sí / no (para ver que el sonar pasivo
##             deja de oírlas aunque se muevan)
## Una orden de movimiento devuelve a las naves a la formación.
##
## Capturas: godot --path . res://escenas/prueba_ataque_arca.tscn -- --capturas=<carpeta>
## Añade --sin-circulos para hacerlas sin círculos de luz.
## Añade --solo-angulo para comparar los disparos de la flota de 20 sin y con
## naves en ángulo, con una foto de cerca de cada caso.
## Añade --solo-bengala para hacer solo la caída de la brasa de la bengala.
## Añade --solo-hundimiento para hacer solo la caída de tres naves, paso a paso.
## Añade --solo-aliento para hacer solo el disparo del Aliento, paso a paso (con
## --fixed-fps 60 los momentos salen exactos).
## Añade --solo-apagavelas para lo mismo con un Tenebrario en lugar del Crisol.
extends "res://escenas/prueba_movimiento.gd"

const TENEBRARIO := preload("res://datos/cascos/hadal/diseno_tenebrario.tres")
const ZAFIRO := preload("res://datos/afinaciones/zafiro_hielo.tres")
const BENGALA := preload("res://datos/proyectiles/bengala.tres")
## A campo abierto, a unos 750 m de donde sale la flota.
const POS_ARCA := Vector3(-760, 40, 160)

var arca: ArmamentoNave
var bengalas: PunteriaBengalas
var punteria_aliento := PunteriaAliento.new(self)
var _registro: Array[String] = []
## tirador -> impactos en el Arca (para las capturas).
var _impactos := {}
## Distancia a la que se acerca el grupo para atacar, en fracción del alcance.
const ACERCARSE := 0.7
## Cada cuánto se revisan las persecuciones y el disparo automático (s).
const REVISION := 0.5
## Disparo automático al enemigo visible más cercano (la demostración lo apaga
## mientras dura el recorrido guiado).
var disparo_automatico := true
## Órdenes de ataque: nave -> objetivo marcado con el clic derecho.
var _atacantes := {}
## Persecución de cada grupo que ataca: grupo -> {objetivo, donde}.
var _persecuciones := {}
## Naves que atacan fuera de su grupo porque desde su puesto en la formación no
## llegaban: nave -> dónde estaba el objetivo al mandarlas.
var _sueltas := {}
## Naves que disparan por su cuenta al más cercano (sin orden).
var _automaticas := {}
## Naves con alto el fuego: no disparan solas, ni al más cercano ni al objetivo
## marcado, hasta que se levante o reciban una orden de ataque.
var _alto_fuego := {}
var _t_revision := 0.0
## Aro rojo sobre cada objetivo marcado de las elegidas: objetivo -> anillo.
var _aros_objetivo := {}
var _mat_objetivo: StandardMaterial3D


func _ready() -> void:
	_crear_arca()
	_montar_vision(_nivel_inicial())
	$Interfaz.move_child(marcas, 0)
	bengalas = PunteriaBengalas.new()
	bengalas.name = "PunteriaBengalas"
	bengalas.escena = self
	$Interfaz.add_child(bengalas)
	$Interfaz.move_child(bengalas, 1)
	vision.ping_enemigo.connect(func(_u): _avisar("Ping enemigo: marcado dónde está quien lo lanzó.", 4.0))
	super()
	# En el abismo no hay luz de trabajo: lo que se ve lo alumbran las armas.
	_luz.visible = false


## Índice de PERFILES con el que se abre la escena.
func _nivel_inicial() -> int:
	return 2


## Dónde está el Arca enemiga (otras escenas la ponen en otro sitio).
func pos_arca() -> Vector3:
	return POS_ARCA


func _crear_arca() -> void:
	# Mirando a la flota, algo de costado para que se vean los impactos en el flanco.
	arca = _crear_quieta(_diseno_arca(), "Arca enemiga", pos_arca(), PI * 0.5 + 0.5)


func _diseno_arca() -> DisenoNave:
	return CRISOL


## El color de las gemas enemigas: otro que el tuyo, aunque lleven las mismas naves.
func _afinacion_enemiga() -> Afinacion:
	return ZAFIRO


## Una nave enemiga que no se mueve ni dispara por su cuenta.
func _crear_quieta(diseno: DisenoNave, nombre: String, pos: Vector3, rumbo: float) -> ArmamentoNave:
	var n: Node3D = diseno.casco.modelo.instantiate()
	n.name = nombre
	add_child(n)
	n.position = pos
	n.rotation.y = rumbo
	var arm := ArmamentoNave.montar(n, diseno, 1, _afinacion_enemiga())
	arm.giro_grados_s = 0.0
	arm.impacto.connect(_al_impacto.bind(n.name))
	arm.hundida.connect(_al_hundirse_enemiga)
	# Un motor quieto (sin proceso) solo para que la flota la rodee y no la atraviese.
	var m := MotorNave.montar(n, diseno.casco)
	m.parar()
	m.process_mode = Node.PROCESS_MODE_DISABLED
	return arm


## Una nave enemiga se hunde. Las que la atacaban buscan otro blanco solas
## (_revisar_ataques).
func _al_hundirse_enemiga(n: Node3D) -> void:
	_anotar("%s se hunde" % n.name)
	_t_revision = 0.0


func _al_hundirse(n: Node3D, m: MotorNave) -> void:
	super(n, m)
	for d in [_atacantes, _sueltas, _automaticas, _alto_fuego]:
		d.erase(m)
	_anotar("%s se hunde" % n.name)


## Si el Arca enemiga está hundida, quita el pecio y pone otra en su sitio.
func _reponer_arca() -> void:
	if arca.esta_hundida:
		Hundimiento.limpiar(self, 1)
		_crear_arca()


func _disenos_flota(n: int) -> Array[DisenoNave]:
	if "--solo-apagavelas" in OS.get_cmdline_user_args():
		return [TENEBRARIO]
	return super(n)


func crear_flota(n: int) -> void:
	super(n)
	_alto_fuego.clear()
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = arca.nave
		arm.giro_grados_s = m.giro_grados_s
		if not arm.impacto.is_connected(_al_impacto):
			arm.impacto.connect(_al_impacto.bind(m.nave.name))


func ordenar(punto: Vector3, rumbo := NAN, en_cola := false, marcha := GrupoFlota.TODA) -> void:
	var lista: Array[MotorNave] = motores if _automatico else seleccion
	for m in lista:
		ArmamentoNave.de(m.nave).orientar = false
	# Una orden de movimiento suelta el objetivo marcado.
	soltar_objetivo(lista)
	super(punto, rumbo, en_cola, marcha)


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	if blanco == arca.nave:
		_impactos[tirador] = _impactos.get(tirador, 0) + 1
	_anotar("%s → %s: %s %.0f (%.0f m)" % [tirador, blanco.name, arma, dano, distancia])


func _anotar(linea: String) -> void:
	_registro.push_front(linea)
	if _registro.size() > 6:
		_registro.resize(6)


# --- Órdenes de ataque ------------------------------------------------------------

func _elegidas() -> Array[MotorNave]:
	return motores if _automatico or seleccion.is_empty() else seleccion


func fuego_libre(activo: bool, lista: Array[MotorNave] = []) -> void:
	for m in (lista if not lista.is_empty() else _elegidas()):
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = _objetivo_de(arm)
		arm.fuego_libre = activo
		_automaticas.erase(m)


## ¿Tiene permiso para disparar? Con el disparo automático, sí mientras no esté
## en alto el fuego, aunque ahora mismo no tenga a nadie a tiro.
func puede_disparar(m: MotorNave) -> bool:
	if _alto_fuego.has(m):
		return false
	return disparo_automatico or ArmamentoNave.de(m.nave).fuego_libre


## Alto el fuego de esas naves (o levantarlo). Dura aunque se muevan: el
## disparo automático las salta. También anula los torpedos que esperaban a que
## la nave terminara de girar.
func alto_el_fuego(activo: bool, lista: Array[MotorNave]) -> void:
	for m in lista:
		var arm := ArmamentoNave.de(m.nave)
		_automaticas.erase(m)
		if activo:
			_alto_fuego[m] = true
			arm.fuego_libre = false
			arm.cancelar_torpedos_al_apuntar()
			continue
		_alto_fuego.erase(m)
		if _atacantes.has(m) and ArmamentoNave.viva(_atacantes[m]):
			arm.objetivo = _atacantes[m]
			arm.fuego_libre = true
		elif not disparo_automatico:
			arm.objetivo = _objetivo_de(arm)
			arm.fuego_libre = true
	# Las que se quedan sin objetivo marcado buscan blanco ya, sin esperar.
	_t_revision = 0.0


## Botón y tecla de fuego: si alguna puede disparar, callan todas; si no, se
## levanta el alto el fuego.
func alternar_fuego() -> void:
	var lista := _elegidas()
	alto_el_fuego(lista.any(puede_disparar), lista)


## El objetivo marcado de la nave; si no tiene, el Arca enemiga; si se hundió,
## el enemigo visible más cercano (null si no hay).
func _objetivo_de(arm: ArmamentoNave) -> Node3D:
	if ArmamentoNave.viva(arm.objetivo):
		return arm.objetivo
	if not arca.esta_hundida:
		return arca.nave
	return _visible_mas_cercana(arm)


## El enemigo visible más cercano a esa nave (null si no hay).
func _visible_mas_cercana(arm: ArmamentoNave) -> Node3D:
	var mejor: Node3D = null
	for n in enemigos().filter(_visible):
		if mejor == null or MotorNave.distancia_plana(arm.nave.global_position, n.global_position) < MotorNave.distancia_plana(arm.nave.global_position, mejor.global_position):
			mejor = n
	return mejor


# --- Clic derecho sobre un enemigo -------------------------------------------------

## Naves enemigas (de otro bando) que hay en la escena.
func enemigos() -> Array[Node3D]:
	var lista: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group(ArmamentoNave.GRUPO):
		var arm := ArmamentoNave.de(n)
		if arm and arm.bando != 0 and not (n as Node).is_queued_for_deletion():
			lista.append(n)
	return lista


func _visible(n: Node3D) -> bool:
	return not vision.activa or vision.visibilidad_de(n) > 0.3


## ¿La ve el jugador? Las suyas, siempre.
func a_la_vista(n: Node3D) -> bool:
	return ArmamentoNave.de(n).bando == 0 or _visible(n)


## El enemigo bajo el cursor: uno que se ve, o la marca de sonar de uno que no
## se ve (se pincha la marca, no donde está de verdad).
func enemigo_bajo_raton(pos: Vector2) -> Node3D:
	var donde := {}
	for n in enemigos():
		if _visible(n):
			donde[n] = ArmamentoNave.centro_global_de(n)
	if vision.activa:
		for c in vision.contactos_actuales():
			if is_instance_valid(c.unidad) and not c.torpedo and not donde.has(c.unidad) and c.unidad in enemigos():
				donde[c.unidad] = c.posicion
	var mejor: Node3D = null
	var mejor_d := INF
	for n in donde:
		var d := _distancia_clic(pos, donde[n], ArmamentoNave.de(n).radio_en_planta())
		if d < mejor_d:
			mejor_d = d
			mejor = n
	return mejor


func _soltar_derecho(pos: Vector2, en_cola := false) -> void:
	if _der_desde != null and not seleccion.is_empty() and pos.distance_to(_der_pantalla) < 12.0:
		var obj := enemigo_bajo_raton(pos)
		if obj:
			_der_desde = null
			if _der_doble:
				acelerar()
			else:
				atacar(obj)
			return
	super(pos, en_cola)


## Las elegidas atacan a `objetivo`: se acercan hasta tenerlo a tiro, disparan
## y lo siguen si se mueve. Dura hasta la siguiente orden.
func atacar(objetivo: Node3D, marcha := GrupoFlota.SIGILO) -> void:
	if _automatico:
		seleccion = motores.duplicate()
	if seleccion.is_empty() or objetivo == null:
		return
	soltar_objetivo(seleccion)
	var g := _grupo_listo()
	g.cola.clear()
	g.poner_marcha(marcha)
	for m in g.motores:
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = objetivo
		arm.fuego_libre = true
		arm.orientar = false
		_atacantes[m] = objetivo
		_automaticas.erase(m)
		_alto_fuego.erase(m)
	_persecuciones[g] = {"objetivo": objetivo, "donde": Vector3.INF, "intentos": 0}
	_perseguir(g)


## Quita el objetivo marcado a esas naves (dejan de disparar; el disparo
## automático vuelve a buscarles blanco).
func soltar_objetivo(lista: Array[MotorNave]) -> void:
	for m in lista:
		_sueltas.erase(m)
		if _atacantes.has(m):
			_atacantes.erase(m)
			ArmamentoNave.de(m.nave).fuego_libre = false
	for g in _persecuciones.keys():
		if not is_instance_valid(g) or not g.motores.any(func(m): return _atacantes.has(m)):
			_persecuciones.erase(g)


## Alcance al que todas llegan con su arma principal (la torreta de más
## alcance de cada una).
static func alcance_de(lista: Array[MotorNave]) -> float:
	var a := INF
	for m in lista:
		var mejor := ArmamentoNave.de(m.nave).alcance_principal()
		if mejor > 0.0:
			a = minf(a, mejor)
	return a if a < INF else 500.0


## ¿Tiene `obj` al alcance de su arma principal, con algo de margen?
static func _a_tiro(m: MotorNave, obj: Node3D) -> bool:
	return MotorNave.distancia_plana(m.nave.global_position, obj.global_position) <= ArmamentoNave.de(m.nave).alcance_principal() * 0.95


## Dirección (en el plano) desde `en` hacia `pos`; al este si están encima.
static func _hacia_fuera(en: Vector3, pos: Vector3) -> Vector3:
	var d := pos - en
	d.y = 0.0
	return d.normalized() if d.length() >= 1.0 else Vector3.RIGHT


## Si alguna nave del grupo no tiene el objetivo a tiro, el grupo se acerca
## hasta ACERCARSE del alcance, mirando al objetivo. Si ya lo tienen todas, se
## queda donde está.
func _perseguir(g: GrupoFlota) -> void:
	var p: Dictionary = _persecuciones[g]
	var obj: Node3D = p.objetivo
	var en := obj.global_position
	p.donde = en
	var alcance := alcance_de(g.motores)
	var medio := MotorNave.centro_de(g.motores)
	var lejos := 0.0
	for m in g.motores:
		lejos = maxf(lejos, MotorNave.distancia_plana(m.nave.global_position, en))
	if lejos <= alcance * 0.9:
		if g.ocupado():
			g.mover_a(medio, g.rumbo)
		return
	var desde := _hacia_fuera(en, medio)
	var punto := en + desde * alcance * ACERCARSE
	g.mover_a(punto, MotorNave.rumbo_de(-desde))


## Una nave sola va a ACERCARSE de su alcance del objetivo, por su lado, y se
## queda mirándolo.
func _acercar_sola(m: MotorNave, obj: Node3D) -> void:
	var en := obj.global_position
	var desde := _hacia_fuera(en, m.nave.global_position)
	var punto := en + desde * ArmamentoNave.de(m.nave).alcance_principal() * ACERCARSE
	punto.y = m.nave.global_position.y
	var rumbo := MotorNave.rumbo_de(-desde)
	var ruta := RutasMapa.de(m.mapa).ruta(m.nave.global_position, punto, m.holgura()) if m.mapa else PackedVector3Array()
	if ruta.size() > 1:
		m.ir_por(ruta, rumbo)
	else:
		m.ir_a(punto, rumbo)
	_sueltas[m] = en


## Cada medio segundo: los grupos que atacan siguen a su objetivo y las naves
## sin orden disparan al enemigo visible más cercano que tengan a tiro.
func _revisar_ataques(delta: float) -> void:
	_t_revision -= delta
	if _t_revision > 0.0:
		return
	_t_revision = REVISION
	var sin_blanco: Array[MotorNave] = []
	for m in _atacantes.keys():
		if not is_instance_valid(m):
			_atacantes.erase(m)
		elif not ArmamentoNave.viva(_atacantes[m]):
			sin_blanco.append(m)
	# Su objetivo se hundió: vuelven al disparo automático.
	soltar_objetivo(sin_blanco)
	for g in _persecuciones.keys():
		var p: Dictionary = _persecuciones[g]
		if not is_instance_valid(g) or g.motores.is_empty() or not ArmamentoNave.viva(p.objetivo):
			_persecuciones.erase(g)
			continue
		var obj: Node3D = p.objetivo
		var se_movio: float = MotorNave.distancia_plana(obj.global_position, p.donde)
		var alcance := alcance_de(g.motores)
		var lejanas: Array[MotorNave] = []
		for m in g.motores:
			if not _a_tiro(m, obj):
				lejanas.append(m)
		if se_movio > alcance * 0.15:
			p.intentos = 0
			_perseguir(g)
		elif not lejanas.is_empty() and not g.ocupado():
			if p.intentos == 0:
				p.intentos = 1
				_perseguir(g)
			else:
				# Ya se acercó y desde su puesto en la formación alguna sigue sin
				# llegar (formación muy abierta): esas salen y buscan su propio
				# puesto de tiro.
				for m in lejanas:
					g.quitar(m)
					_acercar_sola(m, obj)
	for m in _sueltas.keys():
		if not is_instance_valid(m) or not _atacantes.has(m):
			_sueltas.erase(m)
			continue
		var obj: Node3D = _atacantes[m]
		var donde: Vector3 = _sueltas[m]
		if MotorNave.distancia_plana(obj.global_position, donde) > 100.0 or (not _a_tiro(m, obj) and m.falta() < MotorNave.LLEGADA * 3):
			_acercar_sola(m, obj)
	if _automatico or not disparo_automatico:
		return
	var lista := enemigos().filter(_visible)
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		if _alto_fuego.has(m) or _atacantes.has(m) or arm.orientar or (arm.fuego_libre and not _automaticas.has(m)):
			continue
		var alcance := arm.alcance_principal()
		var mejor: Node3D = null
		var mejor_d := alcance
		for n in lista:
			var d := MotorNave.distancia_plana(m.nave.global_position, n.global_position)
			if d < mejor_d:
				mejor_d = d
				mejor = n
		if mejor:
			arm.objetivo = mejor
			arm.fuego_libre = true
			_automaticas[m] = true
		elif _automaticas.has(m):
			arm.fuego_libre = false
			_automaticas.erase(m)


## Aro rojo en los objetivos marcados de las elegidas.
func _dibujar_objetivos() -> void:
	var marcados := {}
	for m in seleccion:
		if _atacantes.has(m) and ArmamentoNave.viva(_atacantes[m]):
			marcados[_atacantes[m]] = true
	for n in _aros_objetivo.keys():
		if not marcados.has(n):
			_aros_objetivo[n].queue_free()
			_aros_objetivo.erase(n)
	for n in marcados:
		if not _aros_objetivo.has(n):
			if _mat_objetivo == null:
				_mat_objetivo = DibujoOrdenes.material(Color(1.0, 0.15, 0.1, 0.85))
			var r := ArmamentoNave.de(n).radio_en_planta() * 1.15
			_aros_objetivo[n] = _anillo(r, maxf(3.0, r * 0.08), _mat_objetivo)
		_aros_objetivo[n].global_position = (n as Node3D).global_position + Vector3(0, -6, 0)
	# Con naves elegidas, el cursor en cruz sobre un enemigo que se puede atacar.
	var cruz := not seleccion.is_empty() and not _automatico and enemigo_bajo_raton(get_viewport().get_mouse_position()) != null
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if cruz else Input.CURSOR_ARROW)


## Saca la nave de su formación y la deja girando hacia el Arca (los tubos y
## el Aliento son fijos: hay que orientar la nave entera).
func _apuntar(m: MotorNave) -> ArmamentoNave:
	GrupoFlota.sacar([m], grupos)
	m.parar()
	var arm := ArmamentoNave.de(m.nave)
	arm.objetivo = _objetivo_de(arm)
	arm.orientar = true
	_automaticas.erase(m)
	return arm


func torpedos(lista: Array[MotorNave] = []) -> void:
	for m in (lista if not lista.is_empty() else _elegidas()):
		var arm := ArmamentoNave.de(m.nave)
		if arm.tubos.is_empty() or arm.torpedos_listos() == 0 or _objetivo_de(arm) == null:
			continue
		_apuntar(m).lanzar_torpedos_al_apuntar()


## La primera nave de la lista que tiene superarma de proa (null si ninguna).
static func _con_aliento(lista: Array) -> MotorNave:
	for m: MotorNave in lista:
		if ArmamentoNave.de(m.nave).nombre_superarma() != "":
			return m
	return null


## Tus Arcas: las naves con superarma de proa.
func arcas() -> Array[MotorNave]:
	return motores.filter(func(m): return ArmamentoNave.de(m.nave).nombre_superarma() != "")


## El Arca de la que habla el botón Aliento (null si no tienes).
func arca_del_aliento() -> MotorNave:
	return punteria_aliento.arca if punteria_aliento.activa() else _con_aliento(_elegidas() + motores)


## Con naves elegidas, su Arca carga contra su blanco (o cancela la carga); sin
## ninguna, pasa a la siguiente Arca para elegir a dónde dispara.
func aliento() -> void:
	if seleccion.is_empty() and not _automatico:
		punteria_aliento.siguiente()
		return
	var crisol := arca_del_aliento()
	if crisol == null:
		return
	var arm := ArmamentoNave.de(crisol.nave)
	if arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		arm.cancelar_aliento()
		return
	var obj := _objetivo_de(arm)
	if arm.estado_aliento == ArmamentoNave.EstadoAliento.LISTO and obj and not arm.sin_energia():
		_apuntar(crisol)
		arm.cargar_aliento(ArmamentoNave.de(obj).centro_global() if ArmamentoNave.de(obj) else obj.global_position)


## El Arca `m` se para, gira y carga su superarma hacia `punto`; con `enemigo`, lo
## sigue con la proa aunque se mueva. false si no puede disparar todavía.
func disparar_aliento(m: MotorNave, punto: Vector3, enemigo: Node3D = null) -> bool:
	var arm := ArmamentoNave.de(m.nave)
	if not arm.aliento_listo():
		return false
	# Sigue disparando sus torretas, pero ya no se acerca a su objetivo.
	_sueltas.erase(m)
	GrupoFlota.sacar([m], grupos)
	m.parar()
	if enemigo:
		arm.objetivo = enemigo
		if _atacantes.has(m):
			_atacantes[m] = enemigo
		arm.orientar = true
	return arm.cargar_aliento(punto, enemigo == null)


func arca_dispara(activo: bool) -> void:
	if arca.esta_hundida:
		return
	arca.objetivo = _mas_cercana_a_tiro()
	arca.fuego_libre = activo and arca.objetivo != null


## La nave propia más cercana al Arca con línea libre de roca; si no hay
## ninguna, la más cercana a secas. Mirar la roca es lo caro y esto corre en
## cada fotograma: se prueban de cerca a lejos y se para en la primera libre.
func _mas_cercana_a_tiro() -> Node3D:
	var lista: Array = []
	for m in motores:
		lista.append([m.nave.global_position.distance_squared_to(arca.nave.global_position), m.nave])
	lista.sort_custom(func(a, b): return a[0] < b[0])
	for par in lista:
		if arca.linea_libre_a(par[1]):
			return par[1]
	return null if lista.is_empty() else lista[0][1]


# --- Ping (sonar activo) -------------------------------------------------------------

## Una de las elegidas hace ping: solo una, para no delatarlas a todas.
func ping() -> void:
	var m := _nave_para_ping()
	if m:
		PingSonar.lanzar(m.nave)


## De las elegidas que pueden hacer ping, la de más alcance (null si ninguna).
func _nave_para_ping() -> MotorNave:
	var mejor: MotorNave = null
	for m in _elegidas():
		if PingSonar.puede(m.nave) and (mejor == null or PingSonar.alcance_de(m.nave) > PingSonar.alcance_de(mejor.nave)):
			mejor = m
	return mejor


## Segundos hasta que alguna de las elegidas pueda hacer ping (0 = ya; INF si
## ninguna puede y no es por la espera: apagón, o no hay naves).
func espera_ping() -> float:
	if _nave_para_ping():
		return 0.0
	var menos := INF
	for m in _elegidas():
		var espera := PingSonar.espera_de(m.nave)
		if espera > 0.0:
			menos = minf(menos, espera)
	return menos


func _avisar(texto: String, segundos: float) -> void:
	_aviso = texto
	_aviso_t = segundos


# --- Bengalas ------------------------------------------------------------------------

## Una bengala desde la nave más cercana al punto, sin mirar su recarga (para
## la demostración y las capturas).
func lanzar_bengala(p: Vector3) -> Bengala:
	var con_energia := motores.filter(func(m): return not ArmamentoNave.de(m.nave).sin_energia())
	return null if con_energia.is_empty() else _lanzar_bengala_de(_mas_cercana(con_energia, p), p)


## Una bengala a cada zona, cada una desde la nave elegida más cercana que la
## tenga cargada. Devuelve cuántas salieron.
func lanzar_bengalas(zonas: Array[Vector3]) -> int:
	var listas := naves_con_bengala()
	var salieron := 0
	for p in zonas:
		if listas.is_empty():
			break
		var m := _mas_cercana(listas, p)
		listas.erase(m)
		_lanzar_bengala_de(m, p)
		salieron += 1
	return salieron


func _lanzar_bengala_de(m: MotorNave, p: Vector3) -> Bengala:
	ArmamentoNave.de(m.nave).espera_bengala = BENGALA.recarga_bengala
	return Bengala.lanzar(self, m.nave.global_position, Vector3(p.x, maxf(p.y, 0.0) + 60.0, p.z), BENGALA)


## Las elegidas (todas, si no hay ninguna) con su bengala cargada.
func naves_con_bengala() -> Array[MotorNave]:
	return _elegidas().filter(func(m): return _espera_bengala_de(m) <= 0.0)


func _espera_bengala_de(m: MotorNave) -> float:
	var arm := ArmamentoNave.de(m.nave)
	return maxf(arm.espera_bengala, arm.segundos_sin_energia())


## Segundos hasta que la primera de las elegidas tenga su bengala.
func espera_bengalas() -> float:
	var s := INF
	for m in _elegidas():
		s = minf(s, _espera_bengala_de(m))
	return s if s < INF else 0.0


func avisar_bengalas() -> void:
	if not motores.is_empty():
		_avisar("Bengalas recargando: %.0f s" % ceilf(espera_bengalas()), 2.0)


## Radio que abre en la niebla una bengala en el nivel actual.
func alcance_bengala() -> float:
	return BENGALA.radio_luz_impacto * vision.perfil.revelado_por_luz


static func _mas_cercana(lista: Array[MotorNave], p: Vector3) -> MotorNave:
	var mejor := lista[0]
	for m in lista:
		if m.nave.global_position.distance_to(p) < mejor.nave.global_position.distance_to(p):
			mejor = m
	return mejor


# --- Cada fotograma -----------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	_revisar_ataques(delta)
	_dibujar_objetivos()
	# El Arca dispara siempre a la nave más cercana.
	if arca.fuego_libre:
		arca_dispara(true)


func _dibujar() -> void:
	punteria_aliento.dibujar(_lineas)
	super()


func _actualizar_texto() -> void:
	super()
	var p := vision.perfil
	var lineas: Array[String] = []
	lineas.append("")
	lineas.append("Niebla: %s (%s)   Arca enemiga: %s   daño recibido %.0f   dispara: %s" % [
		p.nombre, "sí" if vision.activa else "no",
		"a la vista" if vision.visibilidad_de(arca.nave) > 0.5 else "oculta",
		arca.dano_recibido, "sí" if arca.fuego_libre else "no"])
	var fuego := _elegidas().filter(func(m): return ArmamentoNave.de(m.nave).fuego_libre).size()
	var tubos := 0
	var listos := 0
	var estado_aliento := ""
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		tubos += arm.tubos.size()
		listos += arm.torpedos_listos()
		if arm.estado_aliento != ArmamentoNave.EstadoAliento.SIN_ALIENTO:
			estado_aliento = ["", "listo", "CARGANDO", "APAGÓN", "espera"][arm.estado_aliento]
			if arm.estado_aliento > ArmamentoNave.EstadoAliento.LISTO:
				estado_aliento += " %.0f s" % arm.segundos_aliento()
	lineas.append("Fuego libre: %d de %d elegidas   Torpedos listos: %d/%d   Aliento: %s   Derribados por el Arca: %d" % [
		fuego, _elegidas().size(), listos, tubos, estado_aliento, arca.torpedos_derribados])
	var marcados := _elegidas().filter(func(m): return _atacantes.has(m)).size()
	lineas.append("Clic der. sobre un enemigo: atacarlo (doble clic, a toda máquina) · atacando: %d de %d elegidas · sin orden disparan solas al más cercano a la vista" % [marcados, _elegidas().size()])
	lineas.append("Espacio fuego · Q torpedos · E Aliento · P purga · X el Arca dispara · V niebla · N sin niebla · O sin círculos de luz (%s) · B bengalas · C recuadros · K ping · Z ver el Arca · R reiniciar · J enemigos en sigilo (%s)" % [
		("sí" if vision.sin_circulos else ("no" if _nivel == 2 else "solo en Línea")),
		"sí" if enemigos_en_sigilo() else "no"])
	lineas.append_array(_registro)
	_texto.text += "\n".join(lineas)


## Pone las naves enemigas en sigilo (o a toda máquina): en sigilo el sonar
## pasivo no las oye moverse; si disparan, sí.
func poner_enemigos_en_sigilo(si: bool) -> void:
	for u in vision._enemigos:
		if not is_instance_valid(u):  # retirada en este mismo fotograma
			continue
		var m := MotorNave.de(u)
		if m:
			m.marcha = GrupoFlota.SIGILO if si else GrupoFlota.TODA


func enemigos_en_sigilo() -> bool:
	for u in vision._enemigos:
		if not is_instance_valid(u):  # retirada en este mismo fotograma
			continue
		var m := MotorNave.de(u)
		if m and m.marcha > GrupoFlota.SIGILO:
			return false
	return not vision._enemigos.is_empty()


# --- Entrada ------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not _automatico and (bengalas.entrada(e) or punteria_aliento.entrada(e)):
		get_viewport().set_input_as_handled()
		return
	if not _automatico and e is InputEventKey and e.pressed and not e.echo:
		var hecho := true
		match e.keycode:
			KEY_SPACE:
				alternar_fuego()
			KEY_Q:
				torpedos()
			KEY_E:
				aliento()
			KEY_P:
				for m in _elegidas():
					ArmamentoNave.de(m.nave).purgar()
			KEY_X:
				arca_dispara(not arca.fuego_libre)
			KEY_V:
				poner_nivel((_nivel + 1) % PERFILES.size())
			KEY_N:
				vision.activa = not vision.activa
			KEY_O:
				_solo_luz_natural = not _solo_luz_natural
				_aplicar_luz_natural()
			KEY_C:
				marcas.visible = not marcas.visible
			KEY_B:
				bengalas.alternar()
			KEY_K:
				ping()
			KEY_J:
				poner_enemigos_en_sigilo(not enemigos_en_sigilo())
			KEY_Z:
				MandoCamara.ir_a(_camara, arca.nave.global_position)
			KEY_R:
				_reponer_arca()
				if motores.size() < _cuantas(_tamano):
					crear_flota(_tamano)
				arca.dano_recibido = 0.0
				arca.reiniciar_esperas()
				for m in motores:
					var arm := ArmamentoNave.de(m.nave)
					arm.reiniciar_esperas()
					arm.dano_recibido = 0.0
				_registro.clear()
			_:
				hecho = false
		if hecho:
			get_viewport().set_input_as_handled()
			return
	super(e)


## Naves que tiene una flota completa de ese tamaño.
func _cuantas(tamano: int) -> int:
	return _disenos_flota(tamano).size()


# --- Capturas: los ataques en distintos momentos -------------------------------------

## Centro de la flota por las posiciones de las naves (los grupos se deshacen
## cuando las naves salen de la formación para lanzar torpedos o el Aliento).
func _centro_flota() -> Vector3:
	return MotorNave.centro_de(motores)


## Espera a que haya disparos de al menos `n` naves distintas en el agua.
func _hasta_varios_disparando(n: int, tope: float) -> void:
	var varias := func() -> bool:
		var tiradores := {}
		for d in get_children():
			if d is DisparoArma and is_instance_valid(d.tirador) and d.tirador != arca.nave:
				tiradores[d.tirador] = true
		return tiradores.size() >= n
	await _hasta(varias, tope)


func _hasta_ver_arca(tope: float) -> void:
	await _hasta(func(): return vision.visibilidad_de(arca.nave) >= 0.8, tope)


func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	_texto.visible = false
	# Todas las capturas del mismo tamaño.
	get_window().size = Vector2i(1920, 1080)
	print("Arca en agua libre: ", (_mapa.get_node("Relieve") as MapaAbismo).es_navegable(POS_ARCA))
	if "--solo-aliento" in OS.get_cmdline_user_args():
		await _capturar_aliento(carpeta)
		get_tree().quit()
		return
	if "--solo-apagavelas" in OS.get_cmdline_user_args():
		await _capturar_apagavelas(carpeta)
		get_tree().quit()
		return
	if "--solo-hundimiento" in OS.get_cmdline_user_args():
		await _capturar_hundimiento(carpeta)
		get_tree().quit()
		return
	# El resto de la secuencia necesita al Arca entera hasta el final.
	ArmamentoNave.naves_hundibles = false
	if "--solo-angulo" in OS.get_cmdline_user_args():
		await _capturar_angulo(carpeta)
		get_tree().quit()
		return
	if "--solo-bengala" in OS.get_cmdline_user_args():
		await _capturar_bengala(carpeta)
		get_tree().quit()
		return
	var g := grupos[0]
	var medio := _centro_flota().lerp(POS_ARCA, 0.5)
	await _esperar(1.5)
	# 1. Antes de disparar: en Línea el Arca no se ve; sin niebla, sí.
	_vista(medio, 1300.0, -60.0)
	vision.activa = false
	await _esperar(0.6)
	await _foto(carpeta, "01_sin_niebla")
	vision.activa = true
	await _esperar(1.5)
	await _foto(carpeta, "02_abisal_antes_de_disparar")
	# 2. Fuego libre de toda la flota: los fogonazos y los impactos abren la niebla.
	fuego_libre(true)
	await _esperar(2.5)
	await _foto(carpeta, "03_abisal_primeras_rafagas")
	_vista(POS_ARCA, 520.0, -40.0)
	await _esperar(1.0)
	# Cada foto, justo cuando un impacto deja ver el Arca.
	await _hasta_ver_arca(6.0)
	await _foto(carpeta, "04_abisal_impactos_en_el_arca")
	await _esperar(1.0)
	await _hasta_ver_arca(6.0)
	await _foto(carpeta, "05_abisal_impactos_b")
	# 3. La flota avanza disparando (formación en marcha).
	ordenar(_centro_flota() + Vector3(250, 0, -350))
	await _esperar(7.0)
	_vista(_centro_flota().lerp(POS_ARCA, 0.4), 1000.0, -55.0)
	await _esperar(0.2)
	await _foto(carpeta, "06_abisal_disparando_en_marcha")
	await _hasta_llegar(g, 90.0, false)
	# 4. Alto el fuego: la niebla vuelve a cerrarse.
	fuego_libre(false)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 1100.0, -60.0)
	await _esperar(3.0)
	await _foto(carpeta, "07_abisal_alto_el_fuego")
	# 5. Torpedos: no llevan luz; se ven donde estallan.
	for m in motores:
		ArmamentoNave.de(m.nave).reiniciar_esperas()
	torpedos()
	await _esperar(5.0)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 800.0, -50.0)
	await _esperar(0.1)
	await _foto(carpeta, "08_abisal_torpedos_en_camino")
	var sin_torpedos := func(): return get_tree().get_nodes_in_group(Torpedo.GRUPO).is_empty()
	var t := await _hasta(func(): return sin_torpedos.call() or arca.torpedos_derribados > 0, 25.0)
	_vista(POS_ARCA, 450.0, -40.0)
	await _esperar(0.25)
	await _foto(carpeta, "09_abisal_antiproximidad_del_arca")
	await _hasta(sin_torpedos, 25.0 - t)
	await _esperar(0.2)
	await _foto(carpeta, "10_abisal_torpedos_estallan")
	# 6. El Arca responde: sus fogonazos la delatan desde la oscuridad.
	arca_dispara(true)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 1000.0, -55.0)
	await _hasta_ver_arca(10.0)
	await _foto(carpeta, "11_abisal_el_arca_responde")
	await _esperar(2.5)
	await _foto(carpeta, "11b_abisal_estela_enemiga")
	arca_dispara(false)
	await _esperar(3.0)
	# 7. Aliento de Batis: la carga se ve venir, el rayo y la explosión alumbran todo.
	aliento()
	var crisol := _con_aliento(motores).nave
	_vista(crisol.global_position.lerp(POS_ARCA, 0.3), 700.0, -35.0)
	await _esperar(9.0)
	await _foto(carpeta, "12_abisal_aliento_carga")
	var arm_crisol := ArmamentoNave.de(crisol)
	await _hasta(func(): return arm_crisol.estado_aliento != ArmamentoNave.EstadoAliento.CARGANDO)
	_vista(crisol.global_position.lerp(POS_ARCA, 0.5), 900.0, -40.0)
	await _esperar(0.4)
	await _foto(carpeta, "13_abisal_aliento_rayo")
	await _esperar(1.2)
	await _foto(carpeta, "14_abisal_aliento_explosion")
	await _esperar(2.0)
	await _foto(carpeta, "15_abisal_aliento_ilumina")
	# 8. Staff y Armchair: el mismo fuego libre en las otras nieblas.
	# Antes, la flota se acerca a unos 450 m para que todas las torretas lleguen
	# (la mediana del Ascua alcanza 750 m y las del flanco lejano quedaban fuera).
	var hacia := _centro_flota() - POS_ARCA
	hacia.y = 0.0
	ordenar(POS_ARCA + hacia.normalized() * 450.0, MotorNave.rumbo_de(-hacia))
	await _hasta_llegar(grupos.back(), 90.0, false)
	_impactos.clear()
	fuego_libre(true)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 850.0, -55.0)
	poner_nivel(1)
	await _esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await _foto(carpeta, "16_comandante_fuego_libre")
	poner_nivel(0)
	await _esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await _foto(carpeta, "17_couch_fuego_libre")
	print("Impactos por nave en las capturas 16 y 17: ", _impactos)
	# 9. Línea, bengala sobre el Arca.
	fuego_libre(false)
	poner_nivel(2)
	await _esperar(4.0)
	lanzar_bengala(POS_ARCA)
	await _hasta(func(): return get_tree().get_nodes_in_group(SistemaVision.GRUPO_LUZ).any(
			func(l): return l.get_parent() is Bengala and l.light_energy > 1.0), 30.0)
	await _esperar(1.0)
	_vista(POS_ARCA, 700.0, -50.0)
	await _esperar(0.2)
	await _foto(carpeta, "18_abisal_bengala")
	print("Daño al Arca: %.0f   torpedos derribados por el Arca: %d" % [arca.dano_recibido, arca.torpedos_derribados])
	print("Impactos por nave: ", _impactos)
	for l in _registro:
		print("  ", l)
	get_tree().quit()


## El disparo del Aliento en varios momentos (segundos desde que sale el rayo).
## En cada uno se para el juego y se hacen dos fotos: la boca de cerca y el rayo
## entero.
func _capturar_aliento(carpeta: String) -> void:
	await _esperar(1.5)
	aliento()
	var crisol := ArmamentoNave.de(_con_aliento(motores).nave)
	while crisol.segundos_aliento() > 0.05:
		await get_tree().process_frame
	await _fotos_aliento(carpeta, crisol, "0_carga_final")
	while crisol.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		await get_tree().process_frame
	var t := 0.0
	for paso in [[0.08, "1_avanza"], [0.35, "2_estalla"], [0.8, "3_sostiene"], [1.2, "4_se_va"], [2.2, "5_burbujas"]]:
		while t < paso[0] - 0.001:
			await get_tree().process_frame
			t += get_process_delta_time()
		await _fotos_aliento(carpeta, crisol, paso[1])
	await _capturar_aliento_perdido(carpeta, crisol)


## La Apagavelas de un Tenebrario contra el Arca enemiga: los faroles que se
## apagan, el pulso que avanza, el Arca a oscuras y la vuelta de la luz.
func _capturar_apagavelas(carpeta: String) -> void:
	var nave := motores[0].nave
	var arm := ArmamentoNave.de(nave)
	_lineas.visible = false
	arcos_visibles = false
	vision.activa = false
	await _esperar(1.5)
	aliento()
	seleccion.clear()
	var def: ApagavelasDef = arm._aliento.arma
	for s in [1.0, 8.0, 14.5]:
		await _hasta(func(): return def.segundos_carga - arm.segundos_aliento() >= s)
		await _foto_parada(carpeta, "carga_%04.1fs" % s, nave.global_position, 330.0, -30.0)
	await _hasta(func(): return arm.estado_aliento != ArmamentoNave.EstadoAliento.CARGANDO)
	var pulso: PulsoApagavelas = null
	for h in get_children():
		if h is PulsoApagavelas:
			pulso = h
	for d in [60.0, 250.0, 500.0]:
		await _hasta(func(): return pulso.frente >= d)
		var donde := pulso.desde + pulso.direccion * pulso.frente
		await _foto_parada(carpeta, "pulso_%03.0fm_cerca" % d, donde, 380.0, -25.0)
		await _foto_parada(carpeta, "pulso_%03.0fm_estrategica" % d, nave.global_position.lerp(POS_ARCA, 0.5), 1100.0, -60.0)
	await _foto_parada(carpeta, "arca_1_antes", POS_ARCA, 330.0, -30.0)
	await _hasta(func(): return arca.sin_energia(), 5.0)
	print("Apagavelas: el Arca queda %.1f s sin energía" % arca.segundos_sin_energia())
	await _esperar(0.3)
	await _foto_parada(carpeta, "arca_2_alcanzada", POS_ARCA, 330.0, -30.0)
	await _esperar(1.5)
	await _foto_parada(carpeta, "arca_3_a_oscuras", POS_ARCA, 330.0, -30.0)
	await _hasta(func(): return not arca.sin_energia())
	await _esperar(0.3)
	await _foto_parada(carpeta, "arca_4_vuelve", POS_ARCA, 330.0, -30.0)


## Una foto con el juego parado.
func _foto_parada(carpeta: String, nombre: String, punto: Vector3, distancia: float, grados: float) -> void:
	get_tree().paused = true
	_vista(punto, distancia, grados)
	# La niebla volumétrica tarda unos fotogramas en asentarse.
	for k in 20:
		await get_tree().process_frame
	await _foto(carpeta, nombre)
	get_tree().paused = false


## El mismo disparo hacia donde hay más agua libre: no topa con nada y se deshace.
func _capturar_aliento_perdido(carpeta: String, crisol: ArmamentoNave) -> void:
	await _esperar(6.0)
	var def: AlientoDef = crisol._aliento.arma
	var mejor := -1.0
	var rumbo := 0.0
	for i in 72:
		crisol.nave.rotation.y = TAU * i / 72.0
		var a: Vector3 = crisol._aliento.anc.global_position
		var b := a - crisol.nave.global_basis.z.normalized() * def.alcance_max
		var corte = RocaBatalla.corte(a, b, RocaBatalla.SALIDA_BOCA)
		var fin: Vector3 = corte if corte != null else b
		if ArmamentoNave.choque_segmento(get_tree(), a, fin, crisol.nave, crisol.bando, def.ancho_haz).is_empty() and a.distance_to(fin) > mejor:
			mejor = a.distance_to(fin)
			rumbo = crisol.nave.rotation.y
	crisol.nave.rotation.y = rumbo
	print("Aliento sin blanco: %.0f m de agua libre de %.0f" % [mejor, def.alcance_max])
	# Si ni así cabe entero, se acorta para que acabe en el agua y no en la roca.
	def = def.duplicate()
	def.alcance_max = minf(def.alcance_max, mejor - 60.0)
	var boca: Vector3 = crisol._aliento.anc.global_position
	var proa := -crisol.nave.global_basis.z.normalized()
	crisol._disparar_aliento(def)
	var t := 0.0
	for paso in [[0.75, "1_lejos"], [1.5, "2_se_estrecha"], [2.6, "3_burbujas"]]:
		while t < paso[0]:
			await get_tree().process_frame
			t += get_process_delta_time()
		get_tree().paused = true
		for v in [["entero", 0.5, 1900.0], ["punta", 0.8, 500.0]]:
			_vista(boca + proa * def.alcance_max * v[1], v[2], -45.0)
			for k in 20:
				await get_tree().process_frame
			await _foto(carpeta, "perdido_%s_%s" % [v[0], paso[1]])
		get_tree().paused = false


## La flota de 20 dispara 30 s de proa y otros 30 s en ángulo: cuenta los
## disparos de las naves con torretas a proa y a popa y las enseña de cerca.
func _capturar_angulo(carpeta: String) -> void:
	vision.activa = false
	_luz.visible = true
	_lineas.visible = false
	arcos_visibles = false
	for en_angulo in [false, true]:
		crear_flota(20)
		var dobles: Array[MotorNave] = []
		dobles.assign(motores.filter(func(m): return ArmamentoNave.de(m.nave).se_angula))
		# Todas a tiro y mirando al Arca.
		var hacia := _centro_flota() - POS_ARCA
		hacia.y = 0.0
		ordenar(POS_ARCA + hacia.normalized() * 500.0, MotorNave.rumbo_de(-hacia))
		await _hasta_llegar(grupos.back(), 90.0, false)
		for m in dobles:
			ArmamentoNave.de(m.nave).se_angula = en_angulo
		fuego_libre(true)
		await _esperar(8.0)
		for m in dobles:
			ArmamentoNave.de(m.nave).disparos_hechos = 0
		await _esperar(30.0)
		var caso := "en_angulo" if en_angulo else "de_proa"
		var total := 0
		for m in dobles:
			var arm := ArmamentoNave.de(m.nave)
			total += arm.disparos_hechos
			print("  %s %s: blanco a %.0f° de la proa y %.0f m, a %.0f m de su puesto, %d disparos" % [caso, m.nave.name, absf(arm.angulo_a_objetivo()), MotorNave.distancia_plana(m.nave.global_position, POS_ARCA), m.falta(), arm.disparos_hechos])
		print("Ángulo de tiro, %s: %d disparos en 30 s de %d naves" % [caso, total, dobles.size()])
		_vista(MotorNave.centro_de(dobles), 420.0, -65.0)
		await _esperar(0.5)
		await _foto(carpeta, "angulo_" + caso)
		fuego_libre(false)


## La bengala sobre el Arca y su brasa cayendo, de cerca, en varios momentos
## (segundos desde que se enciende).
func _capturar_bengala(carpeta: String) -> void:
	await _esperar(1.5)
	poner_nivel(2)
	_vista(POS_ARCA, 420.0, -30.0)
	var bengala := lanzar_bengala(POS_ARCA + Vector3(0, 0, 60))
	while not bengala.encendida():
		await get_tree().process_frame
	var t := 0.0
	for s in [1.0, 4.0, 4.3, 7.0, 10.0, 13.0, 15.5]:
		while t < s:
			await get_tree().process_frame
			t += get_process_delta_time()
		await _foto(carpeta, "bengala_%04.1fs" % s)


func _fotos_aliento(carpeta: String, crisol: ArmamentoNave, nombre: String) -> void:
	var boca: Vector3 = crisol._aliento.anc.global_position
	for v in [["boca", boca, 260.0, -35.0], ["rayo", boca.lerp(crisol.punto_objetivo_aliento(), 0.5), 800.0, -45.0]]:
		await _foto_parada(carpeta, "%s_%s" % [v[0], nombre], v[1], v[2], v[3])


## Un Ascua, un Martillo y el Crisol se hunden uno tras otro: de cerca, paso a
## paso, y al final los tres pecios desde la cámara estratégica.
func _capturar_hundimiento(carpeta: String) -> void:
	_lineas.visible = false
	arcos_visibles = false
	seleccion.clear()
	var elegidas: Array[MotorNave] = []
	for d in [ASCUA, MARTILLO, CRISOL]:
		for m in motores:
			if ArmamentoNave.de(m.nave).diseno == d:
				elegidas.append(m)
				break
	for m in elegidas:
		var n := m.nave
		var arm := ArmamentoNave.de(n)
		var nombre := arm.diseno.casco.nombre.to_lower()
		_vista(n.global_position, maxf(m.largo * 2.2, 70.0), -28.0)
		# A media altura de la caída, para que quepan la nave a flote y el pecio.
		_pivote.position.y = n.global_position.y * 0.5
		await _esperar(1.0)
		await _foto(carpeta, "%s_0_antes" % nombre)
		var y := n.global_position.y
		arm.recibir_dano(arm.casco_max())
		var h: Hundimiento = n.get_node("Hundimiento")
		for paso in [[0.3, "1_revienta"], [1.5, "2_agonia"], [3.0, "3_cae"]]:
			await _esperar(paso[0])
			await _foto(carpeta, "%s_%s" % [nombre, paso[1]])
		while not h.posada_en_el_fondo():
			await get_tree().process_frame
		await _esperar(1.0)
		await _foto(carpeta, "%s_4_toca_fondo" % nombre)
		await _esperar(Hundimiento.RESCOLDO + 1.0)
		await _foto(carpeta, "%s_5_pecio" % nombre)
		print("%s: cayó %.1f m, suelo a %.1f, pecio a %.1f, alto del casco %.1f" % [nombre, y - n.global_position.y, RocaBatalla.altura_suelo(n.global_position), n.global_position.y, arm.caja.size.y])
	_vista(_centro_pecios(), 700.0, -55.0)
	await _esperar(0.5)
	await _foto(carpeta, "9_pecios_estrategica")
	_luz.visible = true
	await _esperar(0.3)
	await _foto(carpeta, "9_pecios_con_luz_de_trabajo")


## Centro de los pecios que hay en la escena.
func _centro_pecios() -> Vector3:
	var c := Vector3.ZERO
	var lista := get_tree().get_nodes_in_group(Hundimiento.GRUPO)
	for n in lista:
		c += n.global_position
	return c / maxf(lista.size(), 1)
