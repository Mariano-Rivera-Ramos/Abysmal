## Traza una trinchera o un chasmo dentro de un MapaAbismo. Dibuja la curva en el
## editor (vista desde arriba): todo lo que cubre queda navegable y a los lados
## se levantan paredes verticales.
@tool
@icon("res://nucleo/ambiente/iconos/talla_trinchera.svg")
class_name TallaTrinchera
extends TallaCurva

enum Tipo {
	## Trinchera gigantesca de paredes verticales.
	TRINCHERA,
	## Conexión entre sistemas de trincheras, con vetas de cobre y bronce.
	CHASMO,
}

@export var tipo: Tipo = Tipo.TRINCHERA:
	set(v):
		tipo = v
		_avisar()
## Ancho navegable en metros.
@export_range(20.0, 3000.0, 1.0, "suffix:m") var ancho: float = 260.0:
	set(v):
		ancho = v
		_avisar()
## Multiplicador del ancho a lo largo del recorrido (0 = inicio, 1 = final).
## Vacío: ancho constante. Sirve para cuellos de botella y ensanches.
@export var perfil_ancho: Curve:
	set(v):
		if perfil_ancho and perfil_ancho.changed.is_connected(_avisar):
			perfil_ancho.changed.disconnect(_avisar)
		perfil_ancho = v
		if perfil_ancho:
			perfil_ancho.changed.connect(_avisar)
		_avisar()
## Cuánto varía el ancho por sí solo (0 = nada, 0.5 = hasta la mitad).
@export_range(0.0, 0.8, 0.01) var irregularidad: float = 0.2:
	set(v):
		irregularidad = v
		_avisar()
## Metros de roca con vetas a cada lado. Solo en los chasmos (biblia: tienen
## vetas de cobre y bronce). -1 = automático según el tipo.
@export_range(-1.0, 300.0, 1.0, "suffix:m") var franja_veta: float = -1.0:
	set(v):
		franja_veta = v
		_avisar()


## Talla la trinchera en el generador. `al_mapa` pasa de mundo a coordenadas del mapa.
func tallar(gen: GeneradorRelieve, al_mapa: Transform3D) -> void:
	var ps := _puntos_en_mapa(gen.resolucion, al_mapa)
	if ps.size() < 2:
		return
	var ruido := FastNoiseLite.new()
	ruido.seed = semilla
	ruido.frequency = 1.0 / maxf(ancho * 2.0, 50.0)
	var franja := franja_veta
	if franja < 0.0:
		franja = 60.0 if tipo == Tipo.CHASMO else 0.0
	var largo_total := curve.get_baked_length()
	var recorrido := 0.0
	var r_anterior := 0.0
	for k in ps.size():
		if k > 0:
			recorrido += ps[k].distance_to(ps[k - 1])
		var t := recorrido / maxf(largo_total, 0.001)
		var m := perfil_ancho.sample(clampf(t, 0.0, 1.0)) if perfil_ancho else 1.0
		var r := 0.5 * ancho * m * (1.0 + ruido.get_noise_1d(recorrido) * irregularidad)
		r = maxf(r, gen.resolucion)
		if k > 0:
			gen.estampar_tramo(ps[k - 1], ps[k], r_anterior, r, franja)
		r_anterior = r
