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
## Marca de la nave propia que se delató con un ping.
@export var color_delatada: Color = Color(1.0, 0.35, 0.25, 0.95)
## Color de los puntos del sonar y del recuadro de los contactos sin
## identificar. Los identificados usan `color`, como la nave a la vista.
@export var color_sonar: Color = Color(0.45, 1.0, 0.85, 0.85)
## Torpedos en el radar: las tres esquinas de un triángulo que apunta hacia
## donde va, con una raya en medio.
@export var color_torpedo_propio: Color = Color(0.35, 1.0, 0.4, 0.95)
@export var color_torpedo_enemigo: Color = Color(1.0, 0.22, 0.18, 0.95)
## Largo del triángulo del torpedo en píxeles.
@export var tamano_torpedo: float = 28.0
## Opacidad (fracción) que conservan los puntos del rastro hasta caducar.
@export_range(0.0, 1.0, 0.01) var rastro_alfa_minimo: float = 0.3
## Lado mínimo del recuadro en píxeles.
@export var lado_minimo: float = 18.0

var _fuente: Font
## Tamaño confirmado de cada nave enemiga (instance_id → lado en metros): se
## fija la primera vez que se la ve y se mantiene mientras no se pierda el
## rastro, así el recuadro no cambia de tamaño al entrar y salir de la vista
## (fogonazos, impactos). Se olvida cuando se pierde el contacto.
var _confirmados := {}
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
	_olvidar_rastros_perdidos()
	for u: Node3D in vision._unidades():
		var b := SistemaVision.bando_de(u)
		if b < 0:
			continue
		if b == vision.bando_jugador:
			if marcar_propias:
				var rp := _rect_en_pantalla(cam, u)
				if rp.size != Vector2.ZERO:
					# La que hizo ping hace poco: el enemigo puede saber dónde está.
					var delatada := vision.delatada_por_ping(u)
					_esquinas(rp, color_delatada if delatada else color_propio)
					if delatada:
						_etiqueta(rp.position + Vector2(0, -5), "delatada por su ping", 12, color_delatada)
			continue
		var v := vision.visibilidad_de(u)
		if v < 0.5:
			continue
		var lado := _confirmar(u)
		var r := _rect_confirmado(cam, u.global_position + _desfase(u), lado)
		if r.size == Vector2.ZERO:
			continue
		var c := Color(color, color.a * v)
		_esquinas(r, c)
		var texto := _descripcion(u)
		_etiqueta(r.position + Vector2(0, -5), texto, 13, c)
	_dibujar_sonar(cam)
	_dibujar_torpedos(cam)


## Torpedos en su posición real: los tuyos siempre (verdes) y los enemigos
## (rojos) mientras se ven. Los que no se ven pitan en el sonar.
func _dibujar_torpedos(cam: Camera3D) -> void:
	for n in get_tree().get_nodes_in_group(Torpedo.GRUPO):
		var t := n as Torpedo
		if t == null or cam.is_position_behind(t.global_position) or not vision.torpedo_en_radar(t):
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
## queda donde se la vio por última vez. Con trazo discontinuo, se la oye a
## través de la roca.
func _dibujar_sonar(cam: Camera3D) -> void:
	var actuales := vision.contactos_actuales()
	# Los recuadros ocupan su sitio antes que las etiquetas, para que ningún
	# texto tape el recuadro de otro contacto.
	for k in actuales:
		if not k.torpedo and not cam.is_position_behind(k.posicion):
			_ocupado.append(_rect_sonar(cam, k))
	# Rastro: cada nave une sus puntos con una línea tenue, del más viejo al
	# más nuevo, para leer el rumbo aunque estén muy juntos.
	var previo := {}
	for k in vision.contactos:
		if cam.is_position_behind(k.posicion):
			continue
		var f := vision.frescura(k)
		if f <= 0.0:
			continue
		var s := cam.unproject_position(k.posicion)
		# Sin identificar: aros huecos, como el [o] del recuadro, en azul.
		# Identificada: puntos rellenos, como el [•], en naranja.
		var conocido: bool = not k.torpedo and vision.identificadas.has(k.unidad)
		var cs := color_torpedo_enemigo if k.torpedo else (color if conocido else color_sonar)
		# Opacidad mínima hasta caducar: el rastro se lee entero.
		var a := cs.a * lerpf(rastro_alfa_minimo, 1.0, f)
		if previo.has(k.id) and not k.torpedo:
			draw_line(previo[k.id], s, Color(cs, a * 0.35), 1.0, true)
		previo[k.id] = s
		if not actuales.has(k):
			if k.torpedo:
				draw_circle(s, 1.5 + 1.0 * f, Color(cs, a))
			elif conocido:
				draw_circle(s, 2.5 + 1.5 * f, Color(cs, a))
			else:
				draw_arc(s, 3.0 + 1.5 * f, 0.0, TAU, 12, Color(cs, a), 1.5)
		# Segundo latido: al llegar la onda, el punto se enciende con un aro.
		var t := vision.desde_llegada(k)
		if t < 0.5 and not k.vista:
			var al := 1.0 - t / 0.5
			draw_arc(s, 4.0 + 14.0 * (1.0 - al), 0.0, TAU, 20, Color(cs, cs.a * al), 1.5)
	# El recuadro y su información siguen sobre el último contacto hasta que se
	# pierde. Si la nave deja de oírse, se difuminan un escalón en cada bip.
	for k in actuales:
		if cam.is_position_behind(k.posicion):
			continue
		var s := cam.unproject_position(k.posicion)
		if k.torpedo:
			# El torpedo enemigo pita como una nave, pero su marca es el
			# triángulo: se queda en el último eco y se difumina igual.
			var ct := Color(color_torpedo_enemigo, color_torpedo_enemigo.a * vision.presencia_id(k.id))
			_triangulo(s, _direccion_en_pantalla(cam, k.posicion, k.direccion), ct)
			continue
		var r := _rect_sonar(cam, k)
		# Azul sin identificar, naranja identificado (el mismo de la nave a la
		# vista): el color no cambia al entrar y salir de la vista.
		var conocido: bool = vision.identificadas.has(k.unidad)
		var base := color if conocido else color_sonar
		var c := Color(base, base.a * vision.presencia(k.unidad))
		if k.tras_roca:
			_recuadro_discontinuo(r, c)
		else:
			_esquinas(r, c, 2.0)
		if conocido:
			draw_circle(s, 3.5, c)
		else:
			draw_arc(s, 4.0, 0.0, TAU, 12, c, 1.5)
		var texto := _descripcion(k.unidad) if conocido else "sin identificar"
		if k.tras_roca:
			texto += " · tras la roca"
		_etiqueta(r.position + Vector2(0, -5), texto, 12, c)


