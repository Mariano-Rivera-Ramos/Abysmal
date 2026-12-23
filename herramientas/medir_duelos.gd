## Cuánto tarda en hundirse una nave en un duelo solo de torretas, con las armas y
## el movimiento de verdad. Solo usa funciones que no cambian de una versión a
## otra, así que sirve para comparar una rama con main (con la ruta completa de
## este archivo, desde la copia de cada una):
##   godot --headless --fixed-fps 60 --path . -s res://herramientas/medir_duelos.gd
extends SceneTree

## Cada caso sale dos veces: primero sin blindaje y luego con él.
## Duelos a la vez de cada caso, lejos unos de otros.
const DUELOS := 8
const SEPARACION := 6000.0
const TOPE := 600.0
const CASOS := [
	["martillo", "martillo", 400.0], ["martillo", "martillo", 600.0], ["martillo", "martillo", 780.0],
	["ascua", "ascua", 600.0], ["martillo", "ascua", 600.0], ["crisol", "martillo", 600.0]]


func _initialize() -> void:
	await process_frame
	for blindaje in [false, true]:
		ArmamentoNave.blindaje_por_zonas = blindaje
		print("Blindaje por zonas: ", "sí (Comandante y Abisal)" if blindaje else "no (Couch General)")
		for caso: Array in CASOS:
			await _medir(caso[0], caso[1], caso[2])
	print("FIN")
	quit()


func _medir(tirador: String, blanco: String, distancia: float) -> void:
	var escena := Node3D.new()
	root.add_child(escena)
	var vivos: Array[ArmamentoNave] = []
	for i in DUELOS:
		var centro := Vector3(i * SEPARACION, 0, 0)
		var a := _nave(escena, tirador, centro, 0)
		var b := _nave(escena, blanco, centro + Vector3(0, 0, -distancia), 1)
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
	print("  %s contra %s a %.0f m: hundido en %.0f s (de %.0f a %.0f)%s" % [tirador, blanco, distancia,
		tiempos.reduce(func(s, x): return s + x, 0.0) / tiempos.size(), tiempos[0], tiempos[-1],
		"  %d sin hundir en %.0f s" % [vivos.size(), TOPE] if not vivos.is_empty() else ""])
	escena.queue_free()
	await process_frame


func _nave(escena: Node3D, nombre: String, pos: Vector3, bando: int) -> ArmamentoNave:
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_%s.tres" % nombre)
	var n := d.casco.modelo.instantiate() as Node3D
	escena.add_child(n)
	n.global_position = pos
	n.rotation.y = 0.0 if bando == 0 else PI
	var arm := ArmamentoNave.montar(n, d, bando)
	MotorNave.montar(n, d.casco)
	return arm
