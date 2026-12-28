## Genera las armas de la Forja de Batis (biblia/facciones/forja-de-batis.md).
## Ejecutar antes de generar_cascos_forja.gd, que las monta en los diseños:
##   godot --headless --path . -s res://herramientas/generar_armas_forja.gd
extends SceneTree

const Comun := preload("res://herramientas/datos_comun.gd")

const DIR_ARMAS := "res://datos/armas/forja/"
const DIR_PROY := "res://datos/proyectiles/forja/"
const DIR_SONIDOS := "res://datos/sonidos/"
## Datos del astillero de cada arma: nivel, tonelaje mínimo, energía por montura y efecto
## (biblia, naves.md: requisitos de un módulo).
const ASTILLERO := {
	"torreta_mediana.tres": [1, Tipos.Tonelaje.LIGERA, 20.0, "La de serie. Un cañón a 750 m."],
	"torreta_mediana_inteligente.tres": [1, Tipos.Tonelaje.LIGERA, 20.0, "Corrige el tiro: la mitad de dispersión. Dispara un 15 % más despacio. Un cañón a 750 m."],
	"torreta_doble.tres": [1, Tipos.Tonelaje.MEDIA, 70.0, "La de serie. Dos cañones a 800 m."],
	"torreta_doble_inteligente.tres": [1, Tipos.Tonelaje.MEDIA, 70.0, "Corrige el tiro: la mitad de dispersión. Dispara un 15 % más despacio. Dos cañones a 800 m."],
	"torreta_doble_pesada.tres": [1, Tipos.Tonelaje.PESADA, 100.0, "La de serie. Dos cañones pesados a 850 m."],
	"torreta_doble_pesada_inteligente.tres": [1, Tipos.Tonelaje.PESADA, 100.0, "Corrige el tiro: la mitad de dispersión. Dispara un 15 % más despacio. Dos cañones pesados a 850 m."],
	"torreta_triple.tres": [1, Tipos.Tonelaje.PESADA, 160.0, "La de serie. Tres cañones a 850 m."],
	"torreta_triple_inteligente.tres": [1, Tipos.Tonelaje.PESADA, 160.0, "Corrige el tiro: la mitad de dispersión. Dispara un 15 % más despacio. Tres cañones a 850 m."],
	"tubo_torpedos.tres": [1, Tipos.Tonelaje.LIGERA, 5.0, "Tubo fijo de proa: torpedo de 80 de daño a 500 m. Recarga 20 s."],
	"antiproximidad.tres": [1, Tipos.Tonelaje.LIGERA, 2.0, "Defensa corta: derriba torpedos y castiga lo que se acerca."],
	"aliento_batis.tres": [1, Tipos.Tonelaje.INSIGNIA, 500.0, "La superarma del Arca. Rayo de lava a 2.400 m que estalla en lo primero que toca; deja la nave 5 s a oscuras."],
}