## Recuadro de un contacto de sonar: del tamaño confirmado de la nave si ya se
## la vio y no se ha perdido el rastro; si no, el recuadro pequeño de siempre.
func _rect_sonar(cam: Camera3D, k: SistemaVision.Contacto) -> Rect2:
	if _confirmados.has(k.id) and vision.identificadas.has(k.unidad):
		return _rect_confirmado(cam, k.posicion + _desfase(k.unidad), _confirmados[k.id])
	var s := cam.unproject_position(k.posicion)
	return Rect2(s - Vector2(11, 11), Vector2(22, 22))


## Fija (o devuelve) el tamaño confirmado de una nave que se ve: su eslora o
## manga, la mayor, en metros. No depende de hacia dónde mire la nave.
func _confirmar(u: Node3D) -> float:
	var id := u.get_instance_id()
	if not _confirmados.has(id):
		var arm := ArmamentoNave.de(u)
		var caja := arm.caja if arm else AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
		var escala := u.global_basis.get_scale()
		_confirmados[id] = maxf(caja.size.x * escala.x, caja.size.z * escala.z)
	return _confirmados[id]


## Del origen de la nave al centro de su casco, para centrar el recuadro igual
## se vea o no.
func _desfase(u: Node3D) -> Vector3:
	var arm := ArmamentoNave.de(u) if is_instance_valid(u) else null
	return u.global_basis * arm.caja.get_center() if arm else Vector3.ZERO


## Se pierde el rastro cuando la nave no se ve y ya no queda ningún contacto
## suyo (5 barridos sin oírla ni verla, o destruida): su tamaño se olvida.
func _olvidar_rastros_perdidos() -> void:
	if _confirmados.is_empty():
		return
	var seguidos := {}
	for k in vision.contactos_actuales():
		seguidos[k.id] = true
	for id in _confirmados.keys():
		var u := instance_from_id(id) as Node3D
		if u == null or not is_instance_valid(u) or not u.is_inside_tree():
			_confirmados.erase(id)
		elif vision.visibilidad_de(u) < 0.5 and not seguidos.has(id):
			_confirmados.erase(id)


## Recuadro cuadrado de `lado` metros centrado en `centro`, medido con la escala
## de la cámara en ese punto: mismo tamaño en pantalla se vea o no la nave.
func _rect_confirmado(cam: Camera3D, centro: Vector3, lado: float) -> Rect2:
	if cam.is_position_behind(centro):
		return Rect2()
	var s := cam.unproject_position(centro)
	var px := s.distance_to(cam.unproject_position(centro + cam.global_basis.x * lado))
	var l := maxf(px, lado_minimo) + 8.0
	return Rect2(s - Vector2(l, l) * 0.5, Vector2(l, l))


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


## El recuadro de lo que se oye a través de la roca.
func _recuadro_discontinuo(r: Rect2, c: Color) -> void:
	var puntas := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		draw_dashed_line(puntas[i], puntas[(i + 1) % 4], c, 1.5, maxf(r.size.x / 7.0, 3.0))


## Aro partido en cuatro trazos: un contacto oído a través de la roca.
static func aro_discontinuo(lienzo: CanvasItem, centro: Vector2, radio: float, c: Color, grosor := 1.5) -> void:
	for i in 4:
		var desde := TAU * i / 4.0
		lienzo.draw_arc(centro, radio, desde, desde + TAU / 7.0, 5, c, grosor)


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
