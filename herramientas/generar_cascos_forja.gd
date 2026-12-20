## Genera los CascoDef y los diseños por defecto de la Forja de Batis a partir
## de los modelos de res://modelos/forja/. Ejecutar tras importar los GLB:
##   godot --headless --path . --import
##   godot --headless --path . -s res://herramientas/generar_cascos_forja.gd
extends SceneTree

## Arco de giro o de fuego por tipo de anclaje (grados).
const ARCOS := {
	Tipos.TipoAnclaje.TORRETA: 300.0,
	Tipos.TipoAnclaje.ANTIPROX: 240.0,
	Tipos.TipoAnclaje.TUBO_PROA: 0.0,
	Tipos.TipoAnclaje.ALIENTO: 0.0,
	Tipos.TipoAnclaje.SENSOR: 360.0,
	Tipos.TipoAnclaje.MOTOR: 0.0,
}


func _init() -> void:
	var ascua := _casco_ascua()
	if ascua == null:
		quit(1)
		return
	_diseno_ascua(ascua)
	var martillo := _casco_martillo()
	if martillo == null:
		quit(1)
		return
	_diseno_martillo(martillo)
	var crisol := _casco_crisol()
	if crisol == null:
		quit(1)
		return
	_diseno_crisol(crisol)
	print("Cascos de la Forja generados.")
	quit()


func _guardar(res: Resource, ruta: String) -> Resource:
	var err := ResourceSaver.save(res, ruta, ResourceSaver.FLAG_CHANGE_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [ruta, err])
	res.take_over_path(ruta)
	return res


