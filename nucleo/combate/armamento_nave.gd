## Las armas de una nave en escena. Lee el diseño (qué arma va en cada
## anclaje) y el modelo (dónde están los anclajes y las piezas mov_), y se
## encarga de apuntar, disparar, recargar, purgar y de la superarma de proa
## (Aliento de Batis o Apagavelas).
##
##   var arm := ArmamentoNave.montar(nave, diseno, bando)
##   arm.objetivo = otra_nave
##   arm.fuego_libre = true        # las torretas disparan solas
##   arm.lanzar_torpedos()         # tubos fijos: hay que orientar la nave
##   arm.cargar_aliento(punto)     # 15 s de carga, rayo, explosión, apagón
class_name ArmamentoNave
extends Node

## blanco recibe `dano` de `arma` disparada a `distancia` metros.
signal impacto(blanco: Node3D, dano: float, distancia: float, arma: String)
## Se quedó sin casco y empieza a caer (Hundimiento).
signal hundida(nave: Node3D)
## Una torreta o un tubo acaba de disparar contra `blanco` (acierte o no).
signal dispara(blanco: Node3D)
## La han atacado: ha recibido daño, del arma que sea, o la han dejado sin energía.
signal herida(nave: Node3D)

const GRUPO := &"naves_combate"
const META := &"abysmal_armamento"
## Colocarse en ángulo: grados entre un rumbo que se prueba y el siguiente.
const PASO_RUMBO := 5.0
## Escarcha del flak que se quita sola cada segundo.
const DESHIELO := 0.03
## Segundos entre un torpedo de la salva y el siguiente.
const ENTRE_TORPEDOS := 0.35
## Segundos que las torretas con espoleta ya listas esperan a que otra acabe de apuntar.
const ESPERA_BATERIA := 1.0
## Al volver la energía las gemas parpadean estos segundos antes de quedarse fijas.
const T_REENCENDIDO := 0.8

enum EstadoAliento { SIN_ALIENTO, LISTO, CARGANDO, APAGON, ESPERA }

var nave: Node3D
var diseno: DisenoNave
var afinacion: Afinacion
var bando := 0
## Nave a la que apuntan las torretas y hacia la que se orienta.
var objetivo: Node3D
## Las torretas disparan solas al objetivo si está a tiro.
var fuego_libre := false
## Disparan aunque haya roca en medio (orden a mano: llamar la atención, alumbrar).
var forzar_fuego := false
## Gira la nave hacia el objetivo a su velocidad de giro.
var orientar := false
var giro_grados_s := 30.0
## Tiene torretas a proa y a popa: parada y disparando, se coloca en ángulo
## para que tiren todas (rumbo_de_tiro).
var se_angula := false
## En vez de en ángulo, de proa al blanco para soltar los torpedos (lo pone la IA).
var proa_para_torpedos := false
## Caja del casco en coordenadas de la nave (sirve de blanco).
var caja := AABB()
var forma: FormaCasco
## Daño que se ha llevado el casco, ya sin lo que quitó el blindaje. Ponerlo a
## cero la repara entera.
var dano_recibido := 0.0
## Mejoras de los módulos del diseño (ModuloDef, grupo Efecto en batalla).
var mult_casco := 1.0
var mult_escucha := 1.0
## Escarcha del flak sobre el casco, de 0 a 1. Solo se ve.
var escarcha := 0.0
var _escarcha_pintada := 0.0
var _mallas_casco: Array[MeshInstance3D] = []
## Ya no pelea: está cayendo o es un pecio.
var esta_hundida := false
## Torpedos enemigos que su antiproximidad ha derribado.
var torpedos_derribados := 0
## Disparos de torreta hechos (cada cañón cuenta uno), para medir la puntería.
var disparos_hechos := 0
## Desde el último disparo de cualquier arma: el sonar enemigo lo capta (Percepcion.se_delata).
var segundos_sin_disparar := INF
var estado_aliento := EstadoAliento.SIN_ALIENTO

