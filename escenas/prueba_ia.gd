## Prueba de la IA estándar (nucleo/ia/): la que llevan las guarniciones y las
## flotas sin almirante. La misma interfaz que prueba_ui_batalla.gd, pero con
## otro despliegue, y el enemigo pelea:
##   - una flota (1 Martillo y 3 Ascuas) patrulla y te persigue
##   - una guarnición (2 Martillos) defiende el Arca, que dispara con ella
## Se gana al hundir toda la flota enemiga.
##
## El enemigo solo sabe lo que oye y ve, con tus mismas reglas: en sigilo no te
## oye moverte, a toda máquina sí, y disparar te delata.
##
## Teclas (además de las de siempre):
##   X   IA enemiga sí / no
##   I   ver qué está haciendo cada grupo enemigo sí / no
##
## Las naves sin escudo ni casco se hunden, las tuyas y las suyas; cualquier
## botón de dificultad repone la batalla entera.
##
## Prueba automática (imprime los cambios de estado y hace fotos):
## godot --path . res://escenas/prueba_ia.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_ui_batalla.gd"

const RONDA: Array[Vector3] = [Vector3(-400, 0, -650), Vector3(-700, 0, -300), Vector3(-1000, 0, -500)]
const POS_GUARNICION := POS_ARCA + Vector3(120, 0, -230)
const RADIO_DEFENSA := 800.0

var oidos: OidosBando
var ias: Array[IaFlota] = []
var _enemigas: Array[MotorNave] = []
var _nodos_ia: Array[Node] = []
var _texto_ia: Label
var _disparos_ia := 0


func pos_arca() -> Vector3:
	return POS_ARCA


func _objetivo_cumplido() -> bool:
	return enemigos().is_empty()


func _texto_victoria() -> String:
	return "Flota enemiga destruida"


func _crear_enemigas() -> void:
	_texto_ia = Label.new()
	_texto_ia.position = Vector2(20, 230)
	_texto_ia.add_theme_font_size_override("font_size", 15)
	$Interfaz.add_child(_texto_ia)
	_colocar_flotas()


## Al empezar y con cada reinicio: las flotas enemigas, nuevas y en su sitio.
func _colocar_flotas() -> void:
	# Otro nombre ya, para que las nuevas puedan usar el suyo.
	for n in _nodos_ia:
		n.name = "%s_borrada" % n.name
		n.queue_free()
	for m in _enemigas:
		if not is_instance_valid(m):
			continue
		m.nave.name = "%s_borrada" % m.nave.name
		m.nave.queue_free()
	_nodos_ia.clear()
	_enemigas.clear()
	ias.clear()
	oidos = OidosBando.new()
	oidos.bando = 1
	oidos.perfil = vision.perfil
	add_child(oidos)
	_nodos_ia.append(oidos)
	_crear_ia("Flota", [MARTILLO, ASCUA, ASCUA, ASCUA], RONDA)
	var guarnicion := _crear_ia("Guarnición", [MARTILLO, MARTILLO], [POS_GUARNICION] as Array[Vector3])
	guarnicion.radio_defensa = RADIO_DEFENSA
	guarnicion.armas_fijas = [arca]


func _crear_ia(nombre: String, disenos: Array, puntos: Array[Vector3]) -> IaFlota:
	var lista: Array[MotorNave] = []
	for i in disenos.size():
		var d: DisenoNave = disenos[i]
		var n: Node3D = d.casco.modelo.instantiate()
		n.name = "%s enemiga %s %d" % [nombre, d.casco.nombre, i + 1]
		add_child(n)
		n.global_position = Vector3(puntos[0].x + i * 60.0, PLANO, puntos[0].z)
		n.rotation.y = PI * 0.5
		var arm := ArmamentoNave.montar(n, d, 1, ZAFIRO)
		arm.impacto.connect(_al_impacto.bind(n.name))
		var m := MotorNave.montar(n, d.casco)
		m.mapa = _mapa.get_node("Relieve")
		arm.giro_grados_s = m.giro_grados_s
		arm.hundida.connect(_al_hundirse_enemiga)
		arm.hundida.connect(func(_n): _enemigas.erase(m))
		lista.append(m)
	_enemigas.append_array(lista)
	var g := GrupoFlota.new()
	add_child(g)
	g.formar(lista, FormacionFlota.Tipo.CUNA, 120.0)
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


