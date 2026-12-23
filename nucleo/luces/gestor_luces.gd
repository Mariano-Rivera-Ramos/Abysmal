## Reparte un presupuesto de luz entre todas las luces de la batalla, para poder
## poner las que hagan falta sin que el coste se dispare.
##
## Lo que cuesta una luz sin sombra es la parte de pantalla que toca, no que
## exista: 128 luces de 60 m cuestan menos que unas pocas de 300 m que se pisan.
## Por eso el presupuesto se cuenta en «pantallas» (1 = una luz que la llena):
##   1. Recorta el alcance de cada luz hasta donde de verdad se nota.
##   2. Da presupuesto primero a las que más alumbran por lo que cuestan.
##   3. Las que no caben se apagan poco a poco, y vuelven igual.
##   4. En el nivel ULTRA, las más fuertes echan sombra.
## Las luces de ambiente (LucesAmbiente) tienen su propia parte del presupuesto:
## una batalla no las apaga, y ellas no le quitan sitio a los disparos.
##
## Solo cambia lo que se dibuja (habla con el RenderingServer): la energía, el
## alcance y la visibilidad de los nodos no se tocan. SistemaVision y OidosBando
## leen esos valores, así que quién ve a quién no depende del gestor ni del nivel.
##
## Godot no deja llegar a la luz interna de un Light3D (`get_base()` sale vacío),
## así que cada luz registrada se dibuja con una luz propia del gestor, copiada de
## su nodo. Color, energía y alcance se copian en cada fotograma; lo demás
## (atenuación, niebla, máscaras...), solo al dibujarla por primera vez.
##
##   GestorLuces.registrar(luz)            # normal
##   GestorLuces.registrar(luz, 3.0)       # importante: va antes en el reparto
##   GestorLuces.registrar(luz, 1.0, true) # de ambiente
##   GestorLuces.nivel = GestorLuces.Nivel.BAJO
##
## Las luces de SistemaVision.luz_reveladora y los FocoLuz se registran solas.
class_name GestorLuces
extends Node

enum Nivel { BAJO, MEDIO, ALTO, ULTRA }

## presupuesto: pantallas a la vez. umbral: por debajo de esta luz ya no se nota
## y se recorta. sombras: cuántas luces puntuales pueden echar sombra.
const NIVELES := {
	Nivel.BAJO: {"presupuesto": 3.0, "umbral": 0.06, "sombras": 0},
	Nivel.MEDIO: {"presupuesto": 6.0, "umbral": 0.04, "sombras": 0},
	Nivel.ALTO: {"presupuesto": 12.0, "umbral": 0.02, "sombras": 0},
	Nivel.ULTRA: {"presupuesto": 24.0, "umbral": 0.01, "sombras": 2},
}
## Parte del presupuesto reservada a las luces de ambiente. Lo que no gastan pasa
## a las demás.
const PARTE_AMBIENTE := 0.25
## Separación de la sombra. Con la de Godot (1), el suelo rozado por una luz de
## 300 m sale con ondas.
const MARGEN_SOMBRA := 4.0
## Lo rápido que una luz entra o sale del reparto (por segundo).
const VELOCIDAD := 6.0
## Ninguna luz cuenta como más de una pantalla, ni como menos de esto.
const COSTE_MINIMO := 0.002
## Cambiar el alcance de una luz obliga a Godot a buscar otra vez todo lo que
## toca. Mientras se encoge menos de esto, se deja el que tenía, algo mayor.
const HOLGURA_ALCANCE := 0.02

static var nivel := Nivel.ALTO
## Apagarlo deja las luces tal cual (para comparar).
static var activo := true
static var _luces: Array[Luz] = []
## Id del nodo -> su Luz.
static var _por_nodo := {}
static var _nodo: GestorLuces

## Lo gastado en el último fotograma, en pantallas, y cuántas luces se dibujan.
var gastado := 0.0
var encendidas := 0


class Luz:
	var nodo: OmniLight3D
	var id := 0
	var importancia := 1.0
	var ambiente := false
	## Parte de su energía que se dibuja (0 apagada, 1 entera). -1: recién nacida.
	var peso := -1.0
	var alcance := 0.0
	var coste := 0.0
	var valor := 0.0
	## Luz del RenderingServer con la que se dibuja, en lugar de la de su nodo.
	var base := RID()
	var copiada := false
	## Alcance que tiene ahora en el RenderingServer (-1: ninguno aún).
	var alcance_puesto := -1.0
	## Copiada y con energía cero.
	var a_cero := false
	var oculta := false
	var sombra := false


## Pone una luz bajo el presupuesto de pantalla.
static func registrar(luz: OmniLight3D, importancia := 1.0, ambiente := false) -> void:
	var id := luz.get_instance_id()
	if _por_nodo.has(id):
		_por_nodo[id].importancia = importancia
		return
	var nueva := Luz.new()
	nueva.id = id
	_por_nodo[id] = nueva
	nueva.nodo = luz
	nueva.importancia = importancia
	nueva.ambiente = ambiente
	_luces.append(nueva)
	if not is_instance_valid(_nodo):
		_nodo = GestorLuces.new()
		_nodo.name = "GestorLuces"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_nodo)


