## Genera los datos de ejemplo en res://datos/ y el material de gema.
## Uso: godot --headless --path . -s res://herramientas/generar_datos_ejemplo.gd
extends SceneTree


func _init() -> void:
	_material_gema()
	var gemas := _gemas()
	var estados := _estados()
	var afin := _afinaciones()
	_dificultades()
	var casco := _casco_vigia()
	var modulos := _modulos()
	_diseno_vigia(casco, modulos, gemas, afin)
	print("Datos de ejemplo generados.")
	quit()


func _guardar(res: Resource, ruta: String) -> Resource:
	var err := ResourceSaver.save(res, ruta, ResourceSaver.FLAG_CHANGE_PATH)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [ruta, err])
	# Así los recursos que lo usen lo referencian como archivo externo.
	res.take_over_path(ruta)
	return res


func _curva(inicio: float, fin: float) -> Curve:
	var c := Curve.new()
	# Por defecto una Curve va de 0 a 1; el ruido necesita valores mayores.
	c.max_value = maxf(1.0, maxf(inicio, fin))
	c.add_point(Vector2(0.0, inicio))
	c.add_point(Vector2(1.0, fin))
	return c


func _material_gema() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://nucleo/gemas/gema.gdshader")
	_guardar(m, "res://nucleo/gemas/gema_material.tres")


func _gema(nombre: String, grado: Tipos.GradoGema, potencia: float, ruido: float, luz: float, eco: float, lore: String) -> GemaDef:
	var g := GemaDef.new()
	g.nombre = nombre
	g.grado = grado
	g.potencia_base = potencia
	g.ruido_por_potencia = ruido
	g.luz_por_potencia = luz
	g.eco_resonancia = eco
	g.lore = lore
	return g


func _gemas() -> Dictionary:
	var d := {}
	d.esquirla = _guardar(_gema("Esquirla de fumarola", Tipos.GradoGema.ESQUIRLA, 4.0, 1.0, 0.8, 0.6,
		"Fragmento arrancado de las paredes de una fumarola."), "res://datos/gemas/esquirla_fumarola.tres")
	d.gema = _guardar(_gema("Gema de fumarola", Tipos.GradoGema.GEMA, 10.0, 1.0, 1.0, 1.0,
		"Gema en bruto de una fumarola madura. Las gemas en bruto solo nacen en las fumarolas."), "res://datos/gemas/gema_fumarola.tres")
	d.titan = _guardar(_gema("Gema de titán", Tipos.GradoGema.GEMA_TITAN, 25.0, 0.8, 1.2, 2.5,
		"Gema de fumarola que un titán acumuló y transformó durante siglos, como una perla."), "res://datos/gemas/gema_titan.tres")
	d.nucleo = _guardar(_gema("Núcleo de titán", Tipos.GradoGema.NUCLEO, 100.0, 1.5, 1.5, 6.0,
		"Tallado del corazón de un titán. Solo el Arca puede usarlo."), "res://datos/gemas/nucleo_titan.tres")
	return d


func _estado(e: Tipos.EstadoGema, pot: float, ruido: float, luz: float, emision: float, pulso: float, parpadeo: float, grietas: float) -> EstadoGemaDef:
	var s := EstadoGemaDef.new()
	s.estado = e
	s.mult_potencia = pot
	s.mult_ruido = ruido
	s.mult_luz = luz
	s.intensidad_emision = emision
	s.velocidad_pulso = pulso
	s.parpadeo = parpadeo
	s.grietas = grietas
	return s


func _estados() -> Dictionary:
	var d := {}
	d.apagada = _guardar(_estado(Tipos.EstadoGema.APAGADA, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), "res://datos/estados_gema/apagada.tres")
	d.funcionando = _guardar(_estado(Tipos.EstadoGema.FUNCIONANDO, 1.0, 1.0, 1.0, 2.0, 0.5, 0.0, 0.0), "res://datos/estados_gema/funcionando.tres")
	d.sobrecargada = _guardar(_estado(Tipos.EstadoGema.SOBRECARGADA, 1.6, 3.0, 2.5, 6.0, 2.5, 0.7, 0.0), "res://datos/estados_gema/sobrecargada.tres")
	d.danada = _guardar(_estado(Tipos.EstadoGema.DANADA, 0.6, 1.8, 0.8, 1.2, 0.8, 0.9, 0.8), "res://datos/estados_gema/danada.tres")
	return d


