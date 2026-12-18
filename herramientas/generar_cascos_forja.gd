## Genera los CascoDef y los diseños por defecto de la Forja de Batis a partir
## de los modelos de res://modelos/forja/. Ejecutar tras importar los GLB:
##   godot --headless --path . --import
##   godot --headless --path . -s res://herramientas/generar_cascos_forja.gd
extends SceneTree

## Arco de giro o de fuego por tipo de anclaje (grados).
const ARCOS := {
	Tipos.TipoAnclaje.TORRETA: 300.0,
	Tipos.TipoAnclaje.ANTIPROX: 180.0,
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
	c.tonelaje = Tipos.Tonelaje.LIGERA
	c.subclase = "exploración"
	c.masa_toneladas = 220.0
	c.velocidad_max = 16.0
	c.giro_grados_s = 50.0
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


func _asig(id: String, modulo: ModuloDef, gema: GemaDef) -> AsignacionModulo:
	var a := AsignacionModulo.new()
	a.anclaje_id = id
	a.modulo = modulo
	a.gema = gema
	return a


func _diseno_ascua(casco: CascoDef) -> void:
	var d := DisenoNave.new()
	d.nombre = "Ascua de la Forja"
	d.casco = casco
	d.afinacion = load("res://datos/afinaciones/carmesi_fuego.tres")
	# Provisional: el láser de ráfagas, la antiproximidad y los torpedos de
	# la Forja todavía no tienen datos. Se usa el cañón ligero de ejemplo.
	d.asignaciones = [
		_asig("anc_motor_01", load("res://datos/modulos/motor_gema.tres"), load("res://datos/gemas/gema_fumarola.tres")),
		_asig("anc_torreta_01", load("res://datos/armas/canon_ligero.tres"), load("res://datos/gemas/esquirla_fumarola.tres")),
	]
	_guardar(d, "res://datos/cascos/forja/diseno_ascua.tres")
