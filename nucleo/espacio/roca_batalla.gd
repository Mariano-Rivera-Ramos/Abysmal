## La roca del mapa de batalla para el combate y el sonar. Ver
## biblia/tecnologia/armas.md (la roca para los disparos) y
## biblia/juego/sonar-y-vision.md (la roca amortigua el sonido).
##
## Cuenta como roca todo lo que no es navegable: lo que las naves no pueden
## cruzar tampoco lo cruzan los disparos, los torpedos ni las explosiones.
## La visión por dificultad (Couch no tapa, Comandante sí) va aparte, en
## SistemaVision.
##
##   RocaBatalla.mapa = $Mapa/Relieve        # MapaAbismo lo hace solo al entrar
##   var p = RocaBatalla.corte(boca, punto)  # null si la línea está libre
##   if RocaBatalla.libre(a, b): ...
##
## Sin mapa, todo está libre.
class_name RocaBatalla
extends RefCounted

## Mapa de la batalla en curso (el último MapaAbismo que entró en escena).
static var mapa: MapaAbismo
## Metros entre muestras a lo largo de una línea. Conviene que sea como la
## mitad de la resolución del relieve para no saltarse agujas finas.
static var paso := 5.0
## Desde la roca, el sonido avanza a esta fracción de su velocidad.
static var atenuacion_sonar := 0.5
## Si no, el sonido la atraviesa. Lo pone cada escena según
## PerfilDificultad.roca_amortigua_sonar.
static var amortigua_sonar := true


static func hay_mapa() -> bool:
	return is_instance_valid(mapa) and mapa.is_inside_tree()


## ¿Hay roca en este punto?
static func es_roca(p: Vector3) -> bool:
	return hay_mapa() and not mapa.es_navegable(p)


## Metros que un proyectil recorre al salir de la boca antes de que la roca
## cuente: la boca de una nave pegada a la pared puede quedar sobre ella.
const SALIDA_BOCA := 15.0


## Primer punto de roca en el segmento a-b, o null si está libre. Los
## `margen_inicio` primeros metros no cuentan (la boca de una nave pegada a la
## pared) ni tampoco los `margen_fin` últimos (el casco del blanco que roza la
## roca). Con `salir_de_roca`, si `a` ya está en la roca empieza a contar al
## salir de ella (una nave cuyo costado pisa la pared).
static func corte(a: Vector3, b: Vector3, margen_inicio := 0.0, margen_fin := 0.0, paso_m := -1.0, salir_de_roca := true) -> Variant:
	if not hay_mapa():
		return null
	var largo := a.distance_to(b)
	var desde := margen_inicio
	var hasta := largo - margen_fin
	if hasta <= desde:
		return null
	var dir := (b - a) / largo
	var s := maxf(paso_m if paso_m > 0.0 else paso, 0.5)
	var fuera := not salir_de_roca or not es_roca(a + dir * desde)
	var t := desde
	while true:
		var p := a + dir * t
		if es_roca(p):
			if fuera:
				return _afinar(a + dir * maxf(t - s, desde), p)
		else:
			fuera = true
		if t >= hasta:
			break
		t = minf(t + s, hasta)
	return null


## Para proyectiles que avanzan a-b en cada fotograma tras recorrer `recorrido`.
static func corte_proyectil(a: Vector3, b: Vector3, recorrido: float) -> Variant:
	if recorrido + a.distance_to(b) <= SALIDA_BOCA:
		return null
	return corte(a, b, maxf(SALIDA_BOCA - recorrido, 0.0), 0.0, -1.0, false)


## Altura del suelo bajo `p`, o NAN si no hay mapa (o el punto cae fuera).
static func altura_suelo(p: Vector3) -> float:
	if not hay_mapa():
		return NAN
	return mapa.altura_en(p)


## Punto donde un proyectil que cae de `a` a `b` toca el suelo del mapa, o
## null si sigue en el agua. Para los disparos en parábola que fallan.
static func corte_suelo(a: Vector3, b: Vector3) -> Variant:
	var hb := altura_suelo(b)
	if is_nan(hb) or b.y > hb:
		return null
	var ha := altura_suelo(a)
	if is_nan(ha) or a.y <= ha:
		return b
	# Afinar entre el punto en el agua y el que ya está bajo el suelo.
	var arriba := a
	var abajo := b
	for i in 5:
		var m := arriba.lerp(abajo, 0.5)
		var hm := altura_suelo(m)
		if not is_nan(hm) and m.y <= hm:
			abajo = m
		else:
			arriba = m
	var punto := arriba.lerp(abajo, 0.5)
	var h := altura_suelo(punto)
	if not is_nan(h):
		punto.y = h
	return punto


## Un impacto muerde la roca del mapa (si el arma muerde y hay mapa).
static func morder(punto: Vector3, arma: ArmaDef) -> bool:
	if not hay_mapa() or arma == null or arma.mordida_roca <= 0.0:
		return false
	return mapa.morder(punto, arma.radio_mordida, arma.mordida_roca)


## ¿Línea libre de roca entre a y b?
static func libre(a: Vector3, b: Vector3, margen_inicio := 0.0, margen_fin := 0.0, paso_m := -1.0) -> bool:
	return corte(a, b, margen_inicio, margen_fin, paso_m) == null


## Distancia de escucha equivalente: desde la roca el sonido avanza más despacio
## (atenuacion_sonar), así que lo que queda detrás cuenta como más lejos.
static func distancia_sonar(desde: Vector3, hasta: Vector3, alcance: float) -> float:
	var d := desde.distance_to(hasta)
	if not amortigua_sonar or d > alcance:
		return d
	var s := metros_hasta_roca(desde, hasta)
	return d if s == INF else s + (d - s) / atenuacion_sonar


## ¿Hay roca entre quien escucha y lo que suena?
static func tapa_sonar(desde: Vector3, hasta: Vector3) -> bool:
	return metros_hasta_roca(desde, hasta) != INF


## Metros desde `desde` hasta la primera roca en el camino a `hasta`, o INF. Si
## `desde` ya está en la roca, cuenta la siguiente. Más rápida que `corte` y menos
## fina: salta de golpe el agua que el mapa sabe libre.
static func metros_hasta_roca(desde: Vector3, hasta: Vector3) -> float:
	if not hay_mapa():
		return INF
	var largo := desde.distance_to(hasta)
	var dir := desde.direction_to(hasta)
	var fuera := false
	var t := 0.0
	while true:
		var p := desde + dir * t
		if not mapa.es_navegable(p):
			if fuera:
				return t
		else:
			fuera = true
		if t >= largo:
			return INF
		t = minf(t + maxf(paso * 2.0, mapa.agua_libre(p)), largo)
	return INF


## Busca con más precisión el borde de la roca entre un punto libre y uno de roca.
static func _afinar(libre_p: Vector3, roca_p: Vector3) -> Vector3:
	for i in 4:
		var m := libre_p.lerp(roca_p, 0.5)
		if es_roca(m):
			roca_p = m
		else:
			libre_p = m
	return roca_p