static func instancia() -> GestorLuces:
	return _nodo if is_instance_valid(_nodo) else null


## Metros a los que la luz cae por debajo de `umbral`, sin pasar de `alcance`.
## Es la caída de Godot: energía / distancia ^ atenuación.
static func alcance_util(energia: float, atenuacion: float, alcance: float, umbral: float) -> float:
	if energia <= 0.0:
		return 0.0
	if atenuacion <= 0.01:
		return alcance
	return minf(alcance, pow(energia / umbral, 1.0 / atenuacion))


## Parte de la pantalla (0 a 1) que cubre una esfera de `radio` a `distancia`.
static func pantalla_cubierta(radio: float, distancia: float, tan_medio_fov: float, aspecto: float) -> float:
	if distancia <= radio:
		return 1.0
	var r := radio / (distancia * tan_medio_fov)
	return clampf(PI * r * r / (4.0 * aspecto), COSTE_MINIMO, 1.0)


## Reparte: de más a menos valor por coste, da el peso que cabe a cada una.
## La primera que no cabe entera se queda con lo que sobra.
static func repartir(valores: PackedFloat32Array, costes: PackedFloat32Array, presupuesto: float) -> PackedFloat32Array:
	var pesos := PackedFloat32Array()
	pesos.resize(valores.size())
	var total := 0.0
	for c in costes:
		total += c
	if total <= presupuesto:
		pesos.fill(1.0)  # caben todas
		return pesos
	# Vector2(-valor por coste, índice): se ordena sin llamar a una función por par.
	var orden := PackedVector2Array()
	orden.resize(valores.size())
	for i in valores.size():
		orden[i] = Vector2(-valores[i] / costes[i], i)
	orden.sort()
	var queda := presupuesto
	for o in orden:
		var i := int(o.y)
		pesos[i] = clampf(queda / costes[i], 0.0, 1.0)
		queda = maxf(queda - costes[i], 0.0)
	return pesos


func _ready() -> void:
	# Después de que cada luz haya puesto su energía de este fotograma.
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	for l in _luces:
		_borrar_base(l)


func _process(delta: float) -> void:
	for i in range(_luces.size() - 1, -1, -1):
		if not is_instance_valid(_luces[i].nodo):
			_borrar_base(_luces[i])
			_por_nodo.erase(_luces[i].id)
			_luces.remove_at(i)
	gastado = 0.0
	encendidas = 0
	var cam := get_viewport().get_camera_3d()
	if not activo or cam == null:
		for l in _luces:
			_soltar(l)
		return
	var ajuste: Dictionary = NIVELES[nivel]
	var planos := cam.get_frustum()
	var ojo := cam.global_position
	var tam := get_viewport().get_visible_rect().size
	var aspecto := tam.x / maxf(tam.y, 1.0)
	var tan_fov := tan(deg_to_rad(cam.fov) * 0.5)
	var vivas: Array[Luz] = []
	var de_ambiente: Array[Luz] = []
	for l in _luces:
		var n := l.nodo
		if not n.is_inside_tree() or not n.is_visible_in_tree() or n.light_energy <= 0.001:
			# Que no se quede dibujada con la última energía que tuvo.
			if l.copiada and not l.a_cero:
				RenderingServer.light_set_param(l.base, RenderingServer.LIGHT_PARAM_ENERGY, 0.0)
				l.a_cero = true
			continue
		var p := n.global_position
		l.alcance = alcance_util(n.light_energy, n.omni_attenuation, n.omni_range, ajuste.umbral)
		if _fuera(planos, p, l.alcance):
			continue
		l.coste = pantalla_cubierta(l.alcance, ojo.distance_to(p), tan_fov, aspecto)
		l.valor = n.light_energy * l.importancia * l.coste
		if l.ambiente:
			de_ambiente.append(l)
		else:
			vivas.append(l)
	var usado := _repartir_grupo(de_ambiente, ajuste.presupuesto * PARTE_AMBIENTE, delta)
	_repartir_grupo(vivas, ajuste.presupuesto - usado, delta)
	_repartir_sombras(vivas, ajuste.sombras)


## Reparte `presupuesto` entre esas luces, las dibuja y devuelve lo que gastan.
func _repartir_grupo(grupo: Array[Luz], presupuesto: float, delta: float) -> float:
	var valores := PackedFloat32Array()
	var costes := PackedFloat32Array()
	for l in grupo:
		valores.append(l.valor)
		costes.append(l.coste)
	var pesos := repartir(valores, costes, presupuesto)
	var usado := 0.0
	for i in grupo.size():
		var l := grupo[i]
		# Un fogonazo recién nacido sale ya con su fuerza: dura muy poco.
		l.peso = pesos[i] if l.peso < 0.0 else move_toward(l.peso, pesos[i], VELOCIDAD * delta)
		_dibujar(l)
		if l.peso > 0.0:
			usado += l.coste
			encendidas += 1
	gastado += usado
	return minf(usado, presupuesto)


