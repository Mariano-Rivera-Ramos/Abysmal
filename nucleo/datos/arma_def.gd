## Un módulo que dispara. Su efecto cae con la distancia; su fogonazo no.
@tool
class_name ArmaDef
extends ModuloDef

@export_group("Arma")
## Munición que lleva. En los huecos de torreta el astillero deja elegir esto, no
## el cañón, y enseña este nombre en vez del del arma.
@export var municion: String = ""
@export var montaje: Tipos.Montaje = Tipos.Montaje.TORRETA_GIRATORIA
@export_range(0.0, 360.0, 1.0) var arco_grados: float = 180.0
@export_range(1.0, 10000.0, 1.0) var alcance_max: float = 800.0
## Disparos por minuto. En las torretas, andanadas por minuto.
@export_range(0.1, 600.0, 0.1) var cadencia: float = 6.0
@export var proyectil: ProyectilDef
@export_range(0.0, 1000.0, 0.1) var ruido_disparo: float = 40.0
## Luz del fogonazo en el lugar de disparo. Siempre igual de grande.
@export_range(0.0, 1000.0, 0.1) var luz_fogonazo: float = 30.0
@export_group("Andanada")
## Cañones de la torreta (torreta doble = 2). En una andanada salen uno tras otro,
## cada `segundos_entre_disparos`.
@export_range(1, 8) var canones: int = 1
## Disparos de cada cañón en una andanada (la Forja: 1).
@export_range(1, 30) var disparos_por_rafaga: int = 1
## Segundos entre un disparo de la andanada y el siguiente (de un cañón al
## de al lado). 0 = todos a la vez.
@export_range(0.0, 2.0, 0.01) var segundos_entre_disparos: float = 0.15
## Desvío aleatorio de cada disparo, en grados: hasta esto a cada lado y arriba
## o abajo. Los de la Forja salen de la puntería que pide la biblia a su alcance
## máximo (armas.md#puntería); lo comprueba _prueba_punteria.
@export_range(0.0, 10.0, 0.01) var dispersion_grados: float = 0.3
## Parte del alcance en que la torreta revisa si una nave propia corta la
## trayectoria antes de disparar (hasta el blanco si está más cerca).
@export_range(0.0, 1.0, 0.05) var revision_aliados: float = 0.75
@export_group("Purga y defensa")
## Segundos que el arma calla mientras purga su calor (0 = no purga).
@export_range(0.0, 60.0, 0.5) var segundos_purga: float = 0.0
## Antiproximidad: probabilidad de derribar un torpedo que cubre.
@export_range(0.0, 1.0, 0.01) var prob_derribo_torpedo: float = 0.0
## Torpedos: probabilidad de que el blindaje de la zona no cuente.
@export_range(0.0, 1.0, 0.01) var prob_ignorar_blindaje: float = 0.0
@export_group("Roca")
## Metros que baja la roca en el centro del impacto (0 = solo deja la marca).
## Ver biblia/tecnologia/armas.md: la roca se deja morder.
@export_range(0.0, 200.0, 0.5, "suffix:m") var mordida_roca: float = 0.0
## Radio del mordisco en la roca.
@export_range(0.0, 200.0, 0.5, "suffix:m") var radio_mordida: float = 0.0
@export_group("Explosión en área")
## Parte del daño que llega al borde de la explosión (proyectil.radio_explosion).
## 0 = solo daña a la nave en la que pega.
@export_range(0.0, 1.0, 0.01) var dano_en_borde: float = 0.0
## Escarcha con la que un disparo de cerca cubre el casco (1 = blanco del todo). Solo se
## ve, no frena. Solo si daña en área; cae como el daño.
@export_range(0.0, 1.0, 0.01) var escarcha: float = 0.0
## Espoleta de tiempo: el disparo estalla al llegar a la distancia del blanco, toque o no
## algo, y las torretas de la nave tiran juntas para que todo estalle a la vez. Pide
## `dano_en_borde`. Si antes topa con un casco o con la roca, estalla ahí.
@export var espoleta: bool = false
## Error de la espoleta, a cada lado: reparte los estallidos en profundidad.
@export_range(0.0, 0.5, 0.005, "suffix:s") var error_espoleta: float = 0.0
@export_group("Caída con la distancia")
## Eje X: 0 = al lado, 1 = alcance máximo. Eje Y: multiplicador.
@export var caida_dano: Curve
@export var caida_radio_luz: Curve
@export var caida_duracion_luz: Curve


func _init() -> void:
	tipo = Tipos.TipoModulo.ARMA
	anclaje_compatible = Tipos.TipoAnclaje.TORRETA


## Segundos entre el comienzo de una andanada (o disparo) y la siguiente.
func segundos_por_ciclo() -> float:
	return 60.0 / cadencia


## Daño de una andanada completa a corta distancia.
func dano_por_rafaga() -> float:
	return (proyectil.dano if proyectil else 0.0) * disparos_por_andanada()


## Disparos (y explosiones) de una andanada completa: uno por cañón y vuelta.
func disparos_por_andanada() -> int:
	return canones * disparos_por_rafaga


