## Duelos uno contra uno, solo de torretas y con las naves quietas, de todas las naves de
## fábrica entre sí. De frente (proa contra proa, solo tira la torreta de proa) y de lado
## (costado contra costado, tiran todas). Lo lanza herramientas/probador/duelos.ps1, con la
## ruta completa de este archivo, desde la copia de la versión que se mide:
##   godot --headless --fixed-fps 60 --path . -s res://herramientas/medir_duelos.gd
##   ... -- --distancias=600,900 --blindaje=no --naves=vigilia,ascua --hechos=C:/ruta/duelos.txt
## Saca una línea {"tipo":"nave"} por nave, una {"tipo":"duelo"} por atacante, blanco, postura y
## distancia, y FIN. Se salta las líneas de duelo que ya estén en el archivo de --hechos.
extends SceneTree

## Duelos a la vez de cada pareja, lejos unos de otros.
const DUELOS := 8
const SEPARACION := 6000.0
const TOPE := 600.0
## Sin un solo disparo en estos segundos, el blanco no está a tiro (la recarga más lenta es más corta).
const SIN_TIRO := 40.0
const CASCOS := "res://datos/cascos"
## Giro de la nave respecto a mirar al otro.
const POSTURAS := {"frente": 0.0, "lado": PI / 2.0}


## Lo que hace una nave contra la otra en un duelo.
class Lado:
	var arm: ArmamentoNave
	var rival: ArmamentoNave
	var aciertos := 0
	## Segundos en agotar el casco del rival; INF si no lo ha hecho.
	var tiempo := INF
	var disparos := 0
	var dano := 0.0
	## Parte del casco que le quedaba al hundir al rival (0 a 1).
	var casco_final := 0.0
	var acabado := false

	func _init(arm_: ArmamentoNave, rival_: ArmamentoNave) -> void:
		arm = arm_
		rival = rival_
		arm.impacto.connect(func(_b: Node3D, _d: float, _m: float, _a: String) -> void:
			if not acabado:
				aciertos += 1)
		arm.objetivo = rival.nave
		arm.fuego_libre = true

	func mirar(t: float) -> void:
		if acabado:
			return
		disparos = arm.disparos_hechos
		dano = rival.dano_recibido
		# Con el mismo margen que ArmamentoNave.recibir_dano.
		if dano >= rival.casco_max() - 0.001:
			tiempo = t
			casco_final = clampf(1.0 - arm.dano_recibido / arm.casco_max(), 0.0, 1.0)
			acabado = true
		elif t >= TOPE or (t >= SIN_TIRO and disparos == 0):
			acabado = true


func _initialize() -> void:
	await process_frame
	var distancias: Array = [600.0]
	var pedidas := PackedStringArray()
	var hechos := {}
	ArmamentoNave.blindaje_por_zonas = true
	# Nadie cae: así se miden a la vez los dos sentidos, también el de la nave que pierde.
	ArmamentoNave.naves_hundibles = false
	for a in OS.get_cmdline_user_args():
		var valor := a.get_slice("=", 1)
		if a.begins_with("--distancias="):
			distancias = Array(valor.split(",")).map(func(d: String) -> float: return float(d))
		elif a.begins_with("--blindaje="):
			ArmamentoNave.blindaje_por_zonas = valor == "si"
		elif a.begins_with("--naves="):
			pedidas = valor.split(",")
		elif a.begins_with("--hechos="):
			hechos = _leer_hechos(valor)
	var naves := _naves(pedidas)
	var ids := naves.keys()
	for id: String in ids:
		_ficha(id, naves[id])
	for distancia: float in distancias:
		for postura: String in POSTURAS:
			for i in ids.size():
				for j in range(i, ids.size()):
					if not hechos.has(_clave(postura, distancia, ids[i], ids[j])) \
							or not hechos.has(_clave(postura, distancia, ids[j], ids[i])):
						await _medir(naves, ids[i], ids[j], postura, distancia)
	print("FIN")
	quit()


static func _clave(postura: String, distancia: float, atacante: String, blanco: String) -> String:
	return "%s;%d;%s;%s" % [postura, distancia, atacante, blanco]


func _leer_hechos(ruta: String) -> Dictionary:
	var hechos := {}
	if not FileAccess.file_exists(ruta):
		return hechos
	for linea in FileAccess.get_file_as_string(ruta).split("\n", false):
		if linea.begins_with("{"):
			var d: Dictionary = JSON.parse_string(linea)
			if d.tipo == "duelo":
				hechos[_clave(d.postura, d.distancia, d.atacante, d.blanco)] = true
	return hechos


