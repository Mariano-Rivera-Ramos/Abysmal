## Genera los cascos, las torretas y los diseños de fábrica del Coro de Hadal a partir de
## los modelos de res://modelos/hadal/. Parte de los datos de la Forja: cada nave copia a su
## equivalente (Ascua, Martillo, Crisol) y aquí solo se escribe lo que cambia.
## Ejecutar después de importar los GLB y de generar_armas_forja y generar_cascos_forja:
##   godot --headless --path . -s res://herramientas/generar_hadal.gd
##
## La escarcha del flak está aparcada (MAPA.md).
extends SceneTree

const Comun := preload("res://herramientas/datos_comun.gd")
const FORJA := "res://datos/cascos/forja/"
const ARMAS_FORJA := "res://datos/armas/forja/"
const CASCOS := "res://datos/cascos/hadal/"
const ARMAS := "res://datos/armas/hadal/"
const PROYECTILES := "res://datos/proyectiles/hadal/"
const GEMAS := "res://datos/gemas/"
const ALCANCE_FLAK := 950.0  # biblia, armas.md
## Daño del flak frente al láser de su tamaño: casi siempre estalla al lado del casco y no
## pega entero. La doble sube menos para que el Sepulcro siga igualado con el Martillo.
const DANO_FLAK := {"flak_ligero": 1.4, "flak": 1.25, "flak_pesado": 1.4}

## torretas: arma de cada una, de proa a popa. gema: la del motor.
const NAVES := {
	"vigilia": {
		"nombre": "Vigilia", "copia": "ascua", "torretas": ["flak_mediano", "flak_mediano"], "tubos": 2, "antiprox": 4, "gema": "gema_fumarola",
		"huella": ["casco redondo", "dos barriles a los costados", "deriva alta", "tonelaje ligero"],
		"lore": "Casco ligero del Coro de Hadal. Va por delante de la flota con un farol a proa, y es lo último que se ve antes de que el agua se quede a oscuras.",
	},
	"sepulcro": {
		"nombre": "Sepulcro", "copia": "martillo", "torretas": ["flak_doble", "flak_doble"], "tubos": 2, "antiprox": 4, "gema": "gema_fumarola",
		"huella": ["proa en cruz", "costados anchos", "torretas a proa y popa", "tonelaje medio"],
		"lore": "Nave de línea del Coro de Hadal. Su proa en cruz es la lápida que cada tripulación talla para sí antes de zarpar.",
	},
	"tenebrario": {
		"nombre": "Tenebrario", "copia": "crisol", "torretas": ["flak_doble_pesado", "flak_doble_pesado"], "tubos": 0, "antiprox": 8, "gema": "gema_titan", "aliento": "apagavelas",
		"huella": ["casco colosal", "basílica con torres", "faroles en alto", "tonelaje insignia"],
		"lore": "Arca del Coro de Hadal, una basílica con casco. Sus faroles se apagan uno a uno durante el oficio, como las velas del candelabro que le da el nombre.",
	},
}


func _init() -> void:
	for d: String in [CASCOS, ARMAS, PROYECTILES]:
		DirAccess.make_dir_recursive_absolute(d)
	_flak("flak_mediano", "Torreta mediana de flak", "torreta_mediana", 1, _proyectil("flak_ligero", "Flak ligero", "laser_rafaga_ligero", 12.0, 45.0, "flak_ligero"), 0.08)
	_flak("flak_doble", "Torreta doble de flak", "torreta_doble", 2, _proyectil("flak", "Flak", "laser_rafaga", 18.0, 55.0, "flak_mediano"), 0.10)
	# La de popa del Crisol: cada tubo parte de uno de su triple (Mariano, 2026-12-24).
	_flak("flak_doble_pesado", "Torreta doble pesada de flak", "torreta_doble_pesada", 2, _proyectil("flak_pesado", "Flak pesado", "laser_rafaga_pesado", 24.0, 70.0, "flak_pesado"), 0.12)
	_apagavelas()
	for id: String in NAVES:
		if not ResourceLoader.exists("res://modelos/hadal/%s.glb" % id):
			push_error("Falta el modelo de %s: ejecuta antes hadal_juego.py y la importación." % id)
			quit(1)
			return
		_nave(id, NAVES[id])
	print("Naves de Hadal generadas.")
	quit()


## Vuela y se ve en vuelo como el láser de la Forja del mismo tamaño (el color lo pone
## la nave); cambia cómo estalla y pega DANO_FLAK[id] veces lo suyo.
func _proyectil(id: String, nombre: String, copia: String, radio: float, luz: float, sonido: String) -> ProyectilDef:
	var p: ProyectilDef = load("res://datos/proyectiles/forja/%s.tres" % copia).duplicate()
	p.nombre = nombre
	p.dano = snappedf(p.dano * DANO_FLAK[id], 0.01)
	p.radio_explosion = radio
	p.radio_luz_impacto = luz
	p.duracion_luz_impacto = 0.8
	p.sonido = load("res://datos/sonidos/%s.tres" % sonido)
	p.sonido_disparo = null
	return Comun.guardar(p, PROYECTILES + id + ".tres")