static func _fuera(planos: Array[Plane], p: Vector3, radio: float) -> bool:
	for plano in planos:
		if plano.distance_to(p) > radio:
			return true
	return false


func _dibujar(l: Luz) -> void:
	var n := l.nodo
	if l.peso <= 0.0:
		RenderingServer.instance_set_visible(n.get_instance(), false)
		l.oculta = true
		return
	if l.oculta:
		RenderingServer.instance_set_visible(n.get_instance(), true)
		l.oculta = false
	_copiar(l, n.light_energy * l.peso, l.alcance)


## Pone la luz propia del gestor como está su nodo, con esa energía y alcance.
func _copiar(l: Luz, energia: float, alcance: float) -> void:
	var n := l.nodo
	if not l.copiada:
		l.copiada = true
		l.base = RenderingServer.omni_light_create()
		for p in Light3D.PARAM_MAX:
			RenderingServer.light_set_param(l.base, p, n.get_param(p))
		RenderingServer.light_set_negative(l.base, n.light_negative)
		RenderingServer.light_set_cull_mask(l.base, n.light_cull_mask)
		RenderingServer.light_set_bake_mode(l.base, n.light_bake_mode as RenderingServer.LightBakeMode)
		RenderingServer.light_set_shadow(l.base, n.shadow_enabled)
		RenderingServer.light_set_shadow_caster_mask(l.base, n.shadow_caster_mask)
		RenderingServer.light_set_reverse_cull_face_mode(l.base, n.shadow_reverse_cull_face)
		RenderingServer.light_set_distance_fade(l.base, n.distance_fade_enabled, n.distance_fade_begin, n.distance_fade_shadow, n.distance_fade_length)
		RenderingServer.light_omni_set_shadow_mode(l.base, n.omni_shadow_mode as RenderingServer.LightOmniShadowMode)
		if n.light_projector:
			RenderingServer.light_set_projector(l.base, n.light_projector.get_rid())
		RenderingServer.instance_set_base(n.get_instance(), l.base)
	RenderingServer.light_set_color(l.base, n.light_color)
	RenderingServer.light_set_param(l.base, RenderingServer.LIGHT_PARAM_ENERGY, energia)
	l.a_cero = false
	var antes := l.alcance_puesto
	if alcance > antes or alcance < antes * (1.0 - HOLGURA_ALCANCE):
		# Al crecer se pasa un poco, para no repetirlo en el fotograma siguiente.
		l.alcance_puesto = alcance if antes < 0.0 or alcance < antes else alcance * (1.0 + HOLGURA_ALCANCE)
		RenderingServer.light_set_param(l.base, RenderingServer.LIGHT_PARAM_RANGE, l.alcance_puesto)


static func _borrar_base(l: Luz) -> void:
	if l.base.is_valid():
		RenderingServer.free_rid(l.base)
	l.base = RID()
	l.copiada = false
	l.alcance_puesto = -1.0


## Sin repartir: la luz se dibuja tal cual dice su nodo.
func _soltar(l: Luz) -> void:
	var n := l.nodo
	if l.oculta:
		RenderingServer.instance_set_visible(n.get_instance(), n.is_visible_in_tree())
		l.oculta = false
	if l.copiada:
		l.alcance_puesto = -1.0  # el exacto
		_copiar(l, n.light_energy, n.omni_range)
	if l.sombra:
		RenderingServer.light_set_shadow(l.base, n.shadow_enabled)
		l.sombra = false
	l.peso = -1.0


## Sombra para las `cuantas` que más se notan. Una luz que ya la tiene la
## conserva mientras viva, para que no salte de una a otra.
func _repartir_sombras(vivas: Array[Luz], cuantas: int) -> void:
	var libres := cuantas
	for l in _luces:
		if l.sombra and (cuantas == 0 or not l in vivas or l.peso <= 0.0):
			RenderingServer.light_set_shadow(l.base, l.nodo.shadow_enabled)
			l.sombra = false
		elif l.sombra:
			libres -= 1
	while libres > 0:
		var mejor: Luz = null
		for l in vivas:
			if not l.sombra and l.peso > 0.0 and l.importancia >= 1.0 and (mejor == null or l.valor > mejor.valor):
				mejor = l
		if mejor == null:
			return
		RenderingServer.light_set_param(mejor.base, RenderingServer.LIGHT_PARAM_SHADOW_NORMAL_BIAS, maxf(mejor.nodo.shadow_normal_bias, MARGEN_SOMBRA))
		RenderingServer.light_set_shadow(mejor.base, true)
		mejor.sombra = true
		libres -= 1