func distancia_normalizada(distancia: float) -> float:
	return clampf(distancia / alcance_max, 0.0, 1.0)


func dano_a_distancia(distancia: float) -> float:
	if proyectil == null or distancia > alcance_max:
		return 0.0
	return proyectil.dano * _muestra(caida_dano, distancia)


## Radio de la explosión de un disparo que pega a `distancia` de la boca.
func radio_explosion_a(distancia: float) -> float:
	if proyectil == null:
		return 0.0
	return proyectil.radio_explosion * _muestra(caida_radio_luz, distancia)


## Daño a `distancia_centro` de una explosión que pegó a `distancia_disparo` de la boca.
func dano_explosion(distancia_disparo: float, distancia_centro: float) -> float:
	return dano_a_distancia(distancia_disparo) * _parte_explosion(distancia_disparo, distancia_centro)


## Escarcha que deja esa misma explosión.
func escarcha_explosion(distancia_disparo: float, distancia_centro: float) -> float:
	return escarcha * _muestra(caida_dano, distancia_disparo) * _parte_explosion(distancia_disparo, distancia_centro)


## De 1 en el centro a `dano_en_borde` en el borde, y 0 fuera.
func _parte_explosion(distancia_disparo: float, distancia_centro: float) -> float:
	var radio := radio_explosion_a(distancia_disparo)
	if radio <= 0.0 or distancia_centro > radio:
		return 0.0
	return lerpf(1.0, dano_en_borde, distancia_centro / radio)


func radio_luz_a_distancia(distancia: float) -> float:
	if proyectil == null:
		return 0.0
	return proyectil.radio_luz_impacto * _muestra(caida_radio_luz, distancia)


func duracion_luz_a_distancia(distancia: float) -> float:
	if proyectil == null:
		return 0.0
	return proyectil.duracion_luz_impacto * _muestra(caida_duracion_luz, distancia)


func _muestra(curva: Curve, distancia: float) -> float:
	if curva == null:
		return 1.0
	return curva.sample(distancia_normalizada(distancia))


## Aceleración hacia abajo del proyectil, en m/s². Sale de su `arco_grados`:
## con esa elevación llega justo al alcance máximo en llano (alcance =
## v² · sen 2θ / g). 0 = viaja en línea recta.
func gravedad() -> float:
	if proyectil == null or proyectil.arco_grados <= 0.0:
		return 0.0
	var v := proyectil.velocidad
	return v * v * sin(deg_to_rad(2.0 * proyectil.arco_grados)) / alcance_max


## Dirección de salida para que el proyectil pase por `hasta` saliendo de
## `desde`: el tiro tenso de la parábola (el ángulo bajo). Sin gravedad, la
## línea recta. Si no llega (más allá del alcance), sale a 45°.
func direccion_tiro(desde: Vector3, hasta: Vector3) -> Vector3:
	var recta := hasta - desde
	var g := gravedad()
	if g <= 0.0 or recta.length() < 0.01:
		return recta.normalized() if recta.length() >= 0.01 else Vector3.FORWARD
	var plano := Vector3(recta.x, 0.0, recta.z)
	var d := plano.length()
	if d < 0.01:
		return recta.normalized()
	var v2 := proyectil.velocidad * proyectil.velocidad
	var disc := v2 * v2 - g * (g * d * d + 2.0 * recta.y * v2)
	var ang := PI * 0.25 if disc < 0.0 else atan((v2 - sqrt(disc)) / (g * d))
	return (plano / d) * cos(ang) + Vector3.UP * sin(ang)


## Segundos que tarda en pasar por `hasta` un disparo que sale de `desde`.
func segundos_de_vuelo(desde: Vector3, hasta: Vector3) -> float:
	var v := proyectil.velocidad
	var dir := direccion_tiro(desde, hasta)
	var horizontal := Vector2(dir.x, dir.z).length() * v
	var plano := Vector2(hasta.x - desde.x, hasta.z - desde.z).length()
	return plano / horizontal if horizontal > 0.001 else desde.distance_to(hasta) / v


## Punto al que apuntar para dar a un blanco que ahora está en `punto` y se
## mueve a `velocidad_blanco` (m/s): donde estará cuando le llegue el disparo
## que sale de `desde`. Cuenta la parábola: el tiempo de vuelo sale de la
## velocidad horizontal del tiro tenso hacia ese punto. Se afina unas vueltas
## (cada una acerca el punto); con un blanco quieto devuelve `punto`.
func punto_adelantado(desde: Vector3, punto: Vector3, velocidad_blanco: Vector3) -> Vector3:
	if proyectil == null or proyectil.velocidad <= 0.0 or velocidad_blanco.length_squared() < 0.01:
		return punto
	var v := proyectil.velocidad
	# Un blanco más rápido que el disparo no se alcanza: el vuelo tiene tope.
	var t_max := alcance_max * 1.5 / v
	var p := punto
	for i in 6:
		p = punto + velocidad_blanco * minf(segundos_de_vuelo(desde, p), t_max)
	return p


func nombre_en_ficha() -> String:
	return municion if municion != "" else nombre
