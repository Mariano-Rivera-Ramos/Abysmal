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
## Grados por segundo a los que giran las torretas y las antiproximidades.
const GIRO_TORRETA := 70.0
const GIRO_ANTIPROX := 400.0
## Colocarse en ángulo: grados que el blanco queda por dentro del arco de cada
## torreta, y grados entre un rumbo que se prueba y el siguiente.
const MARGEN_ARCO := 6.0
const PASO_RUMBO := 5.0
## Escarcha del flak que se quita sola cada segundo.
const DESHIELO := 0.03
## Segundos entre un torpedo de la salva y el siguiente.
const ENTRE_TORPEDOS := 0.35
## Segundos que las torretas con espoleta ya listas esperan a que otra acabe de apuntar.
const ESPERA_BATERIA := 1.0
## Parte del radio de la explosión a la que salta la espoleta por delante del casco.
const ANTES_DEL_CASCO := 0.25
## Al volver la energía las gemas parpadean estos segundos antes de quedarse fijas.
const T_REENCENDIDO := 0.8

## Una torreta con espoleta: sin blanco a tiro, aún cargando o apuntando, o lista.
enum Bateria { FUERA, PREPARANDO, LISTA }
enum EstadoAliento { SIN_ALIENTO, LISTO, CARGANDO, APAGON, ESPERA }

## Con fuego amigo (desde dificultad media) los disparos y el Aliento
## dañan también a las naves del propio bando.
static var fuego_amigo := true
## Tiro con anticipación: torretas y proa apuntan a donde estará el blanco
## cuando llegue el disparo, no a donde está. Solo se apaga para medir.
static var anticipar := true
## Las naves se hunden al agotar el casco. Se apaga donde los blancos
## tienen que aguantar (polígono de tiro, mediciones, recorrido guiado).
static var naves_hundibles := true
## Cada zona del casco quita su parte del daño (Staff y Línea). Lo pone la
## escena según PerfilDificultad.blindaje_por_zonas.
static var blindaje_por_zonas := false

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
## Cuerpo con la forma real del casco (para el punto exacto de los impactos).
var _cuerpo_casco: StaticBody3D
## Forma del casco por modelo: las naves iguales comparten una.
static var _formas_casco := {}
## Cajas de las zonas por modelo: igual, una vez para todas las naves iguales.
static var _zonas_casco := {}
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
var estado_aliento := EstadoAliento.SIN_ALIENTO