var torretas: Array[TorretaNave] = []
var tubos: Array[MontajeArma] = []
var antiprox: Array[AntiproximidadNave] = []
## La superarma, o null si no lleva.
var _aliento: SuperarmaNave
## Segundos que le quedan sin energía por una Apagavelas.
var _t_apagada := 0.0
## Segundos que faltan para poder lanzar otra bengala (la lanza la escena).
var espera_bengala := 0.0
## Mientras carga, la proa busca el punto de la superarma y no al objetivo.
var _proa_al_punto := false
## Los faroles de luz de la nave, que cambian con la carga y el apagón.
var gemas: Array[MeshInstance3D] = []
var _purgas: Array[Node3D] = []
var _torpedos_al_apuntar := false
## Segundos que le quedan a la salva de torpedos por salir: la proa no se mueve.
var _t_salva := 0.0
## Hay torretas con espoleta listas que esperan a las demás.
var bateria_espera := false
## Lo que llevan esperando a que otra apunte.
var _t_bateria := 0.0
## Al acabar la salva deja de mirar de proa al blanco.
var _soltar_proa := false
const ESTADOS := {
	"apagada": preload("res://datos/estados_gema/apagada.tres"),
	"funcionando": preload("res://datos/estados_gema/funcionando.tres"),
}


## Pone a una nave las armas de su diseño.
static func montar(nave_: Node3D, diseno_: DisenoNave, bando_: int, afinacion_: Afinacion = null) -> ArmamentoNave:
	EfectosArmas.preparar()
	var a := ArmamentoNave.new()
	a.name = "Armamento"
	a.nave = nave_
	a.diseno = diseno_
	a.bando = bando_
	a.afinacion = afinacion_ if afinacion_ else diseno_.afinacion
	nave_.add_child(a)
	a._preparar()
	return a


## El armamento de una nave, o null si no lleva.
static func de(n: Node) -> ArmamentoNave:
	return n.get_meta(META) if n != null and n.has_meta(META) else null


## ¿Sigue existiendo y peleando? Sin tipo: puede llegar una nave ya borrada.
static func viva(n) -> bool:
	if not is_instance_valid(n) or n.is_queued_for_deletion():
		return false
	var a := de(n)
	return a == null or not a.esta_hundida


## La primera nave cuyo casco corta el segmento a-b, sin contar `excluir`
## ni, sin fuego amigo, las del mismo bando. {} si no corta ninguna. `cuenta`
## (nave -> bool), si se da, salta las naves para las que da false.
static func choque_segmento(arbol: SceneTree, a: Vector3, b: Vector3, excluir: Node3D, bando_: int, margen := 0.0, cuenta := Callable()) -> Dictionary:
	var mejor := {}
	var mejor_d := INF
	# Solo las naves de las celdas que cruza el disparo (rejilla de vecinos).
	for n in RejillaEspacial.en_segmento(a, b, margen, RejillaEspacial.Capa.NAVE):
		if n == excluir:
			continue
		var arm := de(n)
		if arm == null or (arm.bando == bando_ and not ReglasPartida.actual.fuego_amigo):
			continue
		if cuenta.is_valid() and not cuenta.call(n):
			continue
		var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
		var corte = arm.caja.grow(margen).intersects_segment(inv * a, inv * b)
		if corte == null:
			continue
		var punto: Vector3 = (n as Node3D).global_transform * (corte as Vector3)
		var d := a.distance_to(punto)
		if d < mejor_d:
			mejor_d = d
			mejor = {"nave": n, "punto": punto, "normal": (a - b).normalized()}
	if not mejor.is_empty():
		# La caja decide si pega; la malla, dónde: el efecto va sobre el casco
		# de verdad y no en el aire delante de la proa.
		var sup := de(mejor.nave).forma.superficie(mejor.punto, b - a)
		if not sup.is_empty():
			mejor.punto = sup.punto
			mejor.normal = sup.normal
	return mejor


