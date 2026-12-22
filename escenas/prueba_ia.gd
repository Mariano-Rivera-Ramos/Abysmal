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

var _texto_ia: Label
var _disparos_ia := 0


func _ready() -> void:
	tamano_inicial = 10
	_texto_ia = Label.new()
	_texto_ia.position = Vector2(20, 230)
	_texto_ia.add_theme_font_size_override("font_size", 15)
	$Interfaz.add_child(_texto_ia)
	super()


func pos_arca() -> Vector3:
	return POS_ARCA


func _objetivo_cumplido() -> bool:
	return enemigos().is_empty()


func _texto_victoria() -> String:
	return "Flota enemiga destruida"


## Aquí los grupos pelean desde el principio.
func _crear_enemigas() -> void:
	_crear_oidos()
	_crear_ia("Flota", [MARTILLO, ASCUA, ASCUA, ASCUA], RONDA)
	var guarnicion := _crear_ia("Guarnición", [MARTILLO, MARTILLO], [POS_GUARNICION] as Array[Vector3])
	guarnicion.radio_defensa = RADIO_DEFENSA
	guarnicion.armas_fijas = [arca]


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
		for n in enemigos():
			if n != arca.nave:
				_disparos_ia += ArmamentoNave.de(n).disparos_hechos
		var dano := 0.0
		for m in motores:
			dano += ArmamentoNave.de(m.nave).dano_recibido
		print("Disparos enemigos: %d · daño a tu flota: %.0f · FPS: %d" % [_disparos_ia, dano, Engine.get_frames_per_second()])
		# 3. Sigue la batalla: se hunden naves de los dos bandos.
		await _esperar(60.0)
		_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1300.0, -55.0)
		await _esperar(0.5)
		await _foto(carpeta, "%d_3_un_minuto_despues" % i)
		print("Un minuto después: %d naves tuyas y %d enemigas a flote, %d pecios" % [motores.size(), enemigos().size(), get_tree().get_nodes_in_group(Hundimiento.GRUPO).size()])
	get_tree().quit()
