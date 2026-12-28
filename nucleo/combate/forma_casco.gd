## La forma del casco de una nave: su caja, la malla real contra la que pegan los disparos
## y las zonas del blindaje.
class_name FormaCasco
extends RefCounted

var nave: Node3D
## Caja del casco en coordenadas de la nave (sirve de blanco).
var caja := AABB()
## Cuerpo con la forma real (para el punto exacto de los impactos).
var _cuerpo: StaticBody3D
## Ruta del modelo: las naves iguales comparten forma y zonas.
var _clave := ""

static var _formas := {}
static var _zonas_por_modelo := {}


func _init(nave_: Node3D, casco: CascoDef) -> void:
	nave = nave_
	caja = caja_de(nave)
	if casco and casco.modelo:
		_clave = casco.modelo.resource_path
	_crear_cuerpo()


## Los disparos dejan de pegarle.
func quitar() -> void:
	if is_instance_valid(_cuerpo):
		_cuerpo.queue_free()
	_cuerpo = null


## Caja del casco de una nave (con armas o sin ellas), en sus coordenadas.
static func caja_de(nave_: Node3D) -> AABB:
	var resultado := AABB()
	var primera := true
	var inv := nave_.global_transform.affine_inverse()
	for n in CascoDef._todos_los_nodos(nave_):
		if n is MeshInstance3D:
			var c: AABB = inv * (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			resultado = c if primera else resultado.merge(c)
			primera = false
	# La caja abraza torretas y mástiles: se encoge para que el blanco sea el casco.
	var centro := resultado.get_center()
	var tam := resultado.size * Vector3(0.85, 0.75, 0.95)
	return AABB(centro - tam * 0.5, tam)


static func radio_de_caja(caja_: AABB) -> float:
	var r := 0.0
	for i in 8:
		var p := caja_.get_endpoint(i)
		r = maxf(r, Vector2(p.x, p.z).length())
	return r


## Punto de la superficie real del casco que toca un disparo que entra en la
## caja por `entrada` yendo hacia `direccion`. Si roza la caja sin tocar la
## malla, el punto del casco más cercano yendo hacia su centro. Vacío si la
## forma aún no está en el mundo físico.
func superficie(entrada: Vector3, direccion: Vector3) -> Dictionary:
	if _cuerpo == null or not nave.is_inside_tree():
		return {}
	var espacio := nave.get_world_3d().direct_space_state
	var dir := direccion.normalized()
	var largo := caja.size.length() * 1.2
	var atras := entrada - dir * 2.0
	var r := _rayo_casco(espacio, atras, entrada + dir * largo)
	if r.is_empty():
		var centro: Vector3 = nave.global_transform * caja.get_center()
		r = _rayo_casco(espacio, entrada + (entrada - centro).normalized() * 2.0, centro)
	if r.is_empty():
		return {}
	return {"punto": r.position, "normal": r.normal}


func _rayo_casco(espacio: PhysicsDirectSpaceState3D, desde: Vector3, hasta: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, Tipos.CAPA_CASCO)
	q.collide_with_areas = false
	q.hit_back_faces = false
	var excluir: Array[RID] = []
	# Si otra nave se cruza delante, se la salta.
	for i in 4:
		q.exclude = excluir
		var r := espacio.intersect_ray(q)
		if r.is_empty() or r.collider == _cuerpo:
			return r
		excluir.append(r.rid)
	return {}


## Forma real del casco (todas las mallas visibles), compartida por las naves
## del mismo modelo. Solo responde a rayos (capa CAPA_CASCO).
func _crear_cuerpo() -> void:
	var forma: ConcavePolygonShape3D = _formas.get(_clave) if _clave != "" else null
	if forma == null:
		var caras := PackedVector3Array()
		var inv := nave.global_transform.affine_inverse()
		for n in CascoDef._todos_los_nodos(nave):
			var m := n as MeshInstance3D
			if m == null or m.mesh == null or not m.visible or m.has_meta(Tipos.META_ZONA):
				continue
			var x: Transform3D = inv * m.global_transform
			for p in m.mesh.get_faces():
				caras.append(x * p)
		if caras.is_empty():
			return
		forma = ConcavePolygonShape3D.new()
		forma.set_faces(caras)
		forma.backface_collision = true
		if _clave != "":
			_formas[_clave] = forma
	_cuerpo = StaticBody3D.new()
	_cuerpo.name = "FormaCasco"
	_cuerpo.collision_layer = Tipos.CAPA_CASCO
	_cuerpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = forma
	_cuerpo.add_child(cs)
	nave.add_child(_cuerpo)


## Zona del casco que recibe un golpe en `punto` (en el mundo). El vientre solo
## lo alcanzan las explosiones (`area`) con el centro por debajo de la nave.
func zona_en(punto: Vector3, area := false) -> String:
	var local := nave.global_transform.affine_inverse() * punto
	var desde_abajo := area and local.y < caja.position.y
	if area:
		local = local.clamp(caja.position, caja.end)
	return CascoDef.zona_de_punto(_zonas(), local, "" if desde_abajo else "vientre")


## Cajas de las zonas de su modelo, en coordenadas de la nave.
func _zonas() -> Dictionary:
	if _clave == "":
		return CascoDef.leer_zonas_de_escena(nave)
	if not _zonas_por_modelo.has(_clave):
		_zonas_por_modelo[_clave] = CascoDef.leer_zonas_de_escena(nave)
	return _zonas_por_modelo[_clave]