func _preparar() -> void:
	nave.add_to_group(GRUPO)
	nave.set_meta(META, self)
	mult_casco = diseno.mejora(&"mult_casco")
	mult_escucha = diseno.mejora(&"mult_escucha")
	forma = FormaCasco.new(nave, diseno.casco)
	caja = forma.caja
	RejillaEspacial.entrar(nave, RejillaEspacial.Capa.NAVE, radio_en_planta())
	gemas = AplicadorGemas.buscar_gemas(nave)
	for n in CascoDef._todos_los_nodos(nave):
		if n.name.begins_with("anc_purga"):
			_purgas.append(n)
	for asig in diseno.asignaciones:
		if not asig.modulo is ArmaDef:
			continue
		var arma: ArmaDef = asig.modulo
		var anc := nave.find_child(asig.anclaje_id, true, false) as Node3D
		if anc == null:
			push_warning("%s: falta el anclaje %s en el modelo" % [diseno.nombre, asig.anclaje_id])
			continue
		var def_anc := diseno.casco.buscar_anclaje(asig.anclaje_id) if diseno.casco else null
		var arco := def_anc.arco_grados if def_anc else arma.arco_grados
		var pieza := nave.find_child(asig.anclaje_id.replace("anc_", "mov_"), true, false) as Node3D
		if arma is AlientoDef:
			_aliento = SuperarmaNave.new(self, arma, anc, pieza, arco)
			estado_aliento = EstadoAliento.LISTO
		elif arma.montaje == Tipos.Montaje.TUBO_FIJO:
			tubos.append(MontajeArma.new(self, arma, anc, pieza, arco))
		elif arma.anclaje_compatible == Tipos.TipoAnclaje.ANTIPROX:
			antiprox.append(AntiproximidadNave.new(self, arma, anc, pieza, arco))
		else:
			# Las de espoleta cargan a la vez, para tirar juntas desde la primera.
			var primera := torretas.filter(func(t: TorretaNave) -> bool: return arma.espoleta and t.arma.espoleta)
			var t := TorretaNave.new(self, arma, anc, pieza, arco)
			t.espera = randf() * arma.segundos_por_ciclo() if primera.is_empty() else primera[0].espera
			torretas.append(t)
	for t in torretas:
		for otra in torretas:
			if t.frente().dot(otra.frente()) < 0.0:
				se_angula = true
	luces_normales()


## Radio en XZ, desde el origen de la nave, que abarca toda su caja.
func radio_en_planta() -> float:
	return FormaCasco.radio_de_caja(caja)


func centro_global() -> Vector3:
	return nave.global_transform * caja.get_center()


## Un punto al azar del casco, para repartir los impactos.
func punto_en_casco() -> Vector3:
	var p := caja.position + caja.size * Vector3(randf_range(0.2, 0.8), randf_range(0.3, 0.8), randf_range(0.15, 0.85))
	return nave.global_transform * p


## El punto del agua a `metros` de la caja del casco, viniendo de `desde` hacia `punto`.
func delante_del_casco(punto: Vector3, desde: Vector3, metros: float) -> Vector3:
	var inv := nave.global_transform.affine_inverse()
	var corte = caja.intersects_segment(inv * desde, inv * punto)
	if corte == null:
		return punto
	return nave.global_transform * (corte as Vector3) + punto.direction_to(desde) * metros


func color() -> Color:
	return afinacion.color_emision if afinacion else Color(1.0, 0.3, 0.1)


## A oscuras: ni armas, ni motor, ni sonar. Por su propio Aliento o por una
## Apagavelas enemiga.
func sin_energia() -> bool:
	return _t_apagada > 0.0 or estado_aliento == EstadoAliento.APAGON


func segundos_sin_energia() -> float:
	return maxf(_t_apagada, segundos_aliento() if estado_aliento == EstadoAliento.APAGON else 0.0)


## Una Apagavelas la deja `segundos` sin energía. Pierde la carga del Aliento que
## tuviera a medias; no recibe daño. Dos pulsos no se suman: vale el más largo.
func apagar(segundos: float) -> void:
	if esta_hundida or segundos <= 0.0:
		return
	cancelar_aliento()
	_t_apagada = maxf(_t_apagada, segundos)
	apagar_todo(0.0)
	herida.emit(nave)


func _proceso_apagada(delta: float) -> void:
	if _t_apagada <= 0.0:
		return
	_t_apagada -= delta
	if sin_energia():
		if _t_apagada < T_REENCENDIDO and estado_aliento != EstadoAliento.APAGON:
			var brillo := BrasaBengala.parpadeo(_t_apagada, float(get_instance_id() % 100)) * (1.0 - _t_apagada / T_REENCENDIDO)
			for g in gemas:
				g.set_instance_shader_parameter("intensidad", ESTADOS.funcionando.intensidad_emision * brillo)
	else:
		luces_normales()


