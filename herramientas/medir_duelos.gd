## Cuánto tarda en hundirse una nave en un duelo solo de torretas, con las armas y
## el movimiento de verdad. Solo usa funciones que no cambian de una versión a
## otra, así que sirve para comparar una rama con main (con la ruta completa de
## este archivo, desde la copia de cada una; lo hace herramientas/probador/duelos.ps1):
##   godot --headless --fixed-fps 60 --path . -s res://herramientas/medir_duelos.gd
##   ... -- --casos=vigilia:ascua:600,ascua:vigilia:600 --blindaje=si
## Una línea DUELO;tirador;blanco;distancia;blindaje;media;min;max;sin hundir por caso.
extends SceneTree

## Duelos a la vez de cada caso, lejos unos de otros.
const DUELOS := 8
const SEPARACION := 6000.0
const TOPE := 600.0
const CASCOS := "res://datos/cascos"
## Los de ida y vuelta (A contra B y B contra A) dicen cuál de las dos naves es más fuerte.
const CASOS := [
	["martillo", "martillo", 400.0], ["martillo", "martillo", 600.0], ["martillo", "martillo", 780.0],
	["ascua", "ascua", 600.0], ["martillo", "ascua", 600.0], ["crisol", "martillo", 600.0],
	["vigilia", "ascua", 600.0], ["ascua", "vigilia", 600.0],
	["sepulcro", "martillo", 600.0], ["martillo", "sepulcro", 600.0],
	["tenebrario", "crisol", 600.0], ["crisol", "tenebrario", 600.0],
	# Donde el flak llega y la Forja no: sin vuelta, porque no habría respuesta.
	["vigilia", "ascua", 900.0], ["sepulcro", "martillo", 900.0], ["tenebrario", "crisol", 900.0]]


func _initialize() -> void:
	await process_frame
	var casos := CASOS
	var blindajes := [false, true]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--casos="):
			casos = Array(a.get_slice("=", 1).split(",")).map(func(c: String) -> Array:
				return [c.get_slice(":", 0), c.get_slice(":", 1), float(c.get_slice(":", 2))])
		elif a.begins_with("--blindaje="):
			blindajes = [a.get_slice("=", 1) == "si"]
	for blindaje: bool in blindajes:
		ArmamentoNave.blindaje_por_zonas = blindaje
		print("Blindaje por zonas: ", "sí (Comandante y Abisal)" if blindaje else "no (Couch General)")
		for caso: Array in casos:
			await _medir(caso[0], caso[1], caso[2])
	print("FIN")
	quit()


func _medir(tirador: String, blanco: String, distancia: float) -> void:
	var clave := "DUELO;%s;%s;%.0f;%s;" % [tirador, blanco, distancia, "si" if ArmamentoNave.blindaje_por_zonas else "no"]
	var de_tirador := _diseno(tirador)
	var de_blanco := _diseno(blanco)
	if de_tirador == null or de_blanco == null:
		print(clave, "FALTA")  # esta versión aún no tiene esa nave
		return
	var escena := Node3D.new()
	root.add_child(escena)
	var vivos: Array[ArmamentoNave] = []
	for i in DUELOS:
		var centro := Vector3(i * SEPARACION, 0, 0)
		var a := _nave(escena, de_tirador, centro, 0)
		var b := _nave(escena, de_blanco, centro + Vector3(0, 0, -distancia), 1)
		# El blanco responde, para que se coloque en ángulo como en la batalla,
		# pero a quien se mide no se le deja caer antes.
		a.herida.connect(func(_n: Node3D) -> void: a.dano_recibido = 0.0)
		a.objetivo = b.nave
		b.objetivo = a.nave
		a.fuego_libre = true
		b.fuego_libre = true
		vivos.append(b)
	var tiempos: Array[float] = []
	var t := 0.0
	while not vivos.is_empty() and t < TOPE:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		for b: ArmamentoNave in vivos.duplicate():
			if b.esta_hundida:
				tiempos.append(t)
				vivos.erase(b)
	for i in vivos.size():
		tiempos.append(TOPE)
	tiempos.sort()
	var media: float = tiempos.reduce(func(s, x): return s + x, 0.0) / tiempos.size()
	print("  %s contra %s a %.0f m: hundido en %.0f s (de %.0f a %.0f)%s" % [tirador, blanco, distancia, media, tiempos[0], tiempos[-1],
		"  %d sin hundir en %.0f s" % [vivos.size(), TOPE] if not vivos.is_empty() else ""])
	print(clave, "%.1f;%.1f;%.1f;%d" % [media, tiempos[0], tiempos[-1], vivos.size()])
	escena.queue_free()
	await process_frame


## El diseño de fábrica de esa nave, en la carpeta de su facción; null si no está.
func _diseno(nombre: String) -> DisenoNave:
	for faccion in DirAccess.get_directories_at(CASCOS):
		var ruta := "%s/%s/diseno_%s.tres" % [CASCOS, faccion, nombre]
		if ResourceLoader.exists(ruta):
			return load(ruta)
	return null


func _nave(escena: Node3D, d: DisenoNave, pos: Vector3, bando: int) -> ArmamentoNave:
	var n := d.casco.modelo.instantiate() as Node3D
	escena.add_child(n)
	n.global_position = pos
	n.rotation.y = 0.0 if bando == 0 else PI
	var arm := ArmamentoNave.montar(n, d, bando)
	MotorNave.montar(n, d.casco)
	return arm