var torretas: Array[Dictionary] = []
var tubos: Array[Dictionary] = []
var antiprox: Array[Dictionary] = []
var _aliento := {}
var _t_aliento := 0.0
## Segundos que le quedan sin energía por una Apagavelas.
var _t_apagada := 0.0
## Segundos que faltan para poder lanzar otra bengala (la lanza la escena).
var espera_bengala := 0.0
var _punto_aliento := Vector3.ZERO
## Mientras carga, la proa busca `_punto_aliento` y no al objetivo.
var _proa_al_punto := false
var _carga_luz: OmniLight3D
var _carga_chispas: CPUParticles3D
var _gemas: Array[MeshInstance3D] = []
## Las mismas, de la más lejana a la boca a la más cercana: así las apaga la
## Apagavelas mientras carga.
var _gemas_hacia_boca: Array[MeshInstance3D] = []
var _purgas: Array[Node3D] = []
var _torpedos_al_apuntar := false
## Segundos que le quedan a la salva de torpedos por salir: la proa no se mueve.
var _t_salva := 0.0
## Hay torretas con espoleta listas que esperan a las demás.
var _bateria_espera := false
## Lo que llevan esperando a que otra apunte.
var _t_bateria := 0.0
## Al acabar la salva deja de mirar de proa al blanco.
var _soltar_proa := false
var _estados := {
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
		if arm == null or (arm.bando == bando_ and not fuego_amigo):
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
		var sup := de(mejor.nave).superficie(mejor.punto, b - a)
		if not sup.is_empty():
			mejor.punto = sup.punto
			mejor.normal = sup.normal
	return mejor


## Punto de la superficie real del casco que toca un disparo que entra en la
## caja por `entrada` yendo hacia `direccion`. Si roza la caja sin tocar la
## malla, el punto del casco más cercano yendo hacia su centro. Vacío si la
## forma aún no está en el mundo físico.
func superficie(entrada: Vector3, direccion: Vector3) -> Dictionary:
	if _cuerpo_casco == null or not nave.is_inside_tree():
		return {}
	var espacio := nave.get_world_3d().direct_space_state
	var dir := direccion.normalized()
	var largo := caja.size.length() * 1.2
	var atras := entrada - dir * 2.0
	var r := _rayo_casco(espacio, atras, entrada + dir * largo)
	if r.is_empty():
		var centro := centro_global()
		r = _rayo_casco(espacio, entrada + (entrada - centro).normalized() * 2.0, centro)
	if r.is_empty():
		return {}
	return {"punto": r.position, "normal": r.normal}


func _rayo_casco(espacio: PhysicsDirectSpaceState3D, desde: Vector3, hasta: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, Tipos.CAPA_CASCO)
	q.collide_with_areas = false
	q.hit_back_faces = false
	var excluir: Array[RID] = []
	# Si otra nave se cruza delante, se la salta.
	for i in 4:
		q.exclude = excluir
		var r := espacio.intersect_ray(q)
		if r.is_empty() or r.collider == _cuerpo_casco:
			return r
		excluir.append(r.rid)
	return {}


## Forma real del casco (todas las mallas visibles), compartida por las naves
## del mismo modelo. Solo responde a rayos (capa CAPA_CASCO).
func _crear_cuerpo_casco() -> void:
	var clave: String = diseno.casco.modelo.resource_path if diseno and diseno.casco and diseno.casco.modelo else ""
	var forma: ConcavePolygonShape3D = _formas_casco.get(clave) if clave != "" else null
	if forma == null:
		var caras := PackedVector3Array()
		var inv := nave.global_transform.affine_inverse()
		for n in CascoDef._todos_los_nodos(nave):
			var m := n as MeshInstance3D
			if m == null or m.mesh == null or not m.visible or m.has_meta(Tipos.META_ZONA):
				continue
			var x: Transform3D = inv * m.global_transform
			for p in m.mesh.get_faces():
				caras.append(x * p)
		if caras.is_empty():
			return
		forma = ConcavePolygonShape3D.new()
		forma.set_faces(caras)
		forma.backface_collision = true
		if clave != "":
			_formas_casco[clave] = forma
	_cuerpo_casco = StaticBody3D.new()
	_cuerpo_casco.name = "FormaCasco"
	_cuerpo_casco.collision_layer = Tipos.CAPA_CASCO
	_cuerpo_casco.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = forma
	_cuerpo_casco.add_child(cs)
	nave.add_child(_cuerpo_casco)


func _preparar() -> void:
	nave.add_to_group(GRUPO)
	nave.set_meta(META, self)
	mult_casco = diseno.mejora(&"mult_casco")
	mult_escucha = diseno.mejora(&"mult_escucha")
	caja = caja_de(nave)
	_crear_cuerpo_casco()
	RejillaEspacial.entrar(nave, RejillaEspacial.Capa.NAVE, radio_en_planta())
	_gemas = AplicadorGemas.buscar_gemas(nave)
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
		var m := {"arma": arma, "anc": anc, "pieza": pieza, "arco": arco, "espera": 0.0,
			"reposo": pieza.transform.basis if pieza else Basis(), "id": asig.anclaje_id}
		if arma is AlientoDef:
			_aliento = m
			estado_aliento = EstadoAliento.LISTO
		elif arma.montaje == Tipos.Montaje.TUBO_FIJO:
			tubos.append(m)
		elif arma.anclaje_compatible == Tipos.TipoAnclaje.ANTIPROX:
			antiprox.append(m)
		else:
			m["purga"] = 0.0
			m["pendientes"] = 0
			m["bateria"] = Bateria.FUERA
			m["punto"] = Vector3.ZERO
			m["brillo"] = 0.0
			m["gemas"] = AplicadorGemas.buscar_gemas(pieza) if pieza else []
			# Las de espoleta cargan a la vez, para tirar juntas desde la primera.
			var primera := torretas.filter(func(t: Dictionary) -> bool: return arma.espoleta and t.arma.espoleta)
			m["espera"] = randf() * arma.segundos_por_ciclo() if primera.is_empty() else primera[0].espera
			m["local"] = nave.global_transform.affine_inverse() * anc.global_transform
			torretas.append(m)
	for t in torretas:
		for otra in torretas:
			if _frente_plano(t.local).dot(_frente_plano(otra.local)) < 0.0:
				se_angula = true
	_luces_normales()


## Caja del casco de una nave (con armas o sin ellas), en sus coordenadas.
static func caja_de(nave_: Node3D) -> AABB:
	var resultado := AABB()
	var primera := true
	var inv := nave_.global_transform.affine_inverse()
	for n in CascoDef._todos_los_nodos(nave_):
		if n is MeshInstance3D:
			var c: AABB = inv * (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			resultado = c if primera else resultado.merge(c)
			primera = false
	# La caja abraza torretas y mástiles: se encoge para que el blanco sea el casco.
	var centro := resultado.get_center()
	var tam := resultado.size * Vector3(0.85, 0.75, 0.95)
	return AABB(centro - tam * 0.5, tam)


## Radio en XZ, desde el origen de la nave, que abarca toda su caja.
func radio_en_planta() -> float:
	return radio_de_caja(caja)


static func radio_de_caja(caja_: AABB) -> float:
	var r := 0.0
	for i in 8:
		var p := caja_.get_endpoint(i)
		r = maxf(r, Vector2(p.x, p.z).length())
	return r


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


func _color() -> Color:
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
	_apagar_todo(0.0)
	herida.emit(nave)


func _proceso_apagada(delta: float) -> void:
	if _t_apagada <= 0.0:
		return
	_t_apagada -= delta
	if sin_energia():
		if _t_apagada < T_REENCENDIDO and estado_aliento != EstadoAliento.APAGON:
			var brillo := BrasaBengala.parpadeo(_t_apagada, float(get_instance_id() % 100)) * (1.0 - _t_apagada / T_REENCENDIDO)
			for g in _gemas:
				g.set_instance_shader_parameter("intensidad", _estados.funcionando.intensidad_emision * brillo)
	else:
		_luces_normales()


# --- Cada fotograma ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if objetivo != null and not viva(objetivo):
		objetivo = null
		orientar = orientar and _proa_al_punto
		_torpedos_al_apuntar = false
	if _t_salva > 0.0:
		_t_salva -= delta
		if _t_salva <= 0.0 and _soltar_proa:
			_dejar_de_apuntar_proa()
	# Una vez por nave y no en cada torreta.
	var a_oscuras := sin_energia()
	if orientar and (objetivo or _proa_al_punto) and not a_oscuras:
		_girar_nave(delta)
	for t in torretas:
		_torreta(t, delta, a_oscuras)
	_tirar_en_bateria(delta)
	for t in tubos:
		t.espera = maxf(t.espera - delta, 0.0)
	espera_bengala = maxf(espera_bengala - delta, 0.0)
	if _torpedos_al_apuntar and objetivo and absf(angulo_a_objetivo()) < 2.0:
		_torpedos_al_apuntar = false
		_soltar_proa = lanzar_torpedos() > 0
	for a in antiprox:
		_antiprox(a, delta, a_oscuras)
	_proceso_aliento(delta)
	if escarcha > 0.0 or _escarcha_pintada > 0.0:
		_deshelar(delta)
	_proceso_apagada(delta)


func _girar_nave(delta: float) -> void:
	var ang := angulo_a_objetivo()
	var paso := giro_grados_s * delta
	nave.rotate_y(deg_to_rad(clampf(ang, -paso, paso)))


## Ya disparó lo que iba por la proa: si puede colocarse en ángulo, deja de
## mirar de frente. Sin motor (polígono de tiro) nadie la giraría: sigue igual.
func _dejar_de_apuntar_proa() -> void:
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
	var giro := Basis(Vector3.UP, rumbo)
	for t in torretas:
		if t.arco >= 359.0:
			continue
		var local: Transform3D = t.local
		var hacia := blanco - (nave.global_position + giro * local.origin)
		hacia.y = 0.0
		if rad_to_deg((giro * _frente_plano(local)).angle_to(hacia)) > t.arco * 0.5 - MARGEN_ARCO:
			return false
	return true


## Hacia dónde mira un anclaje, visto desde arriba.
static func _frente_plano(t: Transform3D) -> Vector3:
	var f := -t.basis.z
	f.y = 0.0
	return f.normalized()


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
	if n == null or not anticipar:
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
		return _punto_aliento
	var c := centro_global_de(objetivo)
	if tubos.is_empty():
		return c
	return (tubos[0].arma as ArmaDef).punto_adelantado(nave.global_position, c, velocidad_de(objetivo))


# --- Torretas: una andanada escalonada por ciclo --------------------------------

func _torreta(t: Dictionary, delta: float, a_oscuras: bool) -> void:
	var arma: ArmaDef = t.arma
	var pieza: Node3D = t.pieza
	t.espera = maxf(t.espera - delta, 0.0)
	t.brillo = maxf(t.brillo - delta * 3.0, 0.0)
	t.bateria = Bateria.FUERA
	if a_oscuras:
		# Se queda como estaba, con sus gemas apagadas.
		t.purga = maxf(t.purga - delta, 0.0)
		t.pendientes = 0
		return
	for g in t.gemas:
		g.set_instance_shader_parameter("intensidad", 2.0 + t.brillo * 6.0)
	if t.purga > 0.0:
		t.purga -= delta
		_apuntar_pieza(pieza, null, t.reposo, GIRO_TORRETA, delta)
		return
	var en_tiro := false
	if objetivo and fuego_libre and pieza:
		var c := centro_global_de(objetivo)
		var d := pieza.global_position.distance_to(c)
		en_tiro = d <= arma.alcance_max and _en_arco(t.anc, c, t.arco)
		# Con roca en medio no abren fuego solas (con forzar_fuego, sí).
		if en_tiro and not forzar_fuego:
			en_tiro = _linea_torreta(t, pieza.global_position, c, delta)
		# Con una nave propia en la trayectoria no disparan, ni con la orden a
		# mano. En todas las dificultades, haya fuego amigo o no.
		if en_tiro:
			en_tiro = _sin_aliados_torreta(t, pieza.global_position, c, delta)
	if not en_tiro:
		t.pendientes = 0
		_apuntar_pieza(pieza, null, t.reposo, GIRO_TORRETA, delta)
		return
	# El punto del casco se elige al empezar cada andanada y se guarda en
	# coordenadas del blanco: así sigue al blanco si se mueve o gira. Mientras la
	# batería espera no se cambia, o las torretas no acabarían de apuntar.
	if (t.pendientes == 0 and t.espera <= 0.0 and not _bateria_espera) or t.get("blanco_punto") != objetivo:
		var arm_obj := de(objetivo)
		var p := arm_obj.punto_en_casco() if arm_obj else objetivo.global_position
		if arma.espoleta and arm_obj:
			var antes := arma.radio_explosion_a(pieza.global_position.distance_to(p)) * ANTES_DEL_CASCO
			p = arm_obj.delante_del_casco(p, pieza.global_position, antes)
		t["punto_local"] = objetivo.global_transform.affine_inverse() * p
		t["blanco_punto"] = objetivo
	t["vel_blanco"] = velocidad_de(objetivo)
	t.punto = objetivo.global_transform * t.punto_local
	# Apunta a donde estará el blanco cuando llegue el disparo.
	var adelantado := arma.punto_adelantado(pieza.global_position, t.punto, t.vel_blanco)
	# En parábola el cañón se eleva: apunta por encima del blanco.
	var mira := pieza.global_position + arma.direccion_tiro(pieza.global_position, adelantado) * pieza.global_position.distance_to(adelantado)
	var alineada := _apuntar_pieza(pieza, mira, t.reposo, GIRO_TORRETA, delta) < 2.0
	var lista: bool = t.pendientes == 0 and t.espera <= 0.0 and alineada
	if arma.espoleta:
		t.bateria = Bateria.LISTA if lista else Bateria.PREPARANDO
		t["vuelo"] = arma.segundos_de_vuelo(pieza.global_position, adelantado)
	elif lista:
		_empezar_andanada(t, 0.0)
	# La andanada sale por partes: un cañón cada `segundos_entre_disparos` (0 = todos a la vez).
	if t.pendientes > 0:
		t.siguiente -= delta
		while t.pendientes > 0 and t.siguiente <= 0.0:
			t.siguiente += arma.segundos_entre_disparos
			var hecho: int = arma.disparos_por_andanada() - t.pendientes
			t.pendientes -= 1
			_disparar_torreta(t, hecho % arma.canones)


## La andanada de `t` empieza a salir dentro de `retraso` segundos.
func _empezar_andanada(t: Dictionary, retraso: float) -> void:
	var arma: ArmaDef = t.arma
	t.pendientes = arma.disparos_por_andanada()
	t.espera = arma.segundos_por_ciclo()
	t["siguiente"] = retraso


## Las torretas con espoleta tiran cuando están listas todas las que tienen el blanco a
## tiro. A la que recarga se la espera siempre: tirar sin ella las dejaría desfasadas. La
## que está más cerca del blanco sale después, y todo estalla a la vez.
func _tirar_en_bateria(delta: float) -> void:
	var ultimo := -1.0
	var recarga := false
	var apunta := false
	for t in torretas:
		if t.bateria == Bateria.LISTA:
			ultimo = maxf(ultimo, t.vuelo)
		elif t.bateria == Bateria.PREPARANDO:
			if t.espera > 0.0 or t.pendientes > 0:
				recarga = true
			else:
				apunta = true
	_bateria_espera = ultimo >= 0.0 and (recarga or (apunta and _t_bateria < ESPERA_BATERIA))
	if _bateria_espera and not recarga:
		_t_bateria += delta
	elif not _bateria_espera:
		_t_bateria = 0.0
	if _bateria_espera or ultimo < 0.0:
		return
	for t in torretas:
		if t.bateria == Bateria.LISTA:
			_empezar_andanada(t, ultimo - t.vuelo)


## ¿Línea libre de roca de la torreta al objetivo? Se mira cuatro veces por
## segundo, no en cada fotograma.
func _linea_torreta(t: Dictionary, desde: Vector3, hasta: Vector3, delta: float) -> bool:
	t["t_linea"] = t.get("t_linea", 0.0) - delta
	if t.t_linea <= 0.0 or t.get("objetivo_linea") != objetivo:
		t.t_linea = 0.25
		t["objetivo_linea"] = objetivo
		var arm_obj := de(objetivo)
		var r := arm_obj.radio_en_planta() if arm_obj else 5.0
		t["linea"] = RocaBatalla.libre(desde, hasta, RocaBatalla.SALIDA_BOCA, r)
	return t.linea


## ¿Trayectoria libre de naves propias de la torreta al objetivo? Como la
## roca, se mira cuatro veces por segundo.
func _sin_aliados_torreta(t: Dictionary, desde: Vector3, hasta: Vector3, delta: float) -> bool:
	t["t_aliados"] = t.get("t_aliados", 0.0) - delta
	if t.t_aliados <= 0.0 or t.get("objetivo_aliados") != objetivo:
		t.t_aliados = 0.25
		t["objetivo_aliados"] = objetivo
		t["aliados_libre"] = aliado_en_trayectoria(t.arma, desde, hasta) == null
	return t.aliados_libre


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
		mejor = maxf(mejor, (t.arma as ArmaDef).alcance_max)
	return mejor


## ¿Línea libre de roca desde esta nave hasta `otra`? Para elegir blancos.
func linea_libre_a(otra: Node3D) -> bool:
	var arm_obj := de(otra)
	var r := arm_obj.radio_en_planta() if arm_obj else 5.0
	return RocaBatalla.libre(centro_global(), centro_global_de(otra), radio_en_planta(), r)


## Punta de los cañones de cada malla de torreta: x del cañón de fuera, y, z.
static var _puntas := {}


## Dónde acaba el cañón `c` de `canones`, en las coordenadas de la torreta. Sale de la
## malla: los cañones son lo que más se adelanta (-Z).
static func boca_local(pieza: Node3D, c: int, canones: int) -> Vector3:
	var malla := (pieza as MeshInstance3D).mesh if pieza is MeshInstance3D else null
	if malla == null:
		return Vector3(0.0, 0.0, -3.5)
	if not _puntas.has(malla):
		var frente := malla.get_aabb().position.z
		var punta := AABB()
		var primera := true
		for s in malla.get_surface_count():
			for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.z < frente * 0.97:
					punta = AABB(v, Vector3.ZERO) if primera else punta.expand(v)
					primera = false
		# El cañón es redondo: su radio es la mitad de lo que mide de alto.
		_puntas[malla] = Vector3(maxf(punta.end.x - punta.size.y * 0.5, 0.0), punta.get_center().y, frente)
	var p: Vector3 = _puntas[malla]
	return Vector3(lerpf(-p.x, p.x, c / (canones - 1.0)) if canones > 1 else 0.0, p.y, p.z)


## Dispara el cañón `c` de la torreta (uno de la andanada escalonada).
func _disparar_torreta(t: Dictionary, c: int) -> void:
	var arma: ArmaDef = t.arma
	var pieza: Node3D = t.pieza
	var r := (pieza as MeshInstance3D).get_aabb().size.x * 0.5 if pieza is MeshInstance3D else 1.0
	t.brillo = 1.0
	var boca := pieza.global_transform * boca_local(pieza, c, arma.canones)
	var adelantado := arma.punto_adelantado(boca, t.punto, t.get("vel_blanco", Vector3.ZERO))
	var dir := _dispersar(arma.direccion_tiro(boca, adelantado), arma.dispersion_grados)
	disparos_hechos += 1
	dispara.emit(objetivo)
	var d := _disparo(arma, boca, dir, false)
	if arma.espoleta:
		d.espoleta = maxf(arma.segundos_de_vuelo(boca, adelantado) + randf_range(-arma.error_espoleta, arma.error_espoleta), 0.0)
	EfectosArmas.fogonazo(_mundo(), boca, r * 0.9, _color().lerp(Color.WHITE, 0.3), arma.luz_fogonazo, 0.12, 3.0, dir, 6.0)
	Sonidos.tocar(nave, boca, arma.proyectil.sonido_disparo)


func _disparo(arma: ArmaDef, boca: Vector3, dir: Vector3, solo_visual: bool) -> DisparoArma:
	var d := DisparoArma.new()
	d.arma = arma
	d.direccion = dir
	d.color = _color()
	d.bando = bando
	d.tirador = nave
	d.solo_visual = solo_visual
	_mundo().add_child(d)
	d.global_position = boca
	if not solo_visual:
		d.impacto.connect(_al_impactar.bind(arma))
		if arma.dano_en_borde > 0.0:
			d.contra_roca.connect(_danar_area.bind(arma))
			d.a_tiempo.connect(_danar_area.bind(arma))
	return d


func _al_impactar(blanco: Node3D, punto: Vector3, distancia: float, arma: ArmaDef) -> void:
	# A un blanco a tiro se le puede dar en la punta lejana, unos metros más allá
	# del alcance: cuenta como el alcance máximo, no como cero.
	_herir(blanco, arma.dano_a_distancia(minf(distancia, arma.alcance_max)), distancia, arma.nombre, punto)
	if arma.dano_en_borde > 0.0:
		_danar_area(punto, distancia, arma, blanco)


## Una explosión en `punto`, a `distancia` metros de la boca, daña a las naves que
## alcanza y las cubre de escarcha. A `ya_herida`, la del golpe directo, solo lo segundo.
func _danar_area(punto: Vector3, distancia: float, arma: ArmaDef, ya_herida: Node3D = null) -> void:
	var d_tiro := minf(distancia, arma.alcance_max)
	for n in RejillaEspacial.cerca(punto, arma.radio_explosion_a(d_tiro), RejillaEspacial.Capa.NAVE):
		var arm := de(n)
		if arm == null or (arm.bando == bando and not fuego_amigo):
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
	if not blindaje_por_zonas or esta_hundida or diseno == null or diseno.casco == null:
		return 0.0
	return diseno.casco.blindaje_de_zona(zona_golpeada(punto, area)) / 100.0


## Zona del casco que recibe un golpe en `punto` (en el mundo). El vientre solo
## lo alcanzan las explosiones (`area`) con el centro por debajo de la nave.
func zona_golpeada(punto: Vector3, area := false) -> String:
	var local := nave.global_transform.affine_inverse() * punto
	var desde_abajo := area and local.y < caja.position.y
	if area:
		local = local.clamp(caja.position, caja.end)
	return CascoDef.zona_de_punto(_zonas(), local, "" if desde_abajo else "vientre")


func _zonas() -> Dictionary:
	var clave := diseno.casco.modelo.resource_path if diseno.casco.modelo else ""
	if clave == "":
		return CascoDef.leer_zonas_de_escena(nave)
	if not _zonas_casco.has(clave):
		_zonas_casco[clave] = CascoDef.leer_zonas_de_escena(nave)
	return _zonas_casco[clave]


## Resta daño al casco; `blindaje` (0 a 1) es la parte que no pasa. Sin casco,
## se hunde.
func recibir_dano(dano: float, blindaje := 0.0) -> void:
	if esta_hundida:
		return
	dano_recibido += dano * (1.0 - blindaje)
	herida.emit(nave)
	# Con margen: las sumas dejan restos de redondeo.
	if naves_hundibles and dano_recibido >= casco_max() - 0.001:
		Hundimiento.hundir(self)


func _deshelar(delta: float) -> void:
	escarcha = maxf(escarcha - DESHIELO * delta, 0.0)
	if absf(escarcha - _escarcha_pintada) < 0.02 and escarcha > 0.0:
		return
	_escarcha_pintada = escarcha
	if _mallas_casco.is_empty():
		for m: MeshInstance3D in nave.find_children("*", "MeshInstance3D", true, false):
			if not m.has_meta(Tipos.META_ZONA) and not m in _gemas:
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
	_quitar_carga(true)
	set_physics_process(false)
	if is_instance_valid(_cuerpo_casco):
		_cuerpo_casco.queue_free()
	_cuerpo_casco = null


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


func _lanzar_torpedo(t: Dictionary) -> void:
	if esta_hundida:
		return
	if sin_energia():
		# La salva se corta: este sigue en su tubo.
		t.espera = 0.0
		return
	if viva(objetivo):
		dispara.emit(objetivo)
	var tor := Torpedo.new()
	tor.arma = t.arma
	var proa := -nave.global_basis.z
	proa.y = 0.0
	tor.direccion = proa.normalized()
	tor.color = _color()
	tor.bando = bando
	tor.tirador = nave
	_mundo().add_child(tor)
	tor.global_position = t.anc.global_position
	tor.impacto.connect(func(blanco, p, d): _herir(blanco, t.arma.dano_a_distancia(d), d, t.arma.nombre, p, false, randf() < t.arma.prob_ignorar_blindaje))
	# Bocanada de burbujas frías al salir del tubo.
	var b := EfectosArmas.burbujas(40, 2.5, t.arma.proyectil.grosor * 1.2)
	b.one_shot = true
	b.explosiveness = 0.9
	b.spread = 60.0
	_mundo().add_child(b)
	b.global_position = t.anc.global_position
	b.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(b.queue_free)


func torpedos_listos() -> int:
	return tubos.filter(func(t): return t.espera <= 0.0).size()


# --- Antiproximidad -----------------------------------------------------------

func _antiprox(a: Dictionary, delta: float, a_oscuras: bool) -> void:
	var arma: ArmaDef = a.arma
	a.espera = maxf(a.espera - delta, 0.0)
	var blanco: Torpedo = null if a_oscuras else _torpedo_cercano(a)
	if blanco == null:
		_apuntar_pieza(a.pieza, null, a.reposo, GIRO_ANTIPROX, delta, a.anc)
		return
	# Cada antiproximidad que cubre el torpedo tira una vez.
	var clave := get_instance_id() * 100 + antiprox.find(a)
	if not blanco.tiradas.has(clave):
		blanco.tiradas[clave] = true
		if randf() < arma.prob_derribo_torpedo:
			var actual := blanco.global_position.distance_to(nave.global_position)
			blanco.programar_derribo(nave, randf_range(caja.size.z * 0.5 + 10.0, maxf(actual - 5.0, caja.size.z * 0.5 + 15.0)))
	var tiempo: float = a.anc.global_position.distance_to(blanco.global_position) / arma.proyectil.velocidad
	var punto: Vector3 = blanco.global_position + blanco.velocidad() * tiempo
	_apuntar_pieza(a.pieza, punto, a.reposo, GIRO_ANTIPROX, delta, a.anc)
	if a.espera <= 0.0:
		a.espera = 60.0 / arma.cadencia
		var boca: Vector3 = a.pieza.global_position if a.pieza else a.anc.global_position
		var dir := _dispersar((punto - boca).normalized(), arma.dispersion_grados)
		boca += dir * 0.8 * clampf(caja.size.z / 60.0, 0.3, 3.0)
		_disparo(arma, boca, dir, true)
		# Con una luz corta que alumbra el casco junto a la boca, y abre la
		# niebla (biblia: la antiproximidad delata al disparar).
		EfectosArmas.fogonazo(_mundo(), boca, 2.0, _color().lerp(Color(1.0, 0.8, 0.4), 0.5), arma.luz_fogonazo * 2.0, 0.12, 24.0, dir, 0.0, true)


## Torpedos alrededor de la nave, buscados una sola vez por paso de física y
## repartidos entre todas sus antiproximidades. Sin torpedos en el mapa no se
## busca nada.
var _torpedos_paso := -1
var _torpedos_vistos: Array[Node3D] = []


func _torpedos_cerca() -> Array[Node3D]:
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


func _torpedo_cercano(a: Dictionary) -> Torpedo:
	var mejor: Torpedo = null
	var mejor_d := INF
	for n in _torpedos_cerca():
		var tor := n as Torpedo
		if tor == null or tor.bando == bando:
			continue
		var d := tor.global_position.distance_to(a.anc.global_position)
		if d < a.arma.alcance_max and d < mejor_d and _en_arco(a.anc, tor.global_position, a.arco):
			mejor = tor
			mejor_d = d
	return mejor


# --- Superarma de proa: Aliento de Batis o Apagavelas ---------------------------

## El nombre de su superarma para los botones ("" si no lleva).
func nombre_superarma() -> String:
	return "" if _aliento.is_empty() else _aliento.arma.nombre_corto


## Su superarma (null si no lleva) y dónde está ahora la boca.
func superarma() -> AlientoDef:
	return null if _aliento.is_empty() else _aliento.arma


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
	estado_aliento = EstadoAliento.CARGANDO
	_t_aliento = 0.0
	_punto_aliento = punto
	var anc: Node3D = _aliento.anc
	var color_carga := Color(1.0, 0.45, 0.15)
	if _aliento.arma is ApagavelasDef:
		color_carga = _color()
		_gemas_hacia_boca = _gemas.duplicate()
		var boca := anc.global_position
		_gemas_hacia_boca.sort_custom(func(a, b): return a.global_position.distance_squared_to(boca) > b.global_position.distance_squared_to(boca))
	_carga_luz = EfectosArmas.luz(color_carga, 60.0, 0.0)
	anc.add_child(_carga_luz)
	FocoLuz.seguir(_carga_luz, 16.0, 2.5, -nave.global_basis.z.normalized() * 10.0 + Vector3.UP * 25.0, 5.0, true)
	# Chispas que la boca absorbe mientras carga.
	_carga_chispas = EfectosArmas.chispas(120, 1.2, 1.0, 0.5, color_carga)
	_carga_chispas.one_shot = false
	_carga_chispas.explosiveness = 0.0
	_carga_chispas.local_coords = true
	_carga_chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_carga_chispas.emission_sphere_radius = 14.0
	_carga_chispas.radial_accel_min = -30.0
	_carga_chispas.radial_accel_max = -20.0
	_carga_chispas.initial_velocity_min = 0.0
	_carga_chispas.initial_velocity_max = 0.0
	_carga_chispas.damping_min = 0.0
	_carga_chispas.damping_max = 0.0
	anc.add_child(_carga_chispas)
	_carga_chispas.emitting = true
	return true


func cancelar_aliento() -> void:
	if estado_aliento != EstadoAliento.CARGANDO:
		return
	estado_aliento = EstadoAliento.LISTO
	_quitar_carga()
	_dejar_de_apuntar_proa()
	_luces_normales()


func punto_objetivo_aliento() -> Vector3:
	return _punto_aliento


## Segundos que faltan del paso actual del Aliento (carga, apagón o espera).
func segundos_aliento() -> float:
	if _aliento.is_empty():
		return 0.0
	var def: AlientoDef = _aliento.arma
	match estado_aliento:
		EstadoAliento.CARGANDO:
			return def.segundos_carga - _t_aliento
		EstadoAliento.APAGON:
			return def.segundos_apagon - _t_aliento
		EstadoAliento.ESPERA:
			return def.segundos_espera - _t_aliento
	return 0.0


## Solo para pruebas: deja el Aliento y los tubos listos.
func reiniciar_esperas() -> void:
	if estado_aliento == EstadoAliento.ESPERA:
		estado_aliento = EstadoAliento.LISTO
	for t in tubos:
		t.espera = 0.0
	for t in torretas:
		t.purga = 0.0
	espera_bengala = 0.0


func _proceso_aliento(delta: float) -> void:
	if _aliento.is_empty():
		return
	var def: AlientoDef = _aliento.arma
	_t_aliento += delta
	match estado_aliento:
		EstadoAliento.CARGANDO:
			var k := clampf(_t_aliento / def.segundos_carga, 0.0, 1.0)
			if def is ApagavelasDef:
				_cargar_apagavelas(k)
			else:
				_cargar_batis(k)
			if _t_aliento >= def.segundos_carga:
				_disparar_aliento(def)
		EstadoAliento.APAGON:
			if _t_aliento >= def.segundos_apagon:
				estado_aliento = EstadoAliento.ESPERA
				if not sin_energia():
					_luces_normales()
		EstadoAliento.ESPERA:
			if _t_aliento >= def.segundos_espera:
				estado_aliento = EstadoAliento.LISTO


## Las gemas brillan cada vez más y el metal se calienta. `k`: parte de la carga.
func _cargar_batis(k: float) -> void:
	for g in _gemas:
		g.set_instance_shader_parameter("intensidad", lerpf(2.0, 14.0, k * k))
		g.set_instance_shader_parameter("velocidad_pulso", lerpf(0.5, 6.0, k))
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, lerpf(0.6, 3.0, k))
	_carga_luz.light_energy = lerpf(0.5, 16.0, k * k)
	_carga_luz.omni_range = lerpf(30.0, 160.0, k)


## Al revés que la Forja: los faroles se apagan uno a uno, de popa a proa, y su
## luz se junta en la boca.
func _cargar_apagavelas(k: float) -> void:
	var plena: float = _estados.funcionando.intensidad_emision
	for i in _gemas_hacia_boca.size():
		var queda := clampf(i + 1.0 - k * _gemas_hacia_boca.size(), 0.0, 1.0)
		_gemas_hacia_boca[i].set_instance_shader_parameter("intensidad", plena * queda)
	_carga_luz.light_energy = lerpf(0.2, 1.5, k * k)
	_carga_luz.omni_range = lerpf(20.0, 60.0, k)


func _disparar_aliento(def: AlientoDef) -> void:
	_quitar_carga(true)
	if def is ApagavelasDef:
		_lanzar_pulso(def)
	else:
		_lanzar_rayo(def)
	_t_aliento = 0.0
	_dejar_de_apuntar_proa()
	if def.segundos_apagon > 0.0:
		estado_aliento = EstadoAliento.APAGON
		_apagar_todo()
	else:
		estado_aliento = EstadoAliento.ESPERA
		_luces_normales()


func _lanzar_pulso(def: ApagavelasDef) -> void:
	var pulso := PulsoApagavelas.new()
	pulso.arma = def
	pulso.tirador = nave
	pulso.bando = bando
	pulso.color = _color()
	pulso.desde = _aliento.anc.global_position
	pulso.direccion = -nave.global_basis.z.normalized()
	pulso.alcanza.connect(_apagar_nave.bind(def))
	_mundo().add_child(pulso)


func _apagar_nave(blanco: Node3D, distancia: float, def: ApagavelasDef) -> void:
	var arm := de(blanco)
	arm.apagar(def.segundos_apagado_a(distancia))
	impacto.emit(blanco, 0.0, distancia, def.nombre)
	# La luz que se le escapa al casco.
	var c := EfectosArmas.chispas(40, 1.0, arm.caja.size.x * 1.5, clampf(arm.caja.size.z * 0.01, 0.2, 1.2), _color())
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = arm.caja.size.x * 0.5
	RafagasParticulas.soltar(blanco, c)


func _lanzar_rayo(def: AlientoDef) -> void:
	# Hay que orientar toda la nave: el rayo va recto por la proa hasta topar con
	# algo. Él mismo mira con qué choca mientras avanza, como los proyectiles.
	var rayo := RayoAliento.new()
	rayo.arma = def
	rayo.tirador = nave
	rayo.bando = bando
	rayo.desde = _aliento.anc.global_position
	rayo.direccion = -nave.global_basis.z.normalized()
	rayo.choca.connect(_explosion_aliento.bind(def))
	_mundo().add_child(rayo)


## El rayo topó con algo en `punto`, a `distancia` metros de la boca.
func _explosion_aliento(punto: Vector3, distancia: float, def: AlientoDef) -> void:
	# Si estalla contra la pared, se lleva un buen bocado de roca.
	RocaBatalla.morder(punto, def)
	_danar_area(punto, distancia, def)


## `fundido`: al disparar, la luz de la boca se apaga poco a poco (el rayo se
## lleva la carga) en lugar de cortarse de golpe; las chispas dejan de salir y
## las que hay terminan su vida.
func _quitar_carga(fundido := false) -> void:
	if is_instance_valid(_carga_luz):
		if fundido:
			var luz := _carga_luz
			var t := luz.create_tween()
			t.tween_property(luz, "light_energy", 0.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(luz, "omni_range", luz.omni_range * 0.6, 1.2)
			t.tween_callback(luz.queue_free)
		else:
			_carga_luz.queue_free()
	_carga_luz = null
	if is_instance_valid(_carga_chispas):
		if fundido:
			var c := _carga_chispas
			c.emitting = false
			c.get_tree().create_timer(c.lifetime + 0.1, false).timeout.connect(c.queue_free)
		else:
			_carga_chispas.queue_free()
	_carga_chispas = null


## Apagón: el núcleo queda vacío. Todo a oscuras menos el metal
## caliente de las chimeneas.
## `brasas`: lo que brilla el metal caliente; tras su propio Aliento sigue al rojo.
func _apagar_todo(brasas := 1.5) -> void:
	AplicadorGemas.aplicar_a_todas(nave, afinacion, _estados.apagada)
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, brasas)
	for t in torretas:
		t.pendientes = 0


func _luces_normales() -> void:
	AplicadorGemas.aplicar_a_todas(nave, afinacion, _estados.funcionando)
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 1.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.4)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, 0.6)