# --- Cada fotograma ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if objetivo != null and not viva(objetivo):
		objetivo = null
		orientar = orientar and _proa_al_punto
		_torpedos_al_apuntar = false
	if _t_salva > 0.0:
		_t_salva -= delta
		if _t_salva <= 0.0 and _soltar_proa:
			dejar_de_apuntar_proa()
	segundos_sin_disparar += delta
	# Una vez por nave y no en cada torreta.
	var a_oscuras := sin_energia()
	if orientar and (objetivo or _proa_al_punto) and not a_oscuras:
		_girar_nave(delta)
	for t in torretas:
		t.paso(delta, a_oscuras)
	_tirar_en_bateria(delta)
	for t in tubos:
		t.espera = maxf(t.espera - delta, 0.0)
	espera_bengala = maxf(espera_bengala - delta, 0.0)
	if _torpedos_al_apuntar and objetivo and absf(angulo_a_objetivo()) < 2.0:
		_torpedos_al_apuntar = false
		_soltar_proa = lanzar_torpedos() > 0
	for a in antiprox:
		a.paso(delta, a_oscuras)
	if _aliento:
		_aliento.paso(delta)
	if escarcha > 0.0 or _escarcha_pintada > 0.0:
		_deshelar(delta)
	_proceso_apagada(delta)


func _girar_nave(delta: float) -> void:
	var ang := angulo_a_objetivo()
	var paso := giro_grados_s * delta
	nave.rotate_y(deg_to_rad(clampf(ang, -paso, paso)))


## Ya disparó lo que iba por la proa: si puede colocarse en ángulo, deja de
## mirar de frente. Sin motor (polígono de tiro) nadie la giraría: sigue igual.
func dejar_de_apuntar_proa() -> void:
	_soltar_proa = false
	if _proa_al_punto or (se_angula and MotorNave.de(nave)):
		orientar = false
	_proa_al_punto = false


## Rumbo (como rotation.y) con el que todas las torretas tienen el objetivo en
## su arco: el más parecido a `ordenado`, y entre los dos costados, mejor el que
## ya enseña (así no cambia de lado a cada momento). NAN si no le toca colocarse:
## no tiene torretas a proa y a popa, no dispara, no llega o apunta con la proa.
func rumbo_de_tiro(ordenado: float) -> float:
	if not se_angula or not fuego_libre or orientar or objetivo == null or not viva(objetivo):
		return NAN
	if sin_energia() or estado_aliento == EstadoAliento.CARGANDO:
		return NAN
	if _t_salva > 0.0:
		return nave.rotation.y
	var blanco := centro_global_de(objetivo)
	if MotorNave.distancia_plana(nave.global_position, blanco) > alcance_principal():
		return NAN
	if proa_para_torpedos:
		return MotorNave.rumbo_de(_punto_proa() - nave.global_position)
	var mejor := NAN
	var mejor_coste := INF
	var desvio := 0.0
	while desvio <= 180.0 and desvio < mejor_coste:
		for lado in [1.0, -1.0]:
			var r := wrapf(ordenado + deg_to_rad(desvio) * lado, -PI, PI)
			var coste := desvio + 0.25 * absf(rad_to_deg(wrapf(r - nave.rotation.y, -PI, PI)))
			if coste < mejor_coste and _todas_en_arco(r, blanco):
				mejor = r
				mejor_coste = coste
		desvio += PASO_RUMBO
	return mejor


## ¿Tendrían todas las torretas `blanco` en su arco si la nave mirara a `rumbo`?
func _todas_en_arco(rumbo: float, blanco: Vector3) -> bool:
	return torretas.all(func(t: TorretaNave) -> bool: return t.en_arco_a_rumbo(rumbo, blanco))


## Grados que le faltan a la proa para mirar al objetivo, o al punto elegido para
## el Aliento (+ a babor).
func angulo_a_objetivo() -> float:
	if objetivo == null and not _proa_al_punto:
		return 0.0
	var proa := -nave.global_basis.z
	var hacia := _punto_proa() - nave.global_position
	proa.y = 0.0
	hacia.y = 0.0
	return rad_to_deg(proa.signed_angle_to(hacia, Vector3.UP))


static func centro_global_de(n: Node3D) -> Vector3:
	var arm := de(n)
	return arm.centro_global() if arm else n.global_position


## Velocidad (m/s) de una nave o de un torpedo, para adelantar el tiro.
## Lo que no se mueve por sí mismo devuelve cero.
static func velocidad_de(n: Node3D) -> Vector3:
	if n == null or not ReglasPartida.actual.anticipar:
		return Vector3.ZERO
	var m := MotorNave.de(n)
	if m:
		return m.proa() * m.velocidad
	if n.has_method("velocidad"):
		return n.velocidad()
	return Vector3.ZERO


