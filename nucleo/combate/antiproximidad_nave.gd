## Una antiproximidad: dispara sola a los torpedos enemigos que tiene a su alcance y en su arco.
class_name AntiproximidadNave
extends MontajeArma

## Grados por segundo a los que gira.
const GIRO := 400.0


func paso(delta: float, a_oscuras: bool) -> void:
	espera = maxf(espera - delta, 0.0)
	var blanco: Torpedo = null if a_oscuras else _torpedo_cercano()
	if blanco == null:
		apuntar(null, GIRO, delta, true)
		return
	# Cada antiproximidad que cubre el torpedo tira una vez.
	var clave := get_instance_id()
	if not blanco.tiradas.has(clave):
		blanco.tiradas[clave] = true
		if randf() < arma.prob_derribo_torpedo:
			var actual := blanco.global_position.distance_to(arm.nave.global_position)
			blanco.programar_derribo(arm.nave, randf_range(arm.caja.size.z * 0.5 + 10.0, maxf(actual - 5.0, arm.caja.size.z * 0.5 + 15.0)))
	var tiempo: float = anc.global_position.distance_to(blanco.global_position) / arma.proyectil.velocidad
	var punto: Vector3 = blanco.global_position + blanco.velocidad() * tiempo
	apuntar(punto, GIRO, delta, true)
	if espera <= 0.0:
		espera = 60.0 / arma.cadencia
		var boca: Vector3 = pieza.global_position if pieza else anc.global_position
		var dir := dispersar((punto - boca).normalized(), arma.dispersion_grados)
		boca += dir * 0.8 * clampf(arm.caja.size.z / 60.0, 0.3, 3.0)
		arm.disparo(arma, boca, dir, true)
		arm.segundos_sin_disparar = 0.0
		# Con una luz corta que alumbra el casco junto a la boca, y abre la
		# niebla (biblia: la antiproximidad delata al disparar).
		EfectosArmas.fogonazo(arm.mundo(), boca, 2.0, arm.color().lerp(Color(1.0, 0.8, 0.4), 0.5), arma.luz_fogonazo * 2.0, 0.12, 24.0, dir, 0.0, true)


func _torpedo_cercano() -> Torpedo:
	var mejor: Torpedo = null
	var mejor_d := INF
	for n in arm.torpedos_cerca():
		var tor := n as Torpedo
		if tor == null or tor.bando == arm.bando:
			continue
		var d := tor.global_position.distance_to(anc.global_position)
		if d < arma.alcance_max and d < mejor_d and en_arco(tor.global_position):
			mejor = tor
			mejor_d = d
	return mejor
