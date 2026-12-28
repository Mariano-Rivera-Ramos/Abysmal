## Fichas de las naves y cuánto se oyen.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_diseno_valido()
	_prueba_diseno_invalido()
	_prueba_firma_por_estado()
	_prueba_eco_y_amortiguacion()
	_prueba_caida_con_distancia()


func _prueba_diseno_valido() -> void:
	print("Diseño de ejemplo")
	var errores := _diseno().validar()
	_comprobar(errores.is_empty(), "el Vigía carmesí es válido %s" % [errores])


func _prueba_diseno_invalido() -> void:
	print("Validación")
	var d: DisenoNave = _diseno().duplicate(true)
	# La gema-faro necesita grado GEMA: con una esquirla no debe valer.
	d.asignaciones[0].gema = load("res://datos/gemas/esquirla_fumarola.tres")
	var errores := d.validar()
	_comprobar(errores.size() == 1, "detecta una gema de grado insuficiente")
	var mala := AsignacionModulo.new()
	mala.anclaje_id = "anc_no_existe"
	mala.modulo = load("res://datos/modulos/motor_gema.tres")
	mala.gema = load("res://datos/gemas/gema_fumarola.tres")
	d.asignaciones.append(mala)
	_comprobar(d.validar().size() == 2, "detecta un anclaje que no existe")


func _prueba_firma_por_estado() -> void:
	print("Firma según el estado de las gemas")
	var d := _diseno()
	var apagada := d.calcular_ruido(0.0, _estado("apagada"))
	var normal := d.calcular_ruido(0.0, _estado("funcionando"))
	var sobre := d.calcular_ruido(0.0, _estado("sobrecargada"))
	_comprobar(apagada < normal and normal < sobre, "ruido: apagada < funcionando < sobrecargada (%.1f, %.1f, %.1f)" % [apagada, normal, sobre])
	_comprobar(is_equal_approx(apagada, 3.0 + 2.0), "con gemas apagadas solo suena el casco y el motor (%.1f)" % apagada)
	var rapido := d.calcular_ruido(1.0, _estado("funcionando"))
	_comprobar(is_equal_approx(rapido - normal, 20.0), "acelerar suma el ruido de la curva de velocidad")
	var luz_apagada := d.calcular_luz(_estado("apagada"))
	var luz_normal := d.calcular_luz(_estado("funcionando"))
	_comprobar(luz_apagada < luz_normal, "las gemas apagadas no brillan (%.1f < %.1f)" % [luz_apagada, luz_normal])
	var solo_faro := {"anc_sensor_01": _estado("sobrecargada")}
	var mixto := d.calcular_ruido(0.0, _estado("funcionando"), solo_faro)
	_comprobar(mixto > normal and mixto < sobre, "se puede sobrecargar una sola gema")


func _prueba_eco_y_amortiguacion() -> void:
	print("Eco de resonancia")
	var d: DisenoNave = _diseno().duplicate(true)
	var eco := d.calcular_eco()
	for asig in d.asignaciones:
		asig.modulo = asig.modulo.duplicate()
		asig.modulo.amortiguacion = 0.9
	_comprobar(d.calcular_eco() < eco, "amortiguar las gemas baja el eco (Silente)")
	var ruido_amortiguado := d.calcular_ruido(0.0, _estado("funcionando"))
	_comprobar(ruido_amortiguado < _diseno().calcular_ruido(0.0, _estado("funcionando")), "amortiguar las gemas baja el ruido")


func _prueba_caida_con_distancia() -> void:
	print("Caída con la distancia")
	var canon: ArmaDef = load("res://datos/armas/canon_ligero.tres")
	var dano_max := canon.proyectil.dano
	_comprobar(is_equal_approx(canon.dano_a_distancia(0.0), dano_max), "daño completo a quemarropa")
	_comprobar(is_equal_approx(canon.dano_a_distancia(canon.alcance_max), dano_max * 0.4), "40 % del daño al alcance máximo")
	_comprobar(canon.dano_a_distancia(canon.alcance_max + 1.0) == 0.0, "sin daño fuera de alcance")
	_comprobar(canon.radio_luz_a_distancia(canon.alcance_max) < canon.radio_luz_a_distancia(0.0), "el impacto lejano ilumina menos área")
	_comprobar(canon.duracion_luz_a_distancia(canon.alcance_max) < canon.duracion_luz_a_distancia(0.0), "el impacto lejano ilumina menos tiempo")
	_comprobar(canon.luz_fogonazo > 0.0, "el fogonazo de disparo es fijo: no depende de la distancia")