## Adonde mira la proa: el objetivo, adelantado lo que avanza mientras llega
## un torpedo (sale recto por la proa y no se guía).
func _punto_proa() -> Vector3:
	if _proa_al_punto:
		return _aliento.punto
	var c := centro_global_de(objetivo)
	if tubos.is_empty():
		return c
	return tubos[0].arma.punto_adelantado(nave.global_position, c, velocidad_de(objetivo))


# --- Torretas: una andanada escalonada por ciclo --------------------------------

## Las torretas con espoleta tiran cuando están listas todas las que tienen el blanco a
## tiro. A la que recarga se la espera siempre: tirar sin ella las dejaría desfasadas. La
## que está más cerca del blanco sale después, y todo estalla a la vez.
func _tirar_en_bateria(delta: float) -> void:
	var ultimo := -1.0
	var recarga := false
	var apunta := false
	for t in torretas:
		if t.bateria == TorretaNave.Bateria.LISTA:
			ultimo = maxf(ultimo, t.vuelo)
		elif t.bateria == TorretaNave.Bateria.PREPARANDO:
			if t.espera > 0.0 or t.pendientes > 0:
				recarga = true
			else:
				apunta = true
	bateria_espera = ultimo >= 0.0 and (recarga or (apunta and _t_bateria < ESPERA_BATERIA))
	if bateria_espera and not recarga:
		_t_bateria += delta
	elif not bateria_espera:
		_t_bateria = 0.0
	if bateria_espera or ultimo < 0.0:
		return
	for t in torretas:
		if t.bateria == TorretaNave.Bateria.LISTA:
			t.empezar_andanada(ultimo - t.vuelo)


## Tramos en que se parte el arco ideal para buscar naves propias.
const TRAMOS_TRAYECTORIA := 6
## Metros de holgura alrededor de cada casco propio, además del desvío.
const HOLGURA_ALIADO := 2.0


## La primera nave propia que corta la trayectoria ideal (sin desvío) de un
## disparo de `arma` de `desde` a `hasta`, o null. Sigue el arco de verdad: a
## media distancia el disparo pasa por encima de los aliados. Revisa hasta el
## blanco o hasta `revision_aliados` del alcance (3/4 por defecto), lo que
## llegue antes, y el margen crece con
## el desvío del arma a cada distancia. Ver biblia/tecnologia/armas.md.
func aliado_en_trayectoria(arma: ArmaDef, desde: Vector3, hasta: Vector3) -> Node3D:
	var recta := hasta - desde
	var plano := Vector2(recta.x, recta.z).length()
	var largo := minf(plano, arma.alcance_max * arma.revision_aliados)
	if largo < 1.0:
		return null
	var dir := arma.direccion_tiro(desde, hasta)
	var g := arma.gravedad()
	var v := arma.proyectil.velocidad if arma.proyectil else 1.0
	var horizontal := maxf(Vector2(dir.x, dir.z).length() * v, 0.001)
	var t_fin := largo / horizontal
	var abre := tan(deg_to_rad(arma.dispersion_grados))
	var a := desde
	for i in TRAMOS_TRAYECTORIA:
		var t := t_fin * float(i + 1) / TRAMOS_TRAYECTORIA
		var b := desde + dir * v * t + Vector3.DOWN * (0.5 * g * t * t)
		var margen := desde.distance_to(b) * abre + HOLGURA_ALIADO
		for n in RejillaEspacial.en_segmento(a, b, margen, RejillaEspacial.Capa.NAVE):
			if n == nave or n == objetivo:
				continue
			var arm := de(n)
			if arm == null or arm.bando != bando:
				continue
			var inv: Transform3D = (n as Node3D).global_transform.affine_inverse()
			if arm.caja.grow(margen).intersects_segment(inv * a, inv * b) != null:
				return n
		a = b
	return null


## Alcance de su torreta de más alcance (0 si no tiene torretas).
func alcance_principal() -> float:
	var mejor := 0.0
	for t in torretas:
		mejor = maxf(mejor, t.arma.alcance_max)
	return mejor


