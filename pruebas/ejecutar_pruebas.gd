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
	_prueba_prefijos_forja()
	_prueba_modelo_ascua()
	_prueba_modelo_martillo()
	_prueba_modelo_crisol()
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


func _prueba_prefijos_forja() -> void:
	print("Prefijos y anclajes nuevos (Forja)")
	var raiz := Node3D.new()
	for nombre in ["anc_antiprox_01", "anc_aliento_01", "anc_purga_01", "anc_escudo_01"]:
		var n := Node3D.new()
		n.name = nombre
		raiz.add_child(n)
	var mallas := {}
	for nombre in ["brasa_chimeneas", "luz_casco", "tobera_motores"]:
		var m := MeshInstance3D.new()
		m.name = nombre
		raiz.add_child(m)
		mallas[nombre] = m
	var informe := ProcesadorModelo.procesar(raiz)
	_comprobar(informe.anclajes == 4 and informe.avisos.is_empty(), "reconoce antiprox, aliento, purga y escudo")
	var tipos := CascoDef.leer_anclajes_de_escena(raiz).map(func(a): return a.tipo)
	_comprobar(tipos == [Tipos.TipoAnclaje.ANTIPROX, Tipos.TipoAnclaje.ALIENTO, Tipos.TipoAnclaje.PURGA, Tipos.TipoAnclaje.ESCUDO], "con su tipo correcto")
	_comprobar(mallas.brasa_chimeneas.is_in_group(LucesNave.GRUPO_BRASAS), "brasa_ va al grupo brasas")
	_comprobar(mallas.luz_casco.is_in_group(LucesNave.GRUPO_LUCES), "luz_ va al grupo luces")
	_comprobar(mallas.tobera_motores.is_in_group(LucesNave.GRUPO_TOBERAS), "tobera_ va al grupo toberas")
	raiz.free()


func _contar(lista: Array, tipo: Tipos.TipoAnclaje) -> int:
	return lista.filter(func(a): return a.tipo == tipo).size()


func _prueba_modelo_ascua() -> void:
	print("Modelo de la Ascua")
	var casco: CascoDef = load("res://datos/cascos/forja/ascua.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 1, "1 torreta")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TUBO_PROA) == 2, "2 tubos de torpedos")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 2, "2 antiproximidad")
	_comprobar(_contar(a, Tipos.TipoAnclaje.PURGA) >= 1, "al menos una salida de purga")
	_comprobar(_contar(a, Tipos.TipoAnclaje.NUCLEO) == 1 and _contar(a, Tipos.TipoAnclaje.ESCUDO) == 1, "núcleo y escudo")
	var tubo := casco.buscar_anclaje("anc_tubo_01")
	var motor := casco.buscar_anclaje("anc_motor_01")
	_comprobar(tubo != null and motor != null and tubo.posicion.z < -4.0 and motor.posicion.z > 6.0, "la proa mira a -Z y la popa a +Z")
	var errores := (load("res://datos/cascos/forja/diseno_ascua.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var gemas := AplicadorGemas.buscar_gemas(nave)
	_comprobar(gemas.size() == 3, "3 gemas conductoras: torreta, motor y sensor (%d)" % gemas.size())
	var luces := LucesNave.buscar(nave, LucesNave.GRUPO_LUCES)
	_comprobar(not luces.is_empty() and not LucesNave.buscar(nave, LucesNave.GRUPO_BRASAS).is_empty() and not LucesNave.buscar(nave, LucesNave.GRUPO_TOBERAS).is_empty(), "tiene luces, brasas y toberas")
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 0.0)
	var mat := luces[0].get_surface_override_material(0) as StandardMaterial3D
	_comprobar(mat != null and mat.emission_energy_multiplier == 0.0, "las luces se pueden apagar")
	var otra := casco.modelo.instantiate()
	var mat_otra := LucesNave.buscar(otra, LucesNave.GRUPO_LUCES)[0].mesh.surface_get_material(0) as StandardMaterial3D
	_comprobar(mat_otra.emission_energy_multiplier > 0.0, "apagar una nave no apaga a las demás")
	var moviles := 0
	for n in CascoDef._todos_los_nodos(nave):
		if n.is_in_group(&"moviles"):
			moviles += 1
	_comprobar(moviles >= 3, "la torreta de bola y las antiproximidad son móviles (%d)" % moviles)
	nave.free()
	otra.free()


func _prueba_modelo_crisol() -> void:
	print("Modelo del Crisol")
	var casco: CascoDef = load("res://datos/cascos/forja/crisol.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.ALIENTO) == 1, "1 Aliento de Batis")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 2, "2 torretas (triple delante, doble en la popa)")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 8, "8 antiproximidad (4 por lado)")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TUBO_PROA) == 0, "sin torpedos")
	_comprobar(_contar(a, Tipos.TipoAnclaje.PURGA) >= 4, "varias salidas de purga")
	var aliento := casco.buscar_anclaje("anc_aliento_01")
	var mas_adelante := a.all(func(x): return x.posicion.z >= aliento.posicion.z)
	_comprobar(aliento != null and mas_adelante, "el Aliento está en la punta de la proa")
	var errores := (load("res://datos/cascos/forja/diseno_crisol.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var gemas := AplicadorGemas.buscar_gemas(nave)
	_comprobar(gemas.size() > 3, "lleva más gemas conductoras que la Ascua (%d)" % gemas.size())
	var largo := 0.0
	for n in CascoDef._todos_los_nodos(nave):
		if n is MeshInstance3D:
			largo = maxf(largo, (n as MeshInstance3D).get_aabb().size.z)
	_comprobar(largo > 170.0 and largo < 200.0, "mide unos 180 m (%.0f)" % largo)
	nave.free()


func _prueba_modelo_martillo() -> void:
	print("Modelo del Martillo")
	var casco: CascoDef = load("res://datos/cascos/forja/martillo.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 2, "2 torretas dobles")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TUBO_PROA) == 2, "2 tubos de torpedos")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 4, "4 antiproximidad (2 por lado)")
	var t1 := casco.buscar_anclaje("anc_torreta_01")
	var t2 := casco.buscar_anclaje("anc_torreta_02")
	_comprobar(t1 != null and t2 != null and t1.posicion.z < 0.0 and t2.posicion.z > 0.0, "una torreta a proa y otra a popa")
	var errores := (load("res://datos/cascos/forja/diseno_martillo.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var largo := 0.0
	for n in CascoDef._todos_los_nodos(nave):
		if n is MeshInstance3D:
			largo = maxf(largo, (n as MeshInstance3D).get_aabb().size.z)
	_comprobar(largo > 55.0 and largo < 70.0, "mide unos 60 m (%.0f)" % largo)
	nave.free()
