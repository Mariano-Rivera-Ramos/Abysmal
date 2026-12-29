## Las órdenes de ataque de tu flota, como en Age of Empires: las elegidas se acercan a su
## objetivo hasta tenerlo a tiro, disparan y lo siguen si se mueve; las que no tienen orden
## disparan solas al enemigo visible más cercano, salvo en alto el fuego.
class_name OrdenesAtaque
extends RefCounted

## Distancia a la que se acerca el grupo para atacar, en fracción del alcance.
const ACERCARSE := 0.7
## Cada cuánto se revisan las persecuciones y el disparo automático (s).
const REVISION := 0.5
## Disparo automático al enemigo visible más cercano (la demostración lo apaga
## mientras dura el recorrido guiado).
var disparo_automatico := true
## Órdenes de ataque: nave -> objetivo marcado con el clic derecho.
var atacantes := {}
## Persecución de cada grupo que ataca: grupo -> {objetivo, donde}.
var _persecuciones := {}
## Naves que atacan fuera de su grupo porque desde su puesto en la formación no
## llegaban: nave -> dónde estaba el objetivo al mandarlas.
var _sueltas := {}
## Naves que disparan por su cuenta al más cercano (sin orden).
var _automaticas := {}
## Naves con alto el fuego: no disparan solas, ni al más cercano ni al objetivo
## marcado, hasta que se levante o reciban una orden de ataque.
var _alto_fuego := {}
var _espera := 0.0
## La batalla (escenas/base/combate.gd), de la que lee naves, grupos y enemigos a la vista.
var escena: Node


func _init(escena_: Node) -> void:
	escena = escena_


## `m` ya no está.
func olvidar_nave(m: MotorNave) -> void:
	for d: Dictionary in [atacantes, _sueltas, _automaticas, _alto_fuego]:
		d.erase(m)


func vaciar() -> void:
	for d: Dictionary in [atacantes, _persecuciones, _sueltas, _automaticas, _alto_fuego]:
		d.clear()


## Sin alto el fuego ni blancos elegidos: todas pueden volver a disparar solas.
func reiniciar_disparo() -> void:
	_automaticas.clear()
	_alto_fuego.clear()


## `m` recibe una orden a mano: deja de elegir blanco por su cuenta.
func quitar_automatica(m: MotorNave) -> void:
	_automaticas.erase(m)


## `m` se queda donde está: ya no busca su propio puesto de tiro.
func quitar_suelta(m: MotorNave) -> void:
	_sueltas.erase(m)


## La próxima revisión, sin esperar.
func revisar_ya() -> void:
	_espera = 0.0


func fuego_libre(activo: bool, lista: Array[MotorNave] = []) -> void:
	for m: MotorNave in (lista if not lista.is_empty() else escena.elegidas()):
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = escena.objetivo_de(arm)
		arm.fuego_libre = activo
		_automaticas.erase(m)


## ¿Tiene permiso para disparar? Con el disparo automático, sí mientras no esté
## en alto el fuego, aunque ahora mismo no tenga a nadie a tiro.
func puede_disparar(m: MotorNave) -> bool:
	if _alto_fuego.has(m):
		return false
	return disparo_automatico or ArmamentoNave.de(m.nave).fuego_libre


## Alto el fuego de esas naves (o levantarlo). Dura aunque se muevan: el
## disparo automático las salta. También anula los torpedos que esperaban a que
## la nave terminara de girar.
func alto_el_fuego(activo: bool, lista: Array[MotorNave]) -> void:
	for m in lista:
		var arm := ArmamentoNave.de(m.nave)
		_automaticas.erase(m)
		if activo:
			_alto_fuego[m] = true
			arm.fuego_libre = false
			arm.cancelar_torpedos_al_apuntar()
			continue
		_alto_fuego.erase(m)
		if atacantes.has(m) and ArmamentoNave.viva(atacantes[m]):
			arm.objetivo = atacantes[m]
			arm.fuego_libre = true
		elif not disparo_automatico:
			arm.objetivo = escena.objetivo_de(arm)
			arm.fuego_libre = true
	# Las que se quedan sin objetivo marcado buscan blanco ya, sin esperar.
	_espera = 0.0


## Botón y tecla de fuego: si alguna puede disparar, callan todas; si no, se
## levanta el alto el fuego.
func alternar_fuego() -> void:
	var lista: Array[MotorNave] = escena.elegidas()
	alto_el_fuego(lista.any(puede_disparar), lista)


## Las elegidas atacan a `objetivo`: se acercan hasta tenerlo a tiro, disparan
## y lo siguen si se mueve. Dura hasta la siguiente orden.
func atacar(objetivo: Node3D, marcha := GrupoFlota.SIGILO) -> void:
	if escena._automatico:
		escena.seleccion = escena.motores.duplicate()
	if escena.seleccion.is_empty() or objetivo == null:
		return
	soltar_objetivo(escena.seleccion)
	var g: GrupoFlota = escena.grupo_listo()
	g.cola.clear()
	g.poner_marcha(marcha)
	for m in g.motores:
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = objetivo
		arm.fuego_libre = true
		arm.orientar = false
		atacantes[m] = objetivo
		_automaticas.erase(m)
		_alto_fuego.erase(m)
	_persecuciones[g] = {"objetivo": objetivo, "donde": Vector3.INF, "intentos": 0}
	_perseguir(g)


## Quita el objetivo marcado a esas naves (dejan de disparar; el disparo
## automático vuelve a buscarles blanco).
func soltar_objetivo(lista: Array[MotorNave]) -> void:
	for m in lista:
		_sueltas.erase(m)
		if atacantes.has(m):
			atacantes.erase(m)
			ArmamentoNave.de(m.nave).fuego_libre = false
	for g in _persecuciones.keys():
		if not is_instance_valid(g) or not g.motores.any(func(m): return atacantes.has(m)):
			_persecuciones.erase(g)