## ¿Línea libre de roca desde esta nave hasta `otra`? Para elegir blancos.
func linea_libre_a(otra: Node3D) -> bool:
	var arm_obj := de(otra)
	var r := arm_obj.radio_en_planta() if arm_obj else 5.0
	return RocaBatalla.libre(centro_global(), centro_global_de(otra), radio_en_planta(), r)


func disparo(arma: ArmaDef, boca: Vector3, dir: Vector3, solo_visual: bool) -> DisparoArma:
	var d := DisparoArma.new()
	d.arma = arma
	d.direccion = dir
	d.color = color()
	d.bando = bando
	d.tirador = nave
	d.solo_visual = solo_visual
	mundo().add_child(d)
	d.global_position = boca
	if not solo_visual:
		d.impacto.connect(_al_impactar.bind(arma))
		if arma.dano_en_borde > 0.0:
			d.contra_roca.connect(danar_area.bind(arma))
			d.a_tiempo.connect(danar_area.bind(arma))
	return d


func _al_impactar(blanco: Node3D, punto: Vector3, distancia: float, arma: ArmaDef) -> void:
	# A un blanco a tiro se le puede dar en la punta lejana, unos metros más allá
	# del alcance: cuenta como el alcance máximo, no como cero.
	_herir(blanco, arma.dano_a_distancia(minf(distancia, arma.alcance_max)), distancia, arma.nombre, punto)
	if arma.dano_en_borde > 0.0:
		danar_area(punto, distancia, arma, blanco)


## Una explosión en `punto`, a `distancia` metros de la boca, daña a las naves que
## alcanza y las cubre de escarcha. A `ya_herida`, la del golpe directo, solo lo segundo.
func danar_area(punto: Vector3, distancia: float, arma: ArmaDef, ya_herida: Node3D = null) -> void:
	var d_tiro := minf(distancia, arma.alcance_max)
	for n in RejillaEspacial.cerca(punto, arma.radio_explosion_a(d_tiro), RejillaEspacial.Capa.NAVE):
		var arm := de(n)
		if arm == null or (arm.bando == bando and not ReglasPartida.actual.fuego_amigo):
			continue
		var local: Vector3 = (n as Node3D).global_transform.affine_inverse() * punto
		var cercano := local.clamp(arm.caja.position, arm.caja.end)
		# La roca entre la explosión y la nave la protege.
		if not RocaBatalla.libre(punto, (n as Node3D).global_transform * cercano, 10.0, 0.0):
			continue
		var al_casco := local.distance_to(cercano)
		arm.escarcha = minf(arm.escarcha + arma.escarcha_explosion(d_tiro, al_casco), 1.0)
		var dano := arma.dano_explosion(d_tiro, al_casco)
		if dano > 0.0 and n != ya_herida:
			_herir(n, dano, distancia, arma.nombre, punto, true)


## `punto` (en el mundo) es donde pega; con `area`, el centro de la explosión.
## Si `perfora`, el blindaje no cuenta.
func _herir(blanco: Node3D, dano: float, distancia: float, nombre: String, punto: Vector3, area := false, perfora := false) -> void:
	var arm := de(blanco)
	if arm:
		arm.recibir_dano(dano, 0.0 if perfora else arm.blindaje_en(punto, area))
	impacto.emit(blanco, dano, distancia, nombre)


## Vida de la nave: la de su casco más los refuerzos (biblia: naves.md#casco).
func casco_max() -> float:
	return diseno.casco.vida() * mult_casco if diseno and diseno.casco else INF


## Parte del daño al casco (0 a 1) que quita el blindaje de la zona golpeada.
## Se busca una vez por impacto (_herir). Biblia:
## naves.md#zonas-del-casco.
func blindaje_en(punto: Vector3, area := false) -> float:
	if not ReglasPartida.actual.blindaje_por_zonas or esta_hundida or diseno == null or diseno.casco == null:
		return 0.0
	return diseno.casco.blindaje_de_zona(forma.zona_en(punto, area)) / 100.0


## Resta daño al casco; `blindaje` (0 a 1) es la parte que no pasa. Sin casco,
## se hunde.
func recibir_dano(dano: float, blindaje := 0.0) -> void:
	if esta_hundida:
		return
	dano_recibido += dano * (1.0 - blindaje)
	herida.emit(nave)
	# Con margen: las sumas dejan restos de redondeo.
	if ReglasPartida.actual.naves_hundibles and dano_recibido >= casco_max() - 0.001:
		Hundimiento.hundir(self)


