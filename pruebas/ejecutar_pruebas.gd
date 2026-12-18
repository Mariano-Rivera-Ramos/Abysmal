## Pruebas de los datos base. Uso:
## godot --headless --path . -s res://pruebas/ejecutar_pruebas.gd
extends SceneTree

var _fallos := 0
var _total := 0


func _init() -> void:
	_prueba_diseno_valido()
	_prueba_diseno_invalido()
	_prueba_firma_por_estado()
	_prueba_eco_y_amortiguacion()
	_prueba_caida_con_distancia()
	_prueba_procesador_modelo()
	_prueba_perfiles()
	print("\n%d de %d comprobaciones pasaron." % [_total - _fallos, _total])
	quit(1 if _fallos > 0 else 0)


func _comprobar(condicion: bool, descripcion: String) -> void:
	_total += 1
	if condicion:
		print("  ok   ", descripcion)
	else:
		_fallos += 1
		print("  FALLA ", descripcion)


func _diseno() -> DisenoNave:
	return load("res://datos/cascos/diseno_vigia_carmesi.tres")


func _estado(nombre: String) -> EstadoGemaDef:
	return load("res://datos/estados_gema/%s.tres" % nombre)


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


func _prueba_procesador_modelo() -> void:
	print("Importador de modelos")
	var raiz := Node3D.new()
	raiz.name = "Vigia"
	var casco := MeshInstance3D.new()
	casco.name = "casco"
	raiz.add_child(casco)
	var anc := Node3D.new()
	anc.name = "anc_torreta_01"
	anc.position = Vector3(0, 1, 0)
	casco.add_child(anc)
	var raro := Node3D.new()
	raro.name = "anc_volador_01"
	raiz.add_child(raro)
	var gema := MeshInstance3D.new()
	gema.name = "gema_faro"
	raiz.add_child(gema)
	var mov := Node3D.new()
	mov.name = "mov_torreta_01"
	raiz.add_child(mov)
	var informe := ProcesadorModelo.procesar(raiz)
	_comprobar(informe.anclajes == 1, "reconoce un anclaje válido")
	_comprobar(informe.avisos.size() == 1, "avisa del anclaje con tipo desconocido")
	_comprobar(informe.gemas == 1 and gema.material_override != null, "asigna el material de gema")
	_comprobar(mov.is_in_group(&"moviles"), "marca las piezas móviles")
	var anclajes := CascoDef.leer_anclajes_de_escena(raiz)
	_comprobar(anclajes.size() == 1 and anclajes[0].tipo == Tipos.TipoAnclaje.TORRETA, "el casco lee el anclaje como torreta")
	_comprobar(anclajes.size() == 1 and anclajes[0].posicion.is_equal_approx(Vector3(0, 1, 0)), "con su posición relativa al modelo")
	var gemas := AplicadorGemas.buscar_gemas(raiz)
	AplicadorGemas.aplicar_a_todas(raiz, load("res://datos/afinaciones/zafiro_hielo.tres"), _estado("danada"))
	_comprobar(gemas.size() == 1 and gema.get_instance_shader_parameter("grietas") == 0.8, "aplica el estado dañado a la gema")
	raiz.free()


func _prueba_perfiles() -> void:
	print("Perfiles de dificultad")
	var couch: PerfilDificultad = load("res://datos/dificultad/couch_general.tres")
	var abisal: PerfilDificultad = load("res://datos/dificultad/abisal.tres")
	_comprobar(couch.vision == Tipos.Vision.NIEBLA_CLASICA and not couch.ping_delata, "Couch General: niebla clásica y sin castigo por ping")
	_comprobar(abisal.vision == Tipos.Vision.CASI_NULA and abisal.criaturas_reaccionan_al_ruido, "Abisal: visión casi nula y todos los sistemas activos")