## Alcance al que todas llegan con su arma principal (la torreta de más
## alcance de cada una).
static func alcance_de(lista: Array[MotorNave]) -> float:
	var a := INF
	for m in lista:
		var mejor := ArmamentoNave.de(m.nave).alcance_principal()
		if mejor > 0.0:
			a = minf(a, mejor)
	return a if a < INF else 500.0


## ¿Tiene `obj` al alcance de su arma principal, con algo de margen?
static func _a_tiro(m: MotorNave, obj: Node3D) -> bool:
	return MotorNave.distancia_plana(m.nave.global_position, obj.global_position) <= ArmamentoNave.de(m.nave).alcance_principal() * 0.95


## Dirección (en el plano) desde `en` hacia `pos`; al este si están encima.
static func _hacia_fuera(en: Vector3, pos: Vector3) -> Vector3:
	var d := pos - en
	d.y = 0.0
	return d.normalized() if d.length() >= 1.0 else Vector3.RIGHT


## Si alguna nave del grupo no tiene el objetivo a tiro, el grupo se acerca
## hasta ACERCARSE del alcance, mirando al objetivo. Si ya lo tienen todas, se
## queda donde está.
func _perseguir(g: GrupoFlota) -> void:
	var p: Dictionary = _persecuciones[g]
	var obj: Node3D = p.objetivo
	var en := obj.global_position
	p.donde = en
	var alcance := alcance_de(g.motores)
	var medio := MotorNave.centro_de(g.motores)
	var lejos := 0.0
	for m in g.motores:
		lejos = maxf(lejos, MotorNave.distancia_plana(m.nave.global_position, en))
	if lejos <= alcance * 0.9:
		if g.ocupado():
			g.mover_a(medio, g.rumbo)
		return
	var desde := _hacia_fuera(en, medio)
	var punto := en + desde * alcance * ACERCARSE
	g.mover_a(punto, MotorNave.rumbo_de(-desde))


## Una nave sola va a ACERCARSE de su alcance del objetivo, por su lado, y se
## queda mirándolo.
func _acercar_sola(m: MotorNave, obj: Node3D) -> void:
	var en := obj.global_position
	var desde := _hacia_fuera(en, m.nave.global_position)
	var punto := en + desde * ArmamentoNave.de(m.nave).alcance_principal() * ACERCARSE
	punto.y = m.nave.global_position.y
	var rumbo := MotorNave.rumbo_de(-desde)
	var ruta := RutasMapa.de(m.mapa).ruta(m.nave.global_position, punto, m.holgura()) if m.mapa else PackedVector3Array()
	if ruta.size() > 1:
		m.ir_por(ruta, rumbo)
	else:
		m.ir_a(punto, rumbo)
	_sueltas[m] = en


## Cada medio segundo: los grupos que atacan siguen a su objetivo y las naves
## sin orden disparan al enemigo visible más cercano que tengan a tiro.
func revisar(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0:
		return
	_espera = REVISION
	var sin_blanco: Array[MotorNave] = []
	for m in atacantes.keys():
		if not is_instance_valid(m):
			atacantes.erase(m)
		elif not ArmamentoNave.viva(atacantes[m]):
			sin_blanco.append(m)
	# Su objetivo se hundió: vuelven al disparo automático.
	soltar_objetivo(sin_blanco)
	for g in _persecuciones.keys():
		var p: Dictionary = _persecuciones[g]
		if not is_instance_valid(g) or g.motores.is_empty() or not ArmamentoNave.viva(p.objetivo):
			_persecuciones.erase(g)
			continue
		var obj: Node3D = p.objetivo
		var se_movio: float = MotorNave.distancia_plana(obj.global_position, p.donde)
		var alcance := alcance_de(g.motores)
		var lejanas: Array[MotorNave] = []
		for m in g.motores:
			if not _a_tiro(m, obj):
				lejanas.append(m)
		if se_movio > alcance * 0.15:
			p.intentos = 0
			_perseguir(g)
		elif not lejanas.is_empty() and not g.ocupado():
			if p.intentos == 0:
				p.intentos = 1
				_perseguir(g)
			else:
				# Ya se acercó y desde su puesto en la formación alguna sigue sin
				# llegar (formación muy abierta): esas salen y buscan su propio
				# puesto de tiro.
				for m in lejanas:
					g.quitar(m)
					_acercar_sola(m, obj)
	for m in _sueltas.keys():
		if not is_instance_valid(m) or not atacantes.has(m):
			_sueltas.erase(m)
			continue
		var obj: Node3D = atacantes[m]
		var donde: Vector3 = _sueltas[m]
		if MotorNave.distancia_plana(obj.global_position, donde) > 100.0 or (not _a_tiro(m, obj) and m.falta() < MotorNave.LLEGADA * 3):
			_acercar_sola(m, obj)
	if escena._automatico or not disparo_automatico:
		return
	var lista: Array[Node3D] = escena.enemigos_a_la_vista()
	for m: MotorNave in escena.motores:
		var arm := ArmamentoNave.de(m.nave)
		if _alto_fuego.has(m) or atacantes.has(m) or arm.orientar or (arm.fuego_libre and not _automaticas.has(m)):
			continue
		var mejor := MotorNave.mas_cercana(lista, m.nave.global_position, arm.alcance_principal())
		if mejor:
			arm.objetivo = mejor
			arm.fuego_libre = true
			_automaticas[m] = true
		elif _automaticas.has(m):
			arm.fuego_libre = false
			_automaticas.erase(m)