func _deshelar(delta: float) -> void:
	escarcha = maxf(escarcha - DESHIELO * delta, 0.0)
	if absf(escarcha - _escarcha_pintada) < 0.02 and escarcha > 0.0:
		return
	_escarcha_pintada = escarcha
	if _mallas_casco.is_empty():
		for m: MeshInstance3D in nave.find_children("*", "MeshInstance3D", true, false):
			if not m.has_meta(Tipos.META_ZONA) and not m in gemas:
				_mallas_casco.append(m)
	for m in _mallas_casco:
		m.set_instance_shader_parameter(&"escarcha", escarcha)


## Calla las armas para siempre y quita la forma del casco (Hundimiento).
func dejar_de_combatir() -> void:
	esta_hundida = true
	objetivo = null
	fuego_libre = false
	orientar = false
	_torpedos_al_apuntar = false
	if _aliento:
		_aliento.quitar_carga(true)
	set_physics_process(false)
	forma.quitar()


## Manda calor fuera: la torreta calla `segundos_purga` y su chimenea suelta
## una columna de burbujas.
func purgar() -> void:
	for t in torretas:
		if t.arma.segundos_purga <= 0.0 or t.purga > 0.0:
			continue
		t.purga = t.arma.segundos_purga
		t.pendientes = 0
		var chimenea := _purga_cercana(t.anc.global_position)
		if chimenea:
			_columna_purga(chimenea, t.arma.segundos_purga)


func _purga_cercana(pos: Vector3) -> Node3D:
	var mejor: Node3D = null
	for p in _purgas:
		if mejor == null or p.global_position.distance_to(pos) < mejor.global_position.distance_to(pos):
			mejor = p
	return mejor


func _columna_purga(chimenea: Node3D, segundos: float) -> void:
	var escala := clampf(caja.size.z / 60.0, 0.3, 3.0)
	var vida := 6.0
	var b := EfectosArmas.burbujas(int(260 * vida / 3.0), vida, 0.9 * escala, Color(0.9, 0.3, 0.08))
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = 0.6 * escala
	b.direction = Vector3.UP
	b.spread = 12.0
	b.initial_velocity_min = 6.0 * escala
	b.initial_velocity_max = 12.0 * escala
	b.gravity = Vector3(0.0, 3.0 * escala, 0.0)
	b.damping_min = 0.5
	b.damping_max = 1.5
	chimenea.add_child(b)
	b.emitting = true
	get_tree().create_timer(segundos, false).timeout.connect(func(): if is_instance_valid(b): EfectosArmas.soltar_y_borrar(b, vida + 0.2))


# --- Torpedos ----------------------------------------------------------------

## Dispara los tubos cargados, recto por la proa.
func lanzar_torpedos() -> int:
	if sin_energia():
		return 0
	var n := 0
	for t in tubos:
		if t.espera > 0.0:
			continue
		t.espera = t.arma.segundos_por_ciclo()
		# false, como en todo el combate: en pausa el temporizador también se para.
		get_tree().create_timer(ENTRE_TORPEDOS * n, false).timeout.connect(_lanzar_torpedo.bind(t))
		n += 1
	if n > 0:
		_t_salva = ENTRE_TORPEDOS * n
	return n


## Gira hacia el objetivo y lanza en cuanto la proa lo mira.
func lanzar_torpedos_al_apuntar() -> void:
	orientar = true
	_torpedos_al_apuntar = true
	_soltar_proa = false


## Deja de girar para lanzar, si aún no había lanzado.
func cancelar_torpedos_al_apuntar() -> void:
	if _torpedos_al_apuntar:
		_torpedos_al_apuntar = false
		orientar = false


func _lanzar_torpedo(t: MontajeArma) -> void:
	if esta_hundida:
		return
	if sin_energia():
		# La salva se corta: este sigue en su tubo.
		t.espera = 0.0
		return
	if viva(objetivo):
		dispara.emit(objetivo)
	segundos_sin_disparar = 0.0
	var tor := Torpedo.new()
	tor.arma = t.arma
	var proa := -nave.global_basis.z
	proa.y = 0.0
	tor.direccion = proa.normalized()
	tor.color = color()
	tor.bando = bando
	tor.tirador = nave
	mundo().add_child(tor)
	tor.global_position = t.anc.global_position
	tor.impacto.connect(func(blanco, p, d): _herir(blanco, t.arma.dano_a_distancia(d), d, t.arma.nombre, p, false, randf() < t.arma.prob_ignorar_blindaje))
	# Bocanada de burbujas frías al salir del tubo.
	var b := EfectosArmas.burbujas(40, 2.5, t.arma.proyectil.grosor * 1.2)
	b.one_shot = true
	b.explosiveness = 0.9
	b.spread = 60.0
	mundo().add_child(b)
	b.global_position = t.anc.global_position
	b.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(b.queue_free)


