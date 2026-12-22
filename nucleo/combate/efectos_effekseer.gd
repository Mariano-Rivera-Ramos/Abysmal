## Capa de Effekseer sobre los efectos de combate: chispas que frenan en el
## agua, destellos en estrella, ondas de presión, brasas y vapor.
## Los .efkefc salen de herramientas/effekseer/GeneradorEfekseer (código, no
## editor) y son blancos: aquí se tiñen con el color del elemento del arma.
## Si el plugin no está (exportación sin él, o se apaga `activo`), no sale
## nada y quedan los efectos de siempre.
class_name EfectosEffekseer
extends RefCounted

const CARPETA := "res://datos/effekseer/"

## Apagar para comparar con los efectos sin Effekseer (tecla E en la prueba
## de explosiones).
static var activo := true

## Cuántos de cada efecto a la vez. Una salva enorme tapaba la CPU; los que
## pasan del tope conservan bola, burbujas, brasas y luz, sin esta capa.
const TOPE := 8

## Hasta dónde llegan las piezas de un efecto, en metros a escala 1.
const ALCANCE := 5.0
## Los que no se ven siguen su animación ocultos, sin gastar dibujo, por si la
## cámara se acerca a tiempo. Cuántos de cada a la vez.
const TOPE_OCULTOS := 16

static var tope := TOPE
## Tamaño en pantalla (px) por debajo del cual no se distingue nada y se oculta.
## A cero, los pequeños se dibujan siempre (para comparar).
static var pixeles_minimos := 12.0
## Emisor -> [nombre, radio en metros].
static var _vivos := {}
static var _efectos := {}
static var _hay_plugin := -1


static func disponible() -> bool:
	if not activo:
		return false
	if _hay_plugin < 0:
		_hay_plugin = 1 if ClassDB.class_exists(&"EffekseerEmitter3D") else 0
	return _hay_plugin == 1


## Lanza el efecto `nombre` (explosion, fogonazo, impacto, chispazo_roca) en
## `pos`, a `escala` metros por unidad y teñido de `color`.
## `adelante` (si no es cero) apunta el -Z del efecto: hacia dónde sale el
## fogonazo. `arriba` (si no es cero) apunta su +Y: la normal del casco.
## Se borra solo al acabar. Si desde la cámara no se vería, nace oculto y aparece
## por donde vaya su animación cuando la cámara se acerca (`_revisar`).
## Devuelve null si no hay Effekseer o si ya hay demasiados.
static func lanzar(padre: Node, nombre: String, pos: Vector3, escala: float, color: Color, adelante: Vector3 = Vector3.ZERO, arriba: Vector3 = Vector3.ZERO, velocidad: float = 1.0) -> Node3D:
	if not disponible() or padre == null:
		return null
	var radio := maxf(escala, 0.01) * ALCANCE
	var visto := not padre.is_inside_tree() or se_ve(padre.get_viewport().get_camera_3d(), pos, radio)
	if tope <= 0 or _cuantos(nombre, visto) >= (tope if visto else TOPE_OCULTOS):
		return null
	var efecto: Resource = _efecto(nombre)
	if efecto == null:
		return null
	var e := ClassDB.instantiate(&"EffekseerEmitter3D") as Node3D
	if e == null:
		return null
	e.set(&"effect", efecto)
	e.set(&"autoplay", false)
	e.set(&"autofree", true)
	e.set(&"color", Color(color.r, color.g, color.b, 1.0))
	e.set(&"speed", velocidad)
	e.visible = visto
	_vivos[e] = [nombre, radio]
	e.tree_exited.connect(func() -> void: _vivos.erase(e), CONNECT_ONE_SHOT)
	var arbol := Engine.get_main_loop() as SceneTree
	if not arbol.process_frame.is_connected(_revisar):
		arbol.process_frame.connect(_revisar)
	padre.add_child(e)
	e.global_transform = Transform3D(_orientacion(adelante, arriba).scaled(Vector3.ONE * maxf(escala, 0.01)), pos)
	e.call(&"play")
	return e


## Si una esfera de `radio` metros en `pos` entra en el encuadre y se ve de un
## tamaño que se distinga. Sin cámara dice que sí.
static func se_ve(camara: Camera3D, pos: Vector3, radio: float) -> bool:
	return camara == null or _se_ve(camara, camara.get_frustum(), pos, radio)


static func _se_ve(camara: Camera3D, planos: Array[Plane], pos: Vector3, radio: float) -> bool:
	# Las normales del encuadre miran hacia fuera.
	for plano: Plane in planos:
		if plano.distance_to(pos) > radio:
			return false
	var metros_en_alto := camara.size
	if camara.projection == Camera3D.PROJECTION_PERSPECTIVE:
		metros_en_alto = 2.0 * camara.global_position.distance_to(pos) * tan(deg_to_rad(camara.fov) * 0.5)
	return 2.0 * radio * camara.get_viewport().get_visible_rect().size.y >= pixeles_minimos * metros_en_alto


static func _cuantos(nombre: String, visibles: bool) -> int:
	var n := 0
	for e: Node3D in _vivos:
		if _vivos[e][0] == nombre and e.visible == visibles:
			n += 1
	return n


## Cada fotograma: oculta los que dejan de verse y saca los que ya se ven, sin
## pasar del tope.
static func _revisar() -> void:
	var camara: Camera3D = null
	var planos: Array[Plane] = []
	var por_salir: Array[Node3D] = []
	for e: Node3D in _vivos:
		if not e.is_inside_tree():
			continue
		var suya := e.get_viewport().get_camera_3d()
		if suya != camara:
			camara = suya
			if camara:
				planos = camara.get_frustum()
		var visto := camara == null or _se_ve(camara, planos, e.global_position, _vivos[e][1])
		if e.visible and not visto:
			e.visible = false
		elif visto and not e.visible:
			por_salir.append(e)
	for e in por_salir:
		if _cuantos(_vivos[e][0], true) < tope:
			e.visible = true


static func _efecto(nombre: String) -> Resource:
	if _efectos.has(nombre):
		return _efectos[nombre]
	var ruta := CARPETA + nombre + ".efkefc"
	var r: Resource = load(ruta) if ResourceLoader.exists(ruta) else null
	if r == null:
		push_warning("Effekseer: falta %s" % ruta)
	_efectos[nombre] = r
	return r


static func _orientacion(adelante: Vector3, arriba: Vector3) -> Basis:
	if adelante.length() > 0.01:
		var f := adelante.normalized()
		var up := Vector3.UP if absf(f.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
		return Basis.looking_at(f, up)
	if arriba.length() > 0.01:
		var n := arriba.normalized()
		if n.dot(Vector3.UP) < -0.999:
			return Basis(Vector3.RIGHT, PI)
		return Basis(Quaternion(Vector3.UP, n))
	return Basis.IDENTITY