func _init() -> void:
	# Láser en ráfagas: cada pulso hierve el agua y deja un trazo de burbujas.
	var laser := _proyectil("laser_rafaga", "Pulso de láser", 380.0, 4.0)
	laser.largo_trazo = 14.0
	laser.grosor = 0.5
	laser.burbujas_por_metro = 0.35
	laser.radio_explosion = 12.0
	laser.radio_luz_impacto = 60.0
	laser.duracion_luz_impacto = 0.9
	laser.ruido_en_vuelo = 6.0
	laser.arco_grados = 12.0  # en parábola: cae al suelo si falla
	laser.sonido = load(DIR_SONIDOS + "canon_ligero.tres")
	laser.sonido_disparo = load(DIR_SONIDOS + "canonazo_ligero.tres")
	_guardar(laser, DIR_PROY + "laser_rafaga.tres")
	# El de la torreta mediana: igual, con menos daño.
	var laser_ligero: ProyectilDef = laser.duplicate()
	laser_ligero.nombre = "Pulso de láser ligero"
	laser_ligero.dano = 3.0
	_guardar(laser_ligero, DIR_PROY + "laser_rafaga_ligero.tres")
	var laser_pesado := _proyectil("laser_rafaga_pesado", "Pulso de láser pesado", 380.0, 5.0)
	laser_pesado.largo_trazo = 18.0
	laser_pesado.grosor = 0.8
	laser_pesado.burbujas_por_metro = 0.45
	laser_pesado.radio_explosion = 16.5
	laser_pesado.radio_luz_impacto = 80.0
	laser_pesado.duracion_luz_impacto = 1.1
	laser_pesado.ruido_en_vuelo = 8.0
	laser_pesado.arco_grados = 12.0
	laser_pesado.sonido = load(DIR_SONIDOS + "canon_pesado.tres")
	laser_pesado.sonido_disparo = load(DIR_SONIDOS + "canonazo_pesado.tres")
	_guardar(laser_pesado, DIR_PROY + "laser_rafaga_pesado.tres")
	# Torpedo: igual para todas las facciones. No ilumina su trayectoria.
	var torpedo := _proyectil("torpedo", "Torpedo de la Forja", 60.0, 80.0)
	torpedo.estela_luminosa = false
	torpedo.ruido_en_vuelo = 15.0
	torpedo.grosor = 0.55
	torpedo.burbujas_por_metro = 0.8
	torpedo.radio_explosion = 28.0
	torpedo.radio_luz_impacto = 120.0
	torpedo.duracion_luz_impacto = 2.5
	torpedo.sonido = load(DIR_SONIDOS + "torpedo.tres")
	_guardar(torpedo, DIR_PROY + "torpedo.tres")
	var metralla := _proyectil("metralla_antiprox", "Metralla antiproximidad", 450.0, 4.0)
	metralla.largo_trazo = 3.0
	metralla.grosor = 0.15
	metralla.radio_explosion = 1.2
	metralla.radio_luz_impacto = 8.0
	metralla.duracion_luz_impacto = 0.25
	_guardar(metralla, DIR_PROY + "metralla_antiprox.tres")
	var bola := _proyectil("aliento", "Aliento de Batis", 3000.0, 450.0)
	bola.largo_trazo = 0.0
	bola.radio_explosion = 80.0
	bola.radio_luz_impacto = 260.0
	bola.duracion_luz_impacto = 5.0
	bola.sonido = load(DIR_SONIDOS + "aliento.tres")
	_guardar(bola, DIR_PROY + "aliento.tres")

	# Torretas de ráfagas (daño por ráfaga a corta distancia: 3 / 8 / 15; la doble pesada, 10).
	# La dispersión sale de la puntería a alcance máximo (biblia, armas.md): la
	# mediana acierta el 80 % a un Ascua; la doble y la triple, el 75 % a un Martillo.
	_guardar(_torreta("Torreta mediana de ráfagas", 1, 1, 750.0, 3.0, laser_ligero, 0.28), DIR_ARMAS + "torreta_mediana.tres")
	_guardar(_torreta("Torreta doble de ráfagas", 2, 2, 800.0, 3.5, laser, 0.86), DIR_ARMAS + "torreta_doble.tres")
	_guardar(_torreta("Torreta triple de ráfagas", 3, 3, 850.0, 4.0, laser_pesado, 0.81), DIR_ARMAS + "torreta_triple.tres")
	# La doble pesada es la triple con un cañón menos: cada disparo es idéntico.
	_guardar(_torreta("Torreta doble pesada de ráfagas", 3, 2, 850.0, 4.0, laser_pesado, 0.81), DIR_ARMAS + "torreta_doble_pesada.tres")
	_guardar(_con_inteligente(_torreta("Torreta mediana inteligente", 1, 1, 750.0, 3.0, laser_ligero, 0.28)), DIR_ARMAS + "torreta_mediana_inteligente.tres")
	_guardar(_con_inteligente(_torreta("Torreta doble inteligente", 2, 2, 800.0, 3.5, laser, 0.86)), DIR_ARMAS + "torreta_doble_inteligente.tres")
	_guardar(_con_inteligente(_torreta("Torreta triple inteligente", 3, 3, 850.0, 4.0, laser_pesado, 0.81)), DIR_ARMAS + "torreta_triple_inteligente.tres")
	_guardar(_con_inteligente(_torreta("Torreta doble pesada inteligente", 3, 2, 850.0, 4.0, laser_pesado, 0.81)), DIR_ARMAS + "torreta_doble_pesada_inteligente.tres")

	var tubos := ArmaDef.new()
	tubos.nombre = "Tubo de torpedos"
	tubos.montaje = Tipos.Montaje.TUBO_FIJO
	tubos.anclaje_compatible = Tipos.TipoAnclaje.TUBO_PROA
	tubos.arco_grados = 0.0
	tubos.alcance_max = 500.0
	tubos.cadencia = 3.0 # recarga de 20 s por tubo
	tubos.proyectil = torpedo
	tubos.ruido_disparo = 30.0
	tubos.luz_fogonazo = 0.0
	tubos.dispersion_grados = 0.0
	tubos.lore = "Tubo fijo de proa: hay que orientar toda la nave. El torpedo no se ve; lo capta el sonar."
	_guardar(tubos, DIR_ARMAS + "tubo_torpedos.tres")

	var antiprox := ArmaDef.new()
	antiprox.nombre = "Antiproximidad"
	antiprox.anclaje_compatible = Tipos.TipoAnclaje.ANTIPROX
	antiprox.arco_grados = 180.0
	antiprox.alcance_max = 112.5
	antiprox.cadencia = 240.0
	antiprox.canones = 2
	antiprox.proyectil = metralla
	antiprox.ruido_disparo = 12.0
	antiprox.luz_fogonazo = 12.0  # su fogonazo alumbra ~24 m alrededor de la boca
	antiprox.dispersion_grados = 3.0
	antiprox.prob_derribo_torpedo = 0.3
	antiprox.caida_dano = Comun.curva(1.0, 0.4)
	antiprox.lore = "Dispara sola: torpedos, minas, enjambre y naves a menos de 112 m."
	_guardar(antiprox, DIR_ARMAS + "antiproximidad.tres")

	var aliento := AlientoDef.new()
	aliento.nombre = "Aliento de Batis"
	aliento.tamano = 5
	aliento.grado_gema_minimo = Tipos.GradoGema.GEMA_TITAN
	aliento.alcance_max = 2400.0
	aliento.cadencia = 1.0
	aliento.proyectil = bola
	aliento.ruido_disparo = 300.0
	aliento.luz_fogonazo = 400.0
	aliento.dispersion_grados = 0.0
	aliento.caida_dano = Comun.curva(1.0, 0.4)
	aliento.caida_radio_luz = Comun.curva(1.0, 0.55)
	aliento.caida_duracion_luz = Comun.curva(1.0, 0.6)
	aliento.lore = "Un chorro de lava que no para hasta topar con algo y estalla allí. Vacía el núcleo del Crisol."
	_guardar(aliento, DIR_ARMAS + "aliento_batis.tres")
	print("Armas de la Forja generadas.")
	quit()