func _afinaciones() -> Dictionary:
	var d := {}
	var c := Afinacion.new()
	c.nombre = "Carmesí"
	c.elemento = Tipos.Elemento.FUEGO
	c.color_emision = Color(0.95, 0.12, 0.08)
	c.color_secundario = Color(0.35, 0.05, 0.03)
	c.mult_pulso = 1.3
	c.filosofia = "Fuego: asalto y daño rápido. Sus fogonazos brillan y delatan."
	d.carmesi = _guardar(c, "res://datos/afinaciones/carmesi_fuego.tres")
	var z := Afinacion.new()
	z.nombre = "Zafiro"
	z.elemento = Tipos.Elemento.HIELO
	z.color_emision = Color(0.15, 0.4, 1.0)
	z.color_secundario = Color(0.05, 0.12, 0.35)
	z.mult_pulso = 0.7
	z.filosofia = "Hielo: control y desgaste. Frena y agrieta el blindaje con poca luz."
	d.zafiro = _guardar(z, "res://datos/afinaciones/zafiro_hielo.tres")
	return d


func _dificultades() -> void:
	var a := PerfilDificultad.new()
	a.nombre = "Couch General"
	a.descripcion = "Niebla de guerra clásica: cada unidad ve en un radio y lo explorado queda en el mapa."
	a.vision = Tipos.Vision.NIEBLA_CLASICA
	a.penalizacion_sin_arca = 0.2
	a.radio_vision = 450.0
	a.realce_lectura = 1.0
	a.penumbra_explorado = 0.5
	a.penumbra_sin_explorar = 0.12
	_guardar(a, "res://datos/dificultad/couch_general.tres")
	var b := PerfilDificultad.new()
	b.nombre = "Comandante"
	b.descripcion = "Línea de visión: las paredes de las trincheras y el relieve tapan la vista."
	b.vision = Tipos.Vision.LINEA_DE_VISION
	b.identificacion_progresiva = true
	b.ping_delata = true
	b.penalizacion_sin_arca = 0.5
	b.radio_vision = 650.0
	b.realce_lectura = 0.9
	b.penumbra_explorado = 0.5
	b.penumbra_sin_explorar = 0.12
	_guardar(b, "res://datos/dificultad/comandante.tres")
	var c := PerfilDificultad.new()
	c.nombre = "Abisal"
	c.descripcion = "Visión casi nula: solo el sonar, las bengalas y los disparos muestran algo."
	c.vision = Tipos.Vision.CASI_NULA
	c.identificacion_progresiva = true
	c.ping_delata = true
	c.gemas_pueden_fracturarse = true
	c.criaturas_reaccionan_al_ruido = true
	c.penalizacion_sin_arca = 1.0
	# Visión casi nula: cada nave ve lo que alumbran sus luces; nada se recuerda.
	c.radio_vision = 90.0
	c.recordar_explorado = false
	c.realce_lectura = 0.7
	c.penumbra_sin_explorar = 0.3
	c.revelado_por_luz = 1.0
	c.alcance_luz_propia = 1000.0
	_guardar(c, "res://datos/dificultad/abisal.tres")


func _anclaje(id: String, tipo: Tipos.TipoAnclaje, pos: Vector3, arco: float) -> Anclaje:
	var a := Anclaje.new()
	a.id = id
	a.tipo = tipo
	a.posicion = pos
	a.arco_grados = arco
	return a


func _casco_vigia() -> CascoDef:
	var c := CascoDef.new()
	c.nombre = "Vigía (provisional)"
	c.tonelaje = Tipos.Tonelaje.LIGERA
	c.subclase = "explorador"
	c.masa_toneladas = 180.0
	c.velocidad_max = 14.0
	c.giro_grados_s = 60.0
	c.anclajes = [
		_anclaje("anc_sensor_01", Tipos.TipoAnclaje.SENSOR, Vector3(0, 0, -4), 360.0),
		_anclaje("anc_motor_01", Tipos.TipoAnclaje.MOTOR, Vector3(0, 0, 3), 0.0),
		_anclaje("anc_torreta_01", Tipos.TipoAnclaje.TORRETA, Vector3(0, 1, 0), 270.0),
	]
	var f := FirmaSensorial.new()
	f.ruido_base = 3.0
	f.ruido_por_velocidad = _curva(0.0, 20.0)
	f.eco_base = 1.5
	f.huella = PackedStringArray(["casco circular", "pértiga frontal", "tonelaje ligero"])
	f.tamano_silueta = 18.0
	c.firma = f
	var ruta_modelo := "res://modelos/vigia_provisional.glb"
	if ResourceLoader.exists(ruta_modelo):
		c.modelo = load(ruta_modelo)
		c.actualizar_anclajes_desde_modelo()
	c.lore = "Explorador pequeño y circular con una pértiga frontal que sostiene la gema-faro."
	return _guardar(c, "res://datos/cascos/vigia_provisional.tres")


