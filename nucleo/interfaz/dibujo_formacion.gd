## Dibujo de una formación vista desde arriba, con la proa hacia arriba: una punta
## de flecha por nave, más grande cuanto mayor es su tonelaje. Sale de los mismos
## puestos que usa la flota en batalla.
class_name DibujoFormacion
extends Control

const COLOR := Color(1.0, 0.55, 0.25)
## Media anchura de la punta de una nave ligera y grosor de su trazo (píxeles).
## Cada tonelaje suma otra vez lo mismo de ancho: una media mide el doble.
const PUNTA := 7.0
const GROSOR := 2.5
## Píxeles por unidad de separación, si caben.
const ESCALA := 44.0
## En un control más pequeño que este, el dibujo entero encoge.
const COMPLETO := Vector2(140.0, 124.0)

var ficha: FichaGlosario:
	set(f):
		ficha = f
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if ficha == null:
		return
	var puestos := ficha.puestos()
	var caja := Rect2()
	var mayor := 0.0
	for i in puestos.size():
		caja = caja.expand(Vector2(puestos[i].x, puestos[i].z))
		mayor = maxf(mayor, _punta(i))
	var zoom := minf(1.0, minf(size.x / COMPLETO.x, size.y / COMPLETO.y))
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * zoom)
	var util := size / zoom - Vector2.ONE * mayor * 3.0
	var escala := minf(ESCALA, minf(util.x / maxf(caja.size.x, 0.01), util.y / maxf(caja.size.y, 0.01)))
	for i in puestos.size():
		var c := (Vector2(puestos[i].x, puestos[i].z) - caja.get_center()) * escala
		var t := _punta(i)
		punta(self, c + Vector2(0, -t), Vector2.UP, t * 2.0, t, COLOR, GROSOR + ficha.naves[i].casco.tonelaje * 1.5)


## Una punta de flecha abierta (una nave, o el final de una flecha) con el vértice en
## `vertice` y mirando a `dir`. Se llama desde el _draw de `lienzo`.
static func punta(lienzo: CanvasItem, vertice: Vector2, dir: Vector2, largo: float, medio_ancho: float, color: Color, grosor: float) -> void:
	var base := vertice - dir * largo
	var lado := dir.orthogonal() * medio_ancho
	lienzo.draw_polyline(PackedVector2Array([base + lado, vertice, base - lado]), color, grosor, true)


func _punta(i: int) -> float:
	return PUNTA * (1.0 + ficha.naves[i].casco.tonelaje)