func _proyectil(_id: String, nombre: String, velocidad: float, dano: float) -> ProyectilDef:
	var p := ProyectilDef.new()
	p.nombre = nombre
	p.velocidad = velocidad
	p.dano = dano
	return p


## La munición inteligente corrige el tiro en vuelo: la mitad de dispersión, a cambio
## de un 15 % menos de cadencia.
func _con_inteligente(a: ArmaDef) -> ArmaDef:
	a.municion = "Munición inteligente"
	a.dispersion_grados *= 0.5
	a.cadencia *= 0.85
	return a


func _torreta(nombre: String, tamano: int, canones: int, alcance: float, segundos: float, proyectil: ProyectilDef, dispersion: float) -> ArmaDef:
	var a := ArmaDef.new()
	a.nombre = nombre
	a.municion = "Munición normal"
	a.tamano = tamano
	a.arco_grados = 300.0
	a.alcance_max = alcance
	a.cadencia = 60.0 / segundos
	a.canones = canones
	# Una andanada por ciclo, un disparo por cañón, escalonados.
	a.disparos_por_rafaga = 1
	a.segundos_entre_disparos = 0.22
	a.dispersion_grados = dispersion
	a.proyectil = proyectil
	a.ruido_disparo = 30.0 + 10.0 * tamano
	a.luz_fogonazo = 20.0 + 10.0 * tamano
	a.segundos_purga = 15.0
	a.caida_dano = Comun.curva(1.0, 0.4)
	a.caida_radio_luz = Comun.curva(1.0, 0.4)
	a.caida_duracion_luz = Comun.curva(1.0, 0.5)
	a.lore = "Láser de la Forja en andanadas escalonadas. Hierve el agua a su paso y deja un trazo de burbujas que delata al tirador."
	return a


func _guardar(res: Resource, ruta: String) -> void:
	if res is ModuloDef and ASTILLERO.has(ruta.get_file()):
		var datos: Array = ASTILLERO[ruta.get_file()]
		res.nivel = datos[0]
		res.tonelaje_minimo = datos[1]
		res.energia = datos[2]
		res.efecto = datos[3]
	Comun.guardar(res, ruta)