## R: si falta alguna enemiga, vuelven todas.
func _reponer_arca() -> void:
	if arca.esta_hundida or _enemigas.size() < 6:
		Hundimiento.limpiar(self, 1)
		if arca.esta_hundida:
			_crear_arca()
		_colocar_flotas()


## Las flotas enemigas se rehacen enteras.
func _reponer_enemigas() -> void:
	_colocar_flotas()


## Aquí el Arca la lleva la guarnición: solo dispara a lo que su bando detecta.
func arca_dispara(_activo: bool) -> void:
	pass


func poner_nivel(i: int) -> void:
	super(i)
	if is_instance_valid(oidos):
		oidos.perfil = vision.perfil


func _process(delta: float) -> void:
	super(delta)
	var lineas: Array[String] = ["IA enemiga (I la oculta, X la apaga)"]
	for ia in ias:
		lineas.append("  %s: %s" % [ia.name, IaFlota.NOMBRES[ia.estado] if ia.activa else "apagada"])
	lineas.append("  Naves tuyas que tiene localizadas: %d de %d" % [oidos.rastros().size(), motores.size()])
	_texto_ia.text = "\n".join(lineas)


func _unhandled_input(e: InputEvent) -> void:
	if not _automatico and e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_X:
			for ia in ias:
				ia.activa = not ia.activa
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_I:
			_texto_ia.visible = not _texto_ia.visible
			get_viewport().set_input_as_handled()
			return
	super(e)


# --- Prueba automática ------------------------------------------------------------

func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(0.5)
	crear_flota(10)
	for i in [2, 0]:
		reiniciar_con_dificultad(i)
		print("--- ", PERFILES[i].nombre)
		# 1. Tu flota quieta y callada: en Abisal no deben saber nada de ti.
		await _esperar(8.0)
		print("Localizadas con tu flota quieta: ", oidos.rastros().size())
		_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1800.0, -60.0)
		await _esperar(0.5)
		await _foto(carpeta, "%d_1_en_su_puesto" % i)
		# 2. Avanzas a toda máquina: te oyen, vienen y disparan.
		ordenar(_centro_flota().lerp(ias[0].centro(), 0.5), NAN, false, GrupoFlota.TODA)
		var t := 0.0
		while t < 60.0 and ias[0].estado != IaFlota.Estado.ATACA:
			await _esperar(0.5)
			t += 0.5
		print("Empieza a atacar a los %.1f s" % t)
		await _esperar(12.0)
		_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1300.0, -55.0)
		await _esperar(0.5)
		await _foto(carpeta, "%d_2_atacan" % i)
		_disparos_ia = 0
		for m in _enemigas:
			_disparos_ia += ArmamentoNave.de(m.nave).disparos_hechos
		var dano := 0.0
		for m in motores:
			dano += ArmamentoNave.de(m.nave).dano_recibido
		print("Disparos enemigos: %d · daño a tu flota: %.0f · FPS: %d" % [_disparos_ia, dano, Engine.get_frames_per_second()])
		# 3. Sigue la batalla: se hunden naves de los dos bandos.
		await _esperar(60.0)
		_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1300.0, -55.0)
		await _esperar(0.5)
		await _foto(carpeta, "%d_3_un_minuto_despues" % i)
		print("Un minuto después: %d naves tuyas y %d enemigas a flote, %d pecios" % [motores.size(), _enemigas.size(), get_tree().get_nodes_in_group(Hundimiento.GRUPO).size()])
	get_tree().quit()