## Diseños de fábrica por id: los diseno_<id>.tres de cada carpeta de facción.
func _naves(pedidas: PackedStringArray) -> Dictionary:
	var naves := {}
	for faccion in DirAccess.get_directories_at(CASCOS):
		for archivo in DirAccess.get_files_at(CASCOS.path_join(faccion)):
			var id := archivo.trim_prefix("diseno_").trim_suffix(".tres")
			if archivo.begins_with("diseno_") and (pedidas.is_empty() or id in pedidas):
				naves[id] = {"faccion": faccion, "diseno": load(CASCOS.path_join(faccion).path_join(archivo))}
	return naves


func _ficha(id: String, datos: Dictionary) -> void:
	var d: DisenoNave = datos.diseno
	var torretas := []
	for asig in d.asignaciones:
		var arma := asig.modulo as ArmaDef
		if arma and asig.anclaje_id.begins_with("anc_torreta"):
			torretas.append({"arma": arma.nombre, "alcance": arma.alcance_max})
	print(JSON.stringify({"tipo": "nave", "id": id, "nombre": d.nombre, "faccion": datos.faccion,
		"tonelaje": int(d.casco.tonelaje), "casco": d.casco.vida() * d.mejora(&"mult_casco"), "torretas": torretas}))


func _medir(naves: Dictionary, uno: String, otro: String, postura: String, distancia: float) -> void:
	var escena := Node3D.new()
	root.add_child(escena)
	var unos: Array[Lado] = []
	var otros: Array[Lado] = []
	for i in DUELOS:
		var centro := Vector3(i * SEPARACION, 0, 0)
		var a := _nave(escena, naves[uno].diseno, centro, POSTURAS[postura], 0)
		var b := _nave(escena, naves[otro].diseno, centro + Vector3(0, 0, -distancia), PI + POSTURAS[postura], 1)
		unos.append(Lado.new(a, b))
		otros.append(Lado.new(b, a))
	var todos: Array[Lado] = []
	todos.append_array(unos)
	todos.append_array(otros)
	var t := 0.0
	while not todos.all(func(l: Lado) -> bool: return l.acabado):
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		for l: Lado in todos:
			l.mirar(t)
	if uno == otro:
		var rivales: Array[Lado] = []
		rivales.append_array(otros)
		rivales.append_array(unos)
		_anotar(uno, otro, postura, distancia, todos, rivales)
	else:
		_anotar(uno, otro, postura, distancia, unos, otros)
		_anotar(otro, uno, postura, distancia, otros, unos)
	escena.queue_free()
	await process_frame


## Una línea con lo que hace `atacante`; `contrarios[i]` es el rival de `lados[i]` en ese duelo.
func _anotar(atacante: String, blanco: String, postura: String, distancia: float, lados: Array[Lado], contrarios: Array[Lado]) -> void:
	var tiempos: Array[float] = []
	var segundos := 0.0
	var dano := 0.0
	var disparos := 0
	var aciertos := 0
	var gana := 0
	var casco_final := 0.0
	for i in lados.size():
		var l := lados[i]
		segundos += minf(l.tiempo, TOPE)
		dano += l.dano
		disparos += l.disparos
		aciertos += l.aciertos
		if l.tiempo < INF:
			tiempos.append(l.tiempo)
		if l.tiempo < contrarios[i].tiempo:
			gana += 1
			casco_final += l.casco_final
	tiempos.sort()
	var linea := {"tipo": "duelo", "postura": postura, "distancia": int(distancia), "atacante": atacante, "blanco": blanco,
		"duelos": lados.size(), "hundidos": tiempos.size(), "gana": gana, "dps": snappedf(dano / segundos, 0.01),
		"torretas": _a_tiro(lados[0]), "disparos": disparos, "aciertos": aciertos}
	if not tiempos.is_empty():
		linea["ttk"] = snappedf(tiempos.reduce(func(s: float, x: float) -> float: return s + x, 0.0) / tiempos.size(), 0.1)
		linea["min"] = snappedf(tiempos[0], 0.1)
		linea["max"] = snappedf(tiempos[-1], 0.1)
	if gana > 0:
		linea["casco_final"] = snappedf(casco_final / gana, 0.01)
	print(JSON.stringify(linea))


## Torretas que tienen al rival en su arco y a su alcance.
func _a_tiro(l: Lado) -> int:
	var centro := l.rival.centro_global()
	return l.arm.torretas.filter(func(t: Dictionary) -> bool:
		return l.arm._en_arco(t.anc, centro, t.arco) and t.anc.global_position.distance_to(centro) <= t.arma.alcance_max).size()


func _nave(escena: Node3D, d: DisenoNave, pos: Vector3, rumbo: float, bando: int) -> ArmamentoNave:
	var n := d.casco.modelo.instantiate() as Node3D
	escena.add_child(n)
	n.global_position = pos
	n.rotation.y = rumbo
	return ArmamentoNave.montar(n, d, bando)