## ¿La capta el sonar ahora mismo? Se mueve sin ir en sigilo, dispara o carga el Aliento. Es
## lo que siguen los torpedos guiados.
func suena() -> bool:
	if estado_aliento == EstadoAliento.CARGANDO or torretas.any(func(t): return t.brillo > 0.0):
		return true
	var m := MotorNave.de(nave)
	return m != null and not m.en_sigilo() and absf(m.velocidad) > 1.0


# --- Utilidades -------------------------------------------------------------------

func _mundo() -> Node:
	return nave.get_parent()


func _en_arco(anc: Node3D, punto: Vector3, arco: float) -> bool:
	if arco >= 359.0:
		return true
	var frente := -anc.global_basis.z
	var hacia := punto - anc.global_position
	frente.y = 0.0
	hacia.y = 0.0
	if hacia.length() < 0.01:
		return true
	return rad_to_deg(frente.angle_to(hacia)) <= arco * 0.5


## Gira una pieza hacia `punto` (o a su reposo si es null). `anc` corrige
## piezas cuyos cañones no miran a -Z (la antiproximidad mira al costado).
## Devuelve los grados que le faltan.
func _apuntar_pieza(pieza: Node3D, punto, reposo: Basis, grados_s: float, delta: float, anc: Node3D = null) -> float:
	if pieza == null:
		return 0.0
	var padre := pieza.get_parent() as Node3D
	var actual := pieza.transform.basis.get_rotation_quaternion()
	var deseada: Quaternion
	if punto == null:
		deseada = reposo.get_rotation_quaternion()
	else:
		var dir: Vector3 = (punto as Vector3) - pieza.global_position
		var dir_local := padre.global_basis.inverse() * dir if padre else dir
		if dir_local.length() < 0.001:
			return 0.0
		var mirar := Basis.looking_at(dir_local.normalized(), Vector3.UP)
		if anc:
			# Los cañones apuntan al frente del anclaje cuando la pieza está en reposo.
			var giro_anc := anc.transform.basis.get_rotation_quaternion()
			mirar = mirar * Basis(reposo.get_rotation_quaternion().inverse() * giro_anc).inverse()
		deseada = mirar.get_rotation_quaternion()
	var ang := actual.angle_to(deseada)
	var paso := deg_to_rad(grados_s) * delta
	var nueva := actual.slerp(deseada, 1.0 if ang <= paso else paso / ang)
	pieza.transform.basis = Basis(nueva).scaled(pieza.transform.basis.get_scale())
	return rad_to_deg(maxf(ang - paso, 0.0))


func _dispersar(dir: Vector3, grados: float) -> Vector3:
	if grados <= 0.0:
		return dir
	var eje := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	dir = dir.rotated(eje, deg_to_rad(randf_range(-grados, grados)))
	return dir.rotated(Vector3.UP, deg_to_rad(randf_range(-grados, grados))).normalized()
