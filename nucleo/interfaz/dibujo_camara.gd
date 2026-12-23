## Dibujo de un control de la cámara: las teclas o el ratón, con lo que se pulsa
## en color y una flecha hacia donde se mueve.
class_name DibujoCamara
extends Control

const COLOR := DibujoFormacion.COLOR
const COLOR_APAGADO := Color(0.45, 0.6, 0.65)
## Lado del dibujo en sus propias unidades; se estira hasta llenar el control.
const LADO := 124.0
const GROSOR := 2.5
const TECLA := 32.0
const RATON := Vector2(46.0, 66.0)

var gesto := FichaCamara.Gesto.TECLAS


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x, size.y) / LADO)
	match gesto:
		FichaCamara.Gesto.TECLAS:
			_tecla(Vector2(0, -18), "W")
			for i in 3:
				_tecla(Vector2((i - 1) * (TECLA + 4.0), 18), "ASD"[i])
		FichaCamara.Gesto.ARRASTRE:
			_raton(Vector2(0, -12), true, false)
			_flecha(Vector2(0, 40), Vector2(-42, 40))
			_flecha(Vector2(0, 40), Vector2(42, 40))
		FichaCamara.Gesto.RUEDA:
			_raton(Vector2(-14, 0), false, true)
			_flecha(Vector2(32, -4), Vector2(32, -32))
			_flecha(Vector2(32, 4), Vector2(32, 32))
		FichaCamara.Gesto.GIRO:
			_raton(Vector2.ZERO, false, true)
			const RADIO := 48.0
			for lado: float in [-1.0, 1.0]:
				var medio := PI * 0.5 - lado * PI * 0.5
				draw_arc(Vector2.ZERO, RADIO, medio - 0.6, medio + 0.6, 24, COLOR, GROSOR, true)
				# Las dos puntas siguen el mismo giro.
				var fin := Vector2.from_angle(medio + 0.6)
				_punta(fin * RADIO, fin.orthogonal() * -1.0)
		FichaCamara.Gesto.IR_A_LA_NAVE:
			_tecla(Vector2(-34, 0), "F")
			_flecha(Vector2(-10, 0), Vector2(18, 0))
			var nave := Vector2(42, 0)
			draw_polyline(PackedVector2Array([nave + Vector2(-9, 9), nave + Vector2(0, -9), nave + Vector2(9, 9)]), COLOR, GROSOR, true)
			draw_arc(nave, 18.0, 0.0, TAU, 32, COLOR_APAGADO, 1.5, true)


func _tecla(centro: Vector2, letra: String) -> void:
	const LETRA := 18
	_caja(Rect2(centro - Vector2.ONE * TECLA * 0.5, Vector2.ONE * TECLA), 6, false, COLOR)
	var fuente := get_theme_default_font()
	var alto := (fuente.get_ascent(LETRA) - fuente.get_descent(LETRA)) * 0.5
	draw_string(fuente, centro + Vector2(-TECLA * 0.5, alto), letra, HORIZONTAL_ALIGNMENT_CENTER, TECLA, LETRA, COLOR)


## `botones`: el izquierdo y el derecho pulsados; `rueda`: la rueda o el central.
func _raton(centro: Vector2, botones: bool, rueda: bool) -> void:
	var cuerpo := Rect2(centro - RATON * 0.5, RATON)
	if botones:
		var boton := Vector2(RATON.x * 0.5 - 6.0, 24.0)
		_caja(Rect2(cuerpo.position + Vector2(4, 4), boton), 8, true, COLOR)
		_caja(Rect2(cuerpo.position + Vector2(RATON.x - 4.0 - boton.x, 4), boton), 8, true, COLOR)
	_caja(cuerpo, int(RATON.x * 0.5) - 6, false, COLOR_APAGADO)
	if not botones:
		_caja(Rect2(centro + Vector2(-4, -26), Vector2(8, 20)), 4, rueda, COLOR if rueda else COLOR_APAGADO)


func _caja(r: Rect2, esquina: int, llena: bool, color: Color) -> void:
	var caja := StyleBoxFlat.new()
	caja.bg_color = color
	caja.border_color = color
	caja.draw_center = llena
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(esquina)
	draw_style_box(caja, r)


func _flecha(desde: Vector2, hasta: Vector2) -> void:
	draw_line(desde, hasta, COLOR, GROSOR, true)
	_punta(hasta, desde.direction_to(hasta))


func _punta(pos: Vector2, dir: Vector2) -> void:
	var lado := dir.orthogonal() * 6.0
	draw_polyline(PackedVector2Array([pos - dir * 8.0 + lado, pos, pos - dir * 8.0 - lado]), COLOR, GROSOR, true)