func _modulos() -> Dictionary:
	var d := {}
	var motor := ModuloDef.new()
	motor.nombre = "Motor de gema"
	motor.tipo = Tipos.TipoModulo.MOTOR
	motor.anclaje_compatible = Tipos.TipoAnclaje.MOTOR
	motor.ruido_mecanico = 2.0
	motor.energia = 25.0
	motor.energia_relativa = true
	motor.efecto = "El motor de serie. Velocidad base del casco."
	d.motor = _guardar(motor, "res://datos/modulos/motor_gema.tres")
	var faro := ModuloDef.new()
	faro.nombre = "Gema-faro"
	faro.tipo = Tipos.TipoModulo.SONAR
	faro.anclaje_compatible = Tipos.TipoAnclaje.SENSOR
	faro.nivel = 2
	faro.investigacion = "Casco II"
	faro.energia = 12.0
	faro.efecto = "Pértiga con una gran gema-faro: alumbra el agua delante, pero se ve de lejos."
	faro.grado_gema_minimo = Tipos.GradoGema.GEMA
	faro.luz_mecanica = 1.0
	faro.lore = "Emisor de sonar en la punta de la pértiga. Si hace ping, resuena y brilla."
	d.faro = _guardar(faro, "res://datos/modulos/gema_faro.tres")

	var obus := ProyectilDef.new()
	obus.nombre = "Obús ligero"
	obus.velocidad = 60.0
	obus.arco_grados = 20.0
	obus.dano = 40.0
	obus.radio_luz_impacto = 25.0
	obus.duracion_luz_impacto = 1.2
	obus = _guardar(obus, "res://datos/proyectiles/obus_ligero.tres")
	var torpedo := ProyectilDef.new()
	torpedo.nombre = "Torpedo"
	torpedo.velocidad = 25.0
	torpedo.guiado = Tipos.Guiado.POR_SONIDO
	torpedo.estela_luminosa = false
	torpedo.ruido_en_vuelo = 15.0
	torpedo.dano = 220.0
	torpedo.radio_luz_impacto = 40.0
	torpedo.duracion_luz_impacto = 2.0
	_guardar(torpedo, "res://datos/proyectiles/torpedo.tres")
	var bengala := ProyectilDef.new()
	bengala.nombre = "Bengala"
	bengala.velocidad = 30.0
	bengala.dano = 0.0
	bengala.es_bengala = true
	bengala.radio_luz_impacto = 120.0
	bengala.duracion_luz_impacto = 12.0
	bengala.duracion_brasa = 16.0
	_guardar(bengala, "res://datos/proyectiles/bengala.tres")

	var canon := ArmaDef.new()
	canon.nombre = "Cañón ligero"
	canon.montaje = Tipos.Montaje.TORRETA_GIRATORIA
	canon.arco_grados = 270.0
	canon.alcance_max = 900.0
	canon.cadencia = 8.0
	canon.proyectil = obus
	canon.grado_gema_minimo = Tipos.GradoGema.ESQUIRLA
	canon.ruido_disparo = 35.0
	canon.luz_fogonazo = 25.0
	canon.caida_dano = _curva(1.0, 0.4)
	canon.caida_radio_luz = _curva(1.0, 0.3)
	canon.caida_duracion_luz = _curva(1.0, 0.4)
	d.canon = _guardar(canon, "res://datos/armas/canon_ligero.tres")
	return d


func _asig(id: String, modulo: ModuloDef, gema: GemaDef) -> AsignacionModulo:
	var a := AsignacionModulo.new()
	a.anclaje_id = id
	a.modulo = modulo
	a.gema = gema
	return a


func _diseno_vigia(casco: CascoDef, m: Dictionary, g: Dictionary, af: Dictionary) -> void:
	var d := DisenoNave.new()
	d.nombre = "Vigía carmesí"
	d.casco = casco
	d.afinacion = af.carmesi
	d.asignaciones = [
		_asig("anc_sensor_01", m.faro, g.gema),
		_asig("anc_motor_01", m.motor, g.esquirla),
		_asig("anc_torreta_01", m.canon, g.esquirla),
	]
	_guardar(d, "res://datos/cascos/diseno_vigia_carmesi.tres")
