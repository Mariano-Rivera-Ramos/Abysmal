## Lo que una nave capta de otra: las mismas reglas para la niebla del jugador
## (SistemaVision), los oídos de la IA (OidosBando), el medidor del HUD y los torpedos
## guiados. Quien necesite saber si una nave se oye o se ve lo pregunta aquí. Ver
## biblia/juego/sonar-y-vision.md#qué-capta-el-sonar.
class_name Percepcion
extends Object

## Segundos entre barridos del sonar pasivo.
const PERIODO_BARRIDO := 2.0
const ALCANCE_ESCUCHA := 1500.0
## Barridos sin oírla ni verla hasta perder el rastro.
const BARRIDOS_POR_PUNTO := 5
## Metros por segundo a partir de los que una nave se oye moverse.
const VELOCIDAD_RUIDOSA := 1.0
## Radio mínimo que abre cualquier luz reveladora (un fogonazo delata al que dispara).
const RADIO_MINIMO_LUZ := 50.0


# --- Sonar pasivo ---------------------------------------------------------------

## ¿La capta el sonar pasivo? Se mueve sin ir en sigilo, ha disparado en el último barrido
## o carga la superarma. Que algo estalle a su lado no la delata.
## `recorrido`: metros desde el barrido anterior; solo cuenta en lo que no tiene motor.
static func suena(u: Node3D, recorrido := 0.0) -> bool:
	return se_delata(u) or se_oye_mover(u, recorrido)


## Ha disparado en el último barrido (torretas, antiproximidad, torpedos o superarma) o la carga.
static func se_delata(u: Node3D) -> bool:
	var arm := ArmamentoNave.de(u)
	return arm != null and (arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO or arm.segundos_sin_disparar < PERIODO_BARRIDO)


## `recorrido`: como en suena().
static func se_oye_mover(u: Node3D, recorrido := 0.0) -> bool:
	var motor := MotorNave.de(u)
	if motor:
		return not motor.en_sigilo() and absf(motor.velocidad) > VELOCIDAD_RUIDOSA
	return recorrido / PERIODO_BARRIDO > VELOCIDAD_RUIDOSA


## Distancia de escucha desde la nave propia que mejor oye `pos`. La roca
## amortigua el sonido: detrás de una pared cuenta como más lejos
## (RocaBatalla.distancia_sonar). Un oído mejor (`oidos`, uno por nave)
## la acorta: se compara siempre con `alcance`.
static func distancia_escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> float:
	return escucha(propias, pos, alcance, oidos)[0]


## [distancia de escucha, posición de la nave propia que mejor oye `pos`].
static func escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> Array:
	var d := INF
	var puesto := Vector3.ZERO
	# Primero la que mejor oye: si oye sin roca, no hace falta mirar las demás.
	var orden := []  # [distancia sin roca, factor, posición]
	for i in propias.size():
		var factor: float = oidos[i] if i < oidos.size() else 1.0
		orden.append([propias[i].distance_to(pos) / factor, factor, propias[i]])
	orden.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for o: Array in orden:
		if o[0] >= d:
			break
		var suya: float = RocaBatalla.distancia_sonar(o[2], pos, alcance * o[1]) / o[1]
		if suya < d:
			d = suya
			puesto = o[2]
	return [d, puesto]


## Cuánto más lejos oye esa nave por su sonar (1 = lo normal).
static func oido_de(u: Node3D) -> float:
	var arm := ArmamentoNave.de(u)
	return arm.mult_escucha if arm else 1.0


# --- Vista ----------------------------------------------------------------------

## Radio de visión de esa nave. Sin energía, en Línea se apagan sus luces y casi no ve.
static func radio_vision(u: Node3D, perfil: PerfilDificultad) -> float:
	var r := float(u.get_meta(SistemaVision.META_RADIO)) if u.has_meta(SistemaVision.META_RADIO) else perfil.radio_vision
	var arm := ArmamentoNave.de(u)
	if perfil.vision == Tipos.Vision.CASI_NULA and arm and arm.sin_energia():
		r *= 0.3
	return r


## Lo que alumbran ahora las luces reveladoras, para cualquier bando: [posición, radio].
static func luces(arbol: SceneTree, perfil: PerfilDificultad) -> Array:
	var lista := []
	for l in arbol.get_nodes_in_group(SistemaVision.GRUPO_LUZ):
		var luz := l as OmniLight3D
		if luz == null or not luz.is_visible_in_tree() or luz.light_energy <= 0.01:
			continue
		# Ni el fogonazo más pequeño pasa sin verse: disparar delata.
		var fuerza := clampf(luz.light_energy / 2.0, 0.0, 1.0)
		lista.append([luz.global_position, maxf(luz.omni_range * perfil.revelado_por_luz, RADIO_MINIMO_LUZ) * sqrt(fuerza)])
	for d in SistemaVision.destellos_vivos():
		lista.append([d[0], maxf(float(d[1]) * perfil.revelado_por_luz, RADIO_MINIMO_LUZ)])
	return lista


## Naves con casco que tapan la vista a `bando`: las que no son suyas. Los
## pecios no cuentan (son decorado) y las aliadas tampoco.
static func cascos_que_tapan(unidades: Array, bando: int) -> Array[ArmamentoNave]:
	var lista: Array[ArmamentoNave] = []
	for u: Node3D in unidades:
		var arm := ArmamentoNave.de(u)
		if arm and SistemaVision.bando_de(u) != bando:
			lista.append(arm)
	return lista


## ¿El casco corta en planta la línea a-b? No tapa a quien está dentro de él.
static func casco_tapa(arm: ArmamentoNave, a: Vector3, b: Vector3) -> bool:
	var inv := arm.nave.global_transform.affine_inverse()
	var y := arm.caja.get_center().y
	var la := inv * a
	var lb := inv * b
	la.y = y
	lb.y = y
	return not arm.caja.has_point(la) and arm.caja.intersects_segment(la, lb) != null
