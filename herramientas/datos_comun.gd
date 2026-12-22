## Lo que comparten los scripts generar_*.gd: guardar recursos y armar curvas y
## asignaciones de módulos.
extends RefCounted


## Guarda `res` en `ruta` y lo deja apuntando a ese archivo: así los recursos que
## lo usen lo referencian como archivo externo.
static func guardar(res: Resource, ruta: String) -> Resource:
	var err := ResourceSaver.save(res, ruta, ResourceSaver.FLAG_CHANGE_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [ruta, err])
	res.take_over_path(ruta)
	return res


static func curva(inicio: float, fin: float) -> Curve:
	var c := Curve.new()
	# Por defecto una Curve va de 0 a 1; el ruido necesita valores mayores.
	c.max_value = maxf(1.0, maxf(inicio, fin))
	c.add_point(Vector2(0.0, inicio))
	c.add_point(Vector2(1.0, fin))
	return c


static func asignacion(anclaje: String, modulo: ModuloDef, gema: GemaDef) -> AsignacionModulo:
	var a := AsignacionModulo.new()
	a.anclaje_id = anclaje
	a.modulo = modulo
	a.gema = gema
	return a
