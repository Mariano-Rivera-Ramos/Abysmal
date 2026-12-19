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
## Torpedos en el radar: las tres esquinas de un triángulo que apunta hacia
## donde va, con una raya en medio.
@export var color_torpedo_propio: Color = Color(0.35, 1.0, 0.4, 0.95)
@export var color_torpedo_enemigo: Color = Color(1.0, 0.22, 0.18, 0.95)
## Largo del triángulo del torpedo en píxeles.
@export var tamano_torpedo: float = 28.0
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
	_dibujar_torpedos(cam)


## Torpedos en su posición real: los tuyos siempre (verdes) y, sin niebla,
## también los enemigos (rojos). Con niebla, los enemigos pitan en el sonar.
func _dibujar_torpedos(cam: Camera3D) -> void:
	for n in get_tree().get_nodes_in_group(Torpedo.GRUPO):
		var t := n as Torpedo
		if t == null or cam.is_position_behind(t.global_position) or not vision.torpedo_en_radar(t.bando):
			continue
		var c := color_torpedo_propio if t.bando == vision.bando_jugador else color_torpedo_enemigo
		_triangulo(cam.unproject_position(t.global_position), _direccion_en_pantalla(cam, t.global_position, t.direccion), c)


func _direccion_en_pantalla(cam: Camera3D, pos: Vector3, dir: Vector3) -> Vector2:
	var delante := pos + dir * 20.0
	if cam.is_position_behind(delante):
		return Vector2.UP
	var hacia := cam.unproject_position(delante) - cam.unproject_position(pos)
	return hacia.normalized() if hacia.length() > 0.5 else Vector2.UP


## Como el recuadro de las naves pero en triángulo: solo sus tres esquinas,
## la punta hacia donde va y una raya en medio (el torpedo).
func _triangulo(s: Vector2, d: Vector2, c: Color) -> void:
	var lado := Vector2(-d.y, d.x)
	var l := tamano_torpedo
	var puntas := [s + d * l * 0.6, s - d * l * 0.4 + lado * l * 0.45, s - d * l * 0.4 - lado * l * 0.45]
	for i in 3:
		var p: Vector2 = puntas[i]
		for j in 3:
			if j != i:
				draw_line(p, p.lerp(puntas[j], 0.28), c, 2.0, true)
	# Separada de la punta, como en el boceto.
	draw_line(s - d * l * 0.25, s + d * l * 0.08, c, 2.0, true)


## Contactos de sonar: los puntos de los barridos anteriores se desvanecen en
## 5 barridos y dejan ver dirección y velocidad. El contacto actual lleva su
## recuadro: [o] sin identificar, [•] con su identidad. El recuadro y su
## información siguen ahí hasta que se pierde el contacto (5 barridos sin oír
## ni ver la nave), y se difuminan un escalón en cada barrido sin oírla; si la nave se veía y se pierde de vista, el recuadro se
## queda donde se la vio por última vez.
func _dibujar_sonar(cam: Camera3D) -> void:
	var actuales := vision.contactos_actuales()
	# Los recuadros ocupan su sitio antes que las etiquetas, para que ningún
	# texto tape el recuadro de otro contacto.
	for k in actuales:
		if not k.torpedo and not cam.is_position_behind(k.posicion):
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
		var cs := color_torpedo_enemigo if k.torpedo else color_sonar
		if not actuales.has(k):
			draw_circle(s, (1.5 + 1.0 * f) if k.torpedo else (2.0 + 1.5 * f), Color(cs, cs.a * f))
		# Segundo latido: al llegar la onda, el punto se enciende con un aro.
		var t := vision.desde_llegada(k)
		if t < 0.5 and not k.vista:
			var a := 1.0 - t / 0.5
			draw_arc(s, 4.0 + 14.0 * (1.0 - a), 0.0, TAU, 20, Color(cs, cs.a * a), 1.5)
	# El recuadro y su información siguen sobre el último contacto hasta que se
	# pierde. Si la nave deja de oírse, se difuminan un escalón en cada bip.
	for k in actuales:
		if cam.is_position_behind(k.posicion):
			continue
		var s := cam.unproject_position(k.posicion)
		if k.torpedo:
			# El torpedo enemigo pita como una nave, pero su marca es el
			# triángulo: se queda en el último eco y se difumina igual.
			var ct := Color(color_torpedo_enemigo, color_torpedo_enemigo.a * vision.presencia(k.unidad))
			_triangulo(s, _direccion_en_pantalla(cam, k.posicion, k.direccion), ct)
			continue
		var r := Rect2(s - Vector2(11, 11), Vector2(22, 22))
		var c := Color(color_sonar, color_sonar.a * vision.presencia(k.unidad))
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