func _flak(id: String, nombre: String, copia: String, canones: int, proyectil: ProyectilDef, escarcha: float) -> void:
	var a: ArmaDef = load(ARMAS_FORJA + copia + ".tres").duplicate()
	a.nombre = nombre
	a.municion = "Flak"
	a.canones = canones
	a.alcance_max = ALCANCE_FLAK
	a.proyectil = proyectil
	a.dano_en_borde = 0.25
	a.espoleta = true
	# La mediana estalla en poco radio: con el error de las demás casi no llegaría al casco.
	a.error_espoleta = 0.02 if proyectil.radio_explosion < 15.0 else 0.03
	a.segundos_entre_disparos = 0.0
	a.escarcha = escarcha
	# También es la caída del radio de la explosión: de lejos llega medio llena.
	a.caida_radio_luz = Comun.curva(1.0, 0.5)
	a.efecto = "Estalla a la distancia del blanco, aunque no lo toque, en un radio de %d m. De lejos, la mitad de radio. %s a %d m." % [int(proyectil.radio_explosion), "Un cañón" if canones == 1 else "Dos cañones", int(ALCANCE_FLAK)]
	a.lore = "Lanza gemas vaciadas con espoleta de tiempo: todas se rompen a la vez al llegar. De lejos llegan medio llenas y estallan con menos fuerza."
	Comun.guardar(a, ARMAS + id + ".tres")


## La superarma del Tenebrario: no hace daño, deja sin energía.
func _apagavelas() -> void:
	var p := ProyectilDef.new()
	p.nombre = "Pulso de Apagavelas"
	p.velocidad = 600.0
	p.dano = 0.0
	p.radio_luz_impacto = 0.0
	p.duracion_luz_impacto = 0.0
	p.radio_explosion = 0.0
	Comun.guardar(p, PROYECTILES + "apagavelas.tres")
	var a := ApagavelasDef.new()
	a.nombre = "Apagavelas"
	a.tamano = 5
	a.grado_gema_minimo = Tipos.GradoGema.GEMA_TITAN
	a.tonelaje_minimo = Tipos.Tonelaje.INSIGNIA
	a.energia = 500.0
	a.alcance_max = 1800.0
	a.cadencia = 1.0
	a.proyectil = p
	a.ruido_disparo = 150.0
	a.luz_fogonazo = 40.0
	a.dispersion_grados = 0.0
	a.caida_dano = Comun.curva(1.0, 0.5)
	a.efecto = "Superarma del Arca. Pulso que se ensancha hasta %d m de radio y deja sin energía a las naves que atraviesa: %.0f s de cerca, la mitad a %d m. Sin daño. Lo para la roca." % [int(a.radio_final), a.segundos_apagado, int(a.alcance_max)]
	a.lore = "Mientras carga, los faroles del Tenebrario se apagan uno a uno, como las velas del oficio. La última que se apaga es la del enemigo."
	Comun.guardar(a, ARMAS + "apagavelas.tres")


func _nave(id: String, n: Dictionary) -> void:
	var c: CascoDef = load(FORJA + n.copia + ".tres").duplicate()
	var tamano := c.buscar_anclaje("anc_torreta_01").tamano_maximo
	var arcos := {}
	for a in c.anclajes:
		arcos[a.tipo] = a.arco_grados
	c.nombre = n.nombre
	c.lore = n.lore
	c.modelo = load("res://modelos/hadal/%s.glb" % id)
	c.anclajes = []
	c.actualizar_anclajes_desde_modelo()
	for a in c.anclajes:
		a.arco_grados = arcos.get(a.tipo, 0.0)
		if a.tipo == Tipos.TipoAnclaje.TORRETA:
			a.tamano_maximo = tamano
		elif a.tipo == Tipos.TipoAnclaje.ALIENTO:
			a.tamano_maximo = 5
	c.firma = c.firma.duplicate()
	c.firma.huella = PackedStringArray(n.huella)
	Comun.guardar(c, CASCOS + id + ".tres")

	var d := DisenoNave.new()
	d.nombre = "%s de Hadal" % n.nombre
	d.casco = c
	d.afinacion = load("res://datos/afinaciones/indigo_hadal.tres")
	var gema: GemaDef = load(GEMAS + "gema_fumarola.tres")
	var esquirla: GemaDef = load(GEMAS + "esquirla_fumarola.tres")
	var lista: Array[AsignacionModulo] = [Comun.asignacion("anc_motor_01", load("res://datos/modulos/motor_gema.tres"), load(GEMAS + n.gema + ".tres"))]
	if n.has("aliento"):
		lista.append(Comun.asignacion("anc_aliento_01", load(ARMAS + n.aliento + ".tres"), load(GEMAS + n.gema + ".tres")))
	for i in n.torretas.size():
		lista.append(Comun.asignacion("anc_torreta_%02d" % (i + 1), load(ARMAS + n.torretas[i] + ".tres"), gema))
	for i in n.tubos:
		lista.append(Comun.asignacion("anc_tubo_%02d" % (i + 1), load(ARMAS_FORJA + "tubo_torpedos.tres"), esquirla))
	for i in n.antiprox:
		lista.append(Comun.asignacion("anc_antiprox_%02d" % (i + 1), load(ARMAS_FORJA + "antiproximidad.tres"), esquirla))
	d.asignaciones = lista
	Comun.guardar(d, CASCOS + "diseno_%s.tres" % id)
