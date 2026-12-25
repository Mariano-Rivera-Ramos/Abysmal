## Receta de una explosión para GeneradorExplosiones: qué piezas lleva y cómo
## crece con el tamaño. Una misma receta sirve para cualquier carga; el
## tamaño, la distancia y el color llegan al detonar.
##
## Piezas (todas opcionales):
##   destello      fogonazo inicial del color del elemento
##   pulso         la burbuja de gas que crece y se deshace al comprimirse (atlas de Blender)
##   humo          una nube que se abre y se deshace, en lugar de la burbuja del pulso
##   onda          la cáscara de presión que se abre muy rápido
##   metal         chispazo, vapor y gotas de metal fundido contra un casco
##   columna       burbujas que suben hasta perderse (delata dónde estalló)
##   cadena        explosiones secundarias que siguen a la primera
@tool
class_name ExplosionDef
extends Resource

## Cómo detona. Fija los valores de partida de `preset()`; luego cada pieza
## se puede cambiar a mano.
enum Detonacion {
	## Golpe directo de un disparo de cañón contra el casco.
	IMPACTO,
	## Torpedo u obús pesado que revienta pegado al casco.
	CONTACTO,
	## Carga que estalla cerca del blanco, sin tocarlo (espoleta de proximidad).
	PROXIMIDAD,
	## Mina: carga grande en agua libre, lenta, con mucha onda y columna.
	MINA,
	## Algo de dentro de la nave revienta (munición, gemas): cadena de estallidos.
	SECUNDARIA,
	## Torpedo derribado a medio camino por la antiproximidad: un estallido pequeño.
	DERRIBO,
	## Flak de Hadal: la gema se rompe y se traga el calor: humo en vez de fuego.
	FLAK,
}

@export var nombre: String = "Explosión"
@export var detonacion: Detonacion = Detonacion.CONTACTO
## Radio de la burbuja en metros con escala 1 (a distancia mínima del tirador).
@export_range(0.5, 300.0, 0.5) var radio: float = 10.0
## Color del núcleo (el elemento). Se cambia al detonar con el color del arma.
@export var color: Color = Color(1.0, 0.45, 0.2)

@export_group("Piezas")
@export var con_destello: bool = true
@export var con_pulso: bool = true
## El pulso sale como nube de humo, sin burbuja de gas ni fuego.
@export var de_humo: bool = false
@export var con_onda: bool = true
## Chispazo, vapor y metal fundido: solo si estalla contra un casco.
@export var con_metal: bool = false
@export var con_brasas: bool = true
## Columna de burbujas que sube (en espera: el generador de burbujas
## ascendentes está aparcado y por ahora no sale nada).
@export var con_columna: bool = true
## Radio mínimo, ya escalado, para soltar la columna.
@export_range(0.0, 100.0, 0.5) var radio_min_columna: float = 10.0

@export_group("Aspecto")
## Tamaño con el que se dibuja respecto a `radio`. Su luz pierde fuerza con él, pero
## llega igual de lejos y abre la misma niebla.
@export_range(0.05, 3.0, 0.05) var escala_visual: float = 1.0
## Multiplica lo que se abre la onda de presión.
@export_range(0.0, 5.0, 0.05) var escala_onda: float = 1.0
## Multiplica la duración del pulso: las minas son lentas, los derribos secos.
@export_range(0.2, 4.0, 0.05) var escala_duracion: float = 1.0
## Multiplica las burbujas sueltas que escapan del pulso.
@export_range(0.0, 4.0, 0.05) var escala_burbujas: float = 1.0
## Radio de luz por cada metro de radio de la burbuja.
@export_range(0.0, 20.0, 0.1) var luz_por_metro: float = 5.0
## Segundos que dura la luz con escala 1.
@export_range(0.05, 30.0, 0.05) var duracion_luz: float = 1.2
## Tamaño del destello respecto al radio.
@export_range(0.0, 4.0, 0.05) var tamano_destello: float = 0.8

@export_group("Cadena (secundarias)")
## Estallidos que siguen al primero.
@export_range(0, 20) var secundarias: int = 0
## Segundos entre el primero y el último.
@export_range(0.0, 10.0, 0.05) var segundos_cadena: float = 1.5
## Hasta dónde se reparten, en radios del primero.
@export_range(0.0, 10.0, 0.05) var dispersion_cadena: float = 1.5
## Tamaño de cada secundaria respecto al primero (se elige al azar entre
## la mitad y este valor).
@export_range(0.05, 2.0, 0.05) var escala_secundarias: float = 0.5
## Color de las secundarias (gemas que revientan). Negro = el mismo color.
@export var color_secundarias: Color = Color.BLACK

@export_group("Detección")
## Segundos que la luz abre la niebla aunque se apague antes.
@export_range(0.0, 5.0, 0.05) var segundos_revela: float = 0.3


## Receta de partida para cada forma de detonar.
static func preset(tipo: Detonacion, radio_base: float = -1.0) -> ExplosionDef:
	var d := ExplosionDef.new()
	d.detonacion = tipo
	match tipo:
		Detonacion.IMPACTO:
			d.nombre = "Golpe directo"
			d.radio = 4.0
			d.con_pulso = false
			d.con_onda = false
			d.con_metal = true
			d.con_columna = false
			d.luz_por_metro = 7.0
			d.duracion_luz = 0.8
			d.tamano_destello = 1.0
		Detonacion.CONTACTO:
			d.nombre = "Contacto con el casco"
			d.radio = 20.0
			d.con_metal = true
			d.luz_por_metro = 6.0
			d.duracion_luz = 2.5
		Detonacion.PROXIMIDAD:
			d.nombre = "Proximidad"
			d.radio = 14.0
			d.escala_onda = 1.4
			d.con_brasas = false
			d.luz_por_metro = 5.0
			d.duracion_luz = 1.5
		Detonacion.MINA:
			d.nombre = "Mina"
			d.radio = 30.0
			d.escala_onda = 1.8
			d.escala_duracion = 1.6
			d.escala_burbujas = 1.6
			d.con_brasas = false
			d.radio_min_columna = 0.0
			d.luz_por_metro = 3.5
			d.duracion_luz = 1.8
			d.tamano_destello = 0.5
			d.segundos_revela = 0.6
		Detonacion.SECUNDARIA:
			d.nombre = "Explosión secundaria"
			d.radio = 12.0
			d.con_metal = true
			d.secundarias = 5
			d.segundos_cadena = 2.2
			d.dispersion_cadena = 1.2
			d.escala_secundarias = 0.7
			d.luz_por_metro = 5.0
			d.duracion_luz = 1.2
			d.segundos_revela = 1.0
		Detonacion.DERRIBO:
			d.nombre = "Derribo"
			d.radio = 6.0
			d.escala_duracion = 0.6
			d.escala_burbujas = 0.6
			d.con_columna = false
			d.luz_por_metro = 4.0
			d.duracion_luz = 0.6
		Detonacion.FLAK:
			d.nombre = "Flak"
			d.radio = 30.0
			d.de_humo = true
			d.con_onda = false
			# El área que daña es mucho mayor que un impacto de láser: dibujada
			# entera tapaba las naves.
			d.escala_visual = 0.35
			d.con_brasas = false
			d.con_columna = false
			d.escala_burbujas = 0.5
			d.luz_por_metro = 1.8
			d.duracion_luz = 0.8
			d.tamano_destello = 0.4
	if radio_base > 0.0:
		d.radio = radio_base
	return d
