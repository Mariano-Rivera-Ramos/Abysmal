## Recuadros de contacto (y una marca discreta en las naves propias), como en un radar de la Segunda Guerra Mundial
## (biblia: sonar-y-vision.md): cuatro esquinas alrededor de cada nave enemiga
## que se ve y una línea con lo que se sabe de ella. Ayudan a leer la batalla
## desde la cámara estratégica sin tener que iluminar la escena.
class_name MarcasContacto
extends Control

@export var vision: SistemaVision
@export var color: Color = Color(1.0, 0.72, 0.3, 0.9)
## Tus naves llevan una marca discreta: se encuentran aunque su casco oscuro
## se pierda contra el fondo.
@export var color_propio: Color = Color(0.4, 0.85, 1.0, 0.55)
@export var marcar_propias: bool = true
## Color de los puntos y recuadros del sonar.
@export var color_sonar: Color = Color(0.45, 1.0, 0.85, 0.85)
## Lado mínimo del recuadro en píxeles.
@export var lado_minimo: float = 18.0

var _fuente: Font
## Etiquetas ya dibujadas en este fotograma (para que no se pisen).
var _ocupado: Array[Rect2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuente = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if vision == null or not vision.is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_ocupado.clear()
	for u: Node3D in vision._unidades():
		var b := SistemaVision.bando_de(u)
		if b < 0:
			continue
		if b == vision.bando_jugador:
			if marcar_propias:
				var rp := _rect_en_pantalla(cam, u)
				if rp.size != Vector2.ZERO:
					_esquinas(rp, color_propio)
			continue
		var v := vision.visibilidad_de(u)
		if v < 0.5:
			continue
		var r := _rect_en_pantalla(cam, u)
		if r.size == Vector2.ZERO:
			continue
		var c := Color(color, color.a * v)
		_esquinas(r, c)
		var texto := _descripcion(u)
		_etiqueta(r.position + Vector2(0, -5), texto, 13, c)
	_dibujar_sonar(cam)


## Contactos de sonar: los puntos de los barridos anteriores se desvanecen en
## 5 barridos y dejan ver dirección y velocidad. El contacto actual lleva su
## recuadro: [o] sin identificar, [•] con su identidad. El recuadro y su
## información siguen ahí hasta que se pierde el contacto (5 barridos sin oír
## ni ver la nave); si la nave se veía y se pierde de vista, el recuadro se
## queda donde se la vio por última vez.
func _dibujar_sonar(cam: Camera3D) -> void:
	var actuales := vision.contactos_actuales()
	# Los recuadros ocupan su sitio antes que las etiquetas, para que ningún
	# texto tape el recuadro de otro contacto.
	for k in actuales:
		if not cam.is_position_behind(k.posicion):
			_ocupado.append(Rect2(cam.unproject_position(k.posicion) - Vector2(11, 11), Vector2(22, 22)))
	for k in vision.contactos:
		if cam.is_position_behind(k.posicion):
			continue
		var f := vision.frescura(k)
		if f <= 0.0:
			continue
		var s := cam.unproject_position(k.posicion)
		# El punto del contacto actual lo dibuja su recuadro: [o] hueco si no
		# se sabe quién es, [•] relleno si sí.
		if not actuales.has(k):
			draw_circle(s, 2.0 + 1.5 * f, Color(color_sonar, color_sonar.a * f))
		# Segundo latido: al llegar la onda, el punto se enciende con un aro.
		var t := vision.desde_llegada(k)
		if t < 0.5 and not k.vista:
			var a := 1.0 - t / 0.5
			draw_arc(s, 4.0 + 14.0 * (1.0 - a), 0.0, TAU, 20, Color(color_sonar, color_sonar.a * a), 1.5)
	# El recuadro y su información se quedan enteros sobre el último contacto
	# hasta que se pierde; solo se apagan durante el último barrido.
	var ultimo_barrido := 1.0 / vision.barridos_por_punto
	for k in actuales:
		if cam.is_position_behind(k.posicion):
			continue
		var s := cam.unproject_position(k.posicion)
		var r := Rect2(s - Vector2(11, 11), Vector2(22, 22))
		var c := Color(color_sonar, color_sonar.a * clampf(vision.frescura(k) / ultimo_barrido, 0.0, 1.0))
		_esquinas(r, c, 2.0)
		var conocido: bool = vision.identificadas.has(k.unidad)
		if conocido:
			draw_circle(s, 3.5, c)
		else:
			draw_arc(s, 4.0, 0.0, TAU, 12, c, 1.5)
		var texto := _descripcion(k.unidad) if conocido else "sin identificar"
		_etiqueta(r.position + Vector2(0, -5), texto, 12, c)


func _descripcion(u: Node3D) -> String:
	var arm := ArmamentoNave.de(u)
	if arm and arm.diseno and arm.diseno.casco:
		var ton: String = Tipos.Tonelaje.keys()[arm.diseno.casco.tonelaje].to_lower()
		return "%s · %s" % [arm.diseno.casco.nombre, ton]
	return String(u.name)


func _rect_en_pantalla(cam: Camera3D, u: Node3D) -> Rect2:
	var arm := ArmamentoNave.de(u)
	var caja := arm.caja if arm else AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	var r := Rect2()
	var primera := true
	for i in 8:
		var p := u.global_transform * caja.get_endpoint(i)
		if cam.is_position_behind(p):
			return Rect2()
		var s := cam.unproject_position(p)
		r = Rect2(s, Vector2.ZERO) if primera else r.expand(s)
		primera = false
	var lado := maxf(maxf(r.size.x, r.size.y), lado_minimo)
	var centro := r.get_center()
	return Rect2(centro - Vector2(lado, lado) * 0.5 - Vector2(4, 4), Vector2(lado, lado) + Vector2(8, 8))


func _esquinas(r: Rect2, c: Color, grosor := 1.5) -> void:
	var l := r.size.x * 0.25
	var a := r.position
	var b := r.end
	for p in [[a, Vector2(1, 0), Vector2(0, 1)], [Vector2(b.x, a.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(a.x, b.y), Vector2(1, 0), Vector2(0, -1)], [b, Vector2(-1, 0), Vector2(0, -1)]]:
		draw_line(p[0], p[0] + p[1] * l, c, grosor)
		draw_line(p[0], p[0] + p[2] * l, c, grosor)


## Escribe una etiqueta; si pisa otra, la baja hasta encontrar sitio.
func _etiqueta(pos: Vector2, texto: String, tam: int, c: Color) -> void:
	var medida := _fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam)
	var caja := Rect2(pos - Vector2(0, medida.y * 0.8), medida)
	for i in 8:
		var libre := true
		for o in _ocupado:
			if o.intersects(caja):
				libre = false
				caja.position.y = o.end.y + 1.0
				break
		if libre:
			break
	_ocupado.append(caja)
	draw_string(_fuente, caja.position + Vector2(0, medida.y * 0.8), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)