func _curva(inicio: float, fin: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(1.0, maxf(inicio, fin))
	c.add_point(Vector2(0.0, inicio))
	c.add_point(Vector2(1.0, fin))
	return c


func _casco(ruta_modelo: String) -> CascoDef:
	if not ResourceLoader.exists(ruta_modelo):
		push_error("Falta el modelo %s: ejecuta antes el script de Blender y la importación." % ruta_modelo)
		return null
	var c := CascoDef.new()
	c.modelo = load(ruta_modelo)
	c.actualizar_anclajes_desde_modelo()
	for a in c.anclajes:
		a.arco_grados = ARCOS.get(a.tipo, 0.0)
	return c


func _casco_ascua() -> CascoDef:
	var c := _casco("res://modelos/forja/ascua.glb")
	if c == null:
		return null
	c.nombre = "Ascua"
	c.potencia_nucleo = 100.0
	c.huecos_utilidad_trasera = 1
	c.tonelaje = Tipos.Tonelaje.LIGERA
	c.subclase = "exploración"
	c.masa_toneladas = 220.0
	c.velocidad_max = 40.0
	c.giro_grados_s = 90.0  # media vuelta en 2 s
	c.segundos_a_velocidad_max = 2.0
	c.blindaje_proa = 25.0
	c.blindaje_costados = 18.0
	c.blindaje_popa = 10.0
	var f := FirmaSensorial.new()
	# Pequeña y rápida para ser del fuego, pero ruidosa (facciones 4.5).
	f.ruido_base = 6.0
	f.ruido_por_velocidad = _curva(0.0, 28.0)
	f.luz_base = 2.0
	f.eco_base = 1.5
	f.huella = PackedStringArray(["casco largo y bajo", "proa en espolón", "dos chimeneas", "tonelaje ligero"])
	f.tamano_silueta = 15.0
	c.firma = f
	c.lore = "Casco ligero de la Forja de Batis. Encuentra al enemigo a fuerza de sonar activo: como el fuego ya hace ruido, delatarse le cuesta poco."
	return _guardar(c, "res://datos/cascos/forja/ascua.tres")


func _casco_martillo() -> CascoDef:
	var c := _casco("res://modelos/forja/martillo.glb")
	if c == null:
		return null
	c.nombre = "Martillo"
	c.potencia_nucleo = 400.0
	c.huecos_utilidad_trasera = 2
	c.tonelaje = Tipos.Tonelaje.MEDIA
	c.subclase = "línea"
	c.masa_toneladas = 3200.0
	c.velocidad_max = 25.0
	c.giro_grados_s = 40.0  # media vuelta en 4,5 s
	c.segundos_a_velocidad_max = 4.0
	c.blindaje_proa = 120.0
	c.blindaje_costados = 80.0
	c.blindaje_popa = 40.0
	c.blindaje_arriba = 50.0
	c.blindaje_abajo = 45.0
	for id_torreta in ["anc_torreta_01", "anc_torreta_02"]:
		var torreta := c.buscar_anclaje(id_torreta)
		if torreta:
			torreta.tamano_maximo = 2
	var f := FirmaSensorial.new()
	f.ruido_base = 14.0
	f.ruido_por_velocidad = _curva(0.0, 40.0)
	f.luz_base = 8.0
	f.eco_base = 5.0
	f.huella = PackedStringArray(["casco ancho", "proa de martillo", "torretas a proa y popa", "tonelaje medio"])
	f.tamano_silueta = 60.0
	c.firma = f
	c.lore = "Nave de línea de la Forja de Batis y grueso de su flota. Su proa reforzada con un tajamar de bronce le da el nombre; choca a media distancia con una torreta doble a proa y otra a popa."
	return _guardar(c, "res://datos/cascos/forja/martillo.tres")


func _casco_crisol() -> CascoDef:
	var c := _casco("res://modelos/forja/crisol.glb")
	if c == null:
		return null
	c.nombre = "Crisol"
	c.potencia_nucleo = 1200.0
	c.huecos_utilidad_trasera = 3
	c.tonelaje = Tipos.Tonelaje.INSIGNIA
	c.subclase = "arca"
	c.masa_toneladas = 42000.0
	c.velocidad_max = 10.0
	c.giro_grados_s = 12.0  # media vuelta en 15 s
	c.segundos_a_velocidad_max = 10.0
	c.blindaje_proa = 400.0
	c.blindaje_costados = 320.0
	c.blindaje_popa = 160.0
	c.blindaje_arriba = 200.0
	c.blindaje_abajo = 180.0
	for id_torreta in ["anc_torreta_01", "anc_torreta_02"]:
		var torreta := c.buscar_anclaje(id_torreta)
		if torreta:
			torreta.tamano_maximo = 3
	var aliento := c.buscar_anclaje("anc_aliento_01")
	if aliento:
		aliento.tamano_maximo = 5
	var f := FirmaSensorial.new()
	f.ruido_base = 30.0
	f.ruido_por_velocidad = _curva(0.0, 60.0)
	f.luz_base = 25.0
	f.eco_base = 12.0
	f.huella = PackedStringArray(["casco colosal", "torre de mando alta", "chimeneas", "tonelaje insignia"])
	f.tamano_silueta = 180.0
	c.firma = f
	c.lore = "Dreadnought y Arca de la Forja de Batis. Su proa es el Aliento de Batis: al dispararlo vacía el núcleo y queda a oscuras unos 5 s, con solo el escudo en pie."
	return _guardar(c, "res://datos/cascos/forja/crisol.tres")


func _asig(id: String, modulo: ModuloDef, gema: GemaDef) -> AsignacionModulo:
	var a := AsignacionModulo.new()
	a.anclaje_id = id
	a.modulo = modulo
	a.gema = gema
	return a


const ARMAS := "res://datos/armas/forja/"
const GEMAS := "res://datos/gemas/"


## Armas de serie de la biblia. Necesita generar_armas_forja.gd.
func _armas(torretas: Array, tubos: int, antiprox: int) -> Array[AsignacionModulo]:
	var lista: Array[AsignacionModulo] = []
	for i in torretas.size():
		lista.append(_asig("anc_torreta_%02d" % (i + 1), load(ARMAS + torretas[i] + ".tres"), load(GEMAS + "gema_fumarola.tres")))
	for i in tubos:
		lista.append(_asig("anc_tubo_%02d" % (i + 1), load(ARMAS + "tubo_torpedos.tres"), load(GEMAS + "esquirla_fumarola.tres")))
	for i in antiprox:
		lista.append(_asig("anc_antiprox_%02d" % (i + 1), load(ARMAS + "antiproximidad.tres"), load(GEMAS + "esquirla_fumarola.tres")))
	return lista


func _diseno_ascua(casco: CascoDef) -> void:
	var d := DisenoNave.new()
	d.nombre = "Ascua de la Forja"
	d.casco = casco
	d.afinacion = load("res://datos/afinaciones/carmesi_fuego.tres")
	d.asignaciones = [
		_asig("anc_motor_01", load("res://datos/modulos/motor_gema.tres"), load(GEMAS + "gema_fumarola.tres")),
	]
	d.asignaciones.append_array(_armas(["torreta_mediana"], 2, 4))
	_guardar(d, "res://datos/cascos/forja/diseno_ascua.tres")


func _diseno_crisol(casco: CascoDef) -> void:
	var d := DisenoNave.new()
	d.nombre = "Crisol de la Forja"
	d.casco = casco
	d.afinacion = load("res://datos/afinaciones/carmesi_fuego.tres")
	d.asignaciones = [
		_asig("anc_motor_01", load("res://datos/modulos/motor_gema.tres"), load(GEMAS + "gema_titan.tres")),
		_asig("anc_aliento_01", load(ARMAS + "aliento_batis.tres"), load(GEMAS + "gema_titan.tres")),
	]
	d.asignaciones.append_array(_armas(["torreta_triple", "torreta_doble"], 0, 10))
	_guardar(d, "res://datos/cascos/forja/diseno_crisol.tres")


func _diseno_martillo(casco: CascoDef) -> void:
	var d := DisenoNave.new()
	d.nombre = "Martillo de la Forja"
	d.casco = casco
	d.afinacion = load("res://datos/afinaciones/carmesi_fuego.tres")
	d.asignaciones = [
		_asig("anc_motor_01", load("res://datos/modulos/motor_gema.tres"), load(GEMAS + "gema_fumarola.tres")),
	]
	d.asignaciones.append_array(_armas(["torreta_doble", "torreta_doble"], 2, 6))
	_guardar(d, "res://datos/cascos/forja/diseno_martillo.tres")