func torpedos_listos() -> int:
	return tubos.filter(func(t): return t.espera <= 0.0).size()


# --- Antiproximidad -----------------------------------------------------------

## Torpedos alrededor de la nave, buscados una sola vez por paso de física y
## repartidos entre todas sus antiproximidades. Sin torpedos en el mapa no se
## busca nada.
var _torpedos_paso := -1
var _torpedos_vistos: Array[Node3D] = []


func torpedos_cerca() -> Array[Node3D]:
	var f := Engine.get_physics_frames()
	if f != _torpedos_paso:
		_torpedos_paso = f
		_torpedos_vistos.clear()
		if RejillaEspacial.cantidad(RejillaEspacial.Capa.TORPEDO) > 0:
			var alcance := 0.0
			for a in antiprox:
				alcance = maxf(alcance, a.arma.alcance_max)
			_torpedos_vistos = RejillaEspacial.cerca(nave.global_position, alcance + radio_en_planta(), RejillaEspacial.Capa.TORPEDO)
	return _torpedos_vistos


# --- Superarma de proa: Aliento de Batis o Apagavelas ---------------------------

## El nombre de su superarma para los botones ("" si no lleva).
func nombre_superarma() -> String:
	return "" if _aliento == null else _aliento.arma.nombre_corto


## Su superarma (null si no lleva) y dónde está ahora la boca.
func superarma() -> AlientoDef:
	return null if _aliento == null else _aliento.arma


func boca_superarma() -> Vector3:
	return _aliento.anc.global_position


## ¿Puede empezar a cargar ahora?
func aliento_listo() -> bool:
	return estado_aliento == EstadoAliento.LISTO and not sin_energia()


## Empieza a cargar contra `punto`. El disparo irá recto por la proa hasta topar con
## algo, esté antes o después de `punto`. Con `girar`, la proa busca `punto` mientras
## carga; sin él, la gira quien llama (`orientar`, hacia el objetivo).
func cargar_aliento(punto: Vector3, girar := false) -> bool:
	if not aliento_listo():
		return false
	_proa_al_punto = girar
	orientar = orientar or girar
	_aliento.cargar(punto)
	return true


func cancelar_aliento() -> void:
	if estado_aliento != EstadoAliento.CARGANDO:
		return
	estado_aliento = EstadoAliento.LISTO
	_aliento.quitar_carga()
	dejar_de_apuntar_proa()
	luces_normales()


## Segundos que faltan del paso actual de la superarma (carga, apagón o espera).
func segundos_aliento() -> float:
	return _aliento.segundos() if _aliento else 0.0


func punto_objetivo_aliento() -> Vector3:
	return _aliento.punto if _aliento else Vector3.ZERO


## Solo para pruebas: deja el Aliento y los tubos listos.
func reiniciar_esperas() -> void:
	if estado_aliento == EstadoAliento.ESPERA:
		estado_aliento = EstadoAliento.LISTO
	for t in tubos:
		t.espera = 0.0
	for t in torretas:
		t.purga = 0.0
	espera_bengala = 0.0


## Apagón: el núcleo queda vacío. Todo a oscuras menos el metal
## caliente de las chimeneas.
## `brasas`: lo que brilla el metal caliente; tras su propio Aliento sigue al rojo.
func apagar_todo(brasas := 1.5) -> void:
	AplicadorGemas.aplicar_a_todas(nave, afinacion, ESTADOS.apagada)
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, brasas)
	for t in torretas:
		t.pendientes = 0


func luces_normales() -> void:
	AplicadorGemas.aplicar_a_todas(nave, afinacion, ESTADOS.funcionando)
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 1.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.4)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, 0.6)


# --- Utilidades -------------------------------------------------------------------

func mundo() -> Node:
	return nave.get_parent()
