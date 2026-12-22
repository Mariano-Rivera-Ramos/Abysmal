## Prueba de movimiento y formaciones de la flota de la Forja en el mapa de
## prueba. Sin enemigos ni niebla: solo para ver cómo se siente mover la flota.
##
## Teclas:
##   Clic izquierdo       elegir nave (Mayús suma) · arrastrar = recuadro
##   Tab                  elegir toda la flota
##   Clic derecho         mover en sigilo (media velocidad; el sonar pasivo
##                        enemigo no la oye). Al llegar mira hacia donde iba
##   Doble clic derecho   mover a toda máquina (el segundo clic acelera la orden
##                        del primero; con Mayús, la última orden en cola)
##   Mayús + clic derecho otra orden en cola: la hace al terminar las que tiene
##                        (también con el arrastre)
##   Arrastrar derecho    con varias, traza el frente como en Total War: de
##                        izquierda a derecha miran hacia el fondo de la
##                        pantalla y de derecha a izquierda hacia la cámara; lo
##                        largo del arrastre es el ancho de la formación. Con
##                        una sola, va a donde empieza el arrastre y mira hacia
##                        el cursor (si empieza sobre ella, gira en el sitio)
##   1-5                  Escolta (X) · Cuña · Línea · Columna · Despliegue (la de antes)
##   + / -                más o menos separación
##   U                    sobremarcha sí / no: +30 % sobre toda máquina, 20 s
##                        como mucho; luego el motor se enfría (20 s) antes de
##                        poder volver a pedirla
##   G                    en formación / cada una a su puesto por su cuenta
##   T                    tamaño de flota: 5 · 10 · 20
##   L                    luz de trabajo sí / no         H  ocultar texto
##   Y                    arcos de tiro de las elegidas sí / no (todo lo que
##                        cubre cada arma principal, como en Total War; con
##                        varias elegidas, solo la zona que cubren)
##   Cámara: W A S D o flechas mueven, rueda = zoom, botón central = girar, F = ir a la selección.
##
## Las sombras de llegada y el camino de cada nave (con sus recodos y las
## órdenes en cola) solo se dibujan para las naves elegidas.
##
## Capturas: godot --path . res://escenas/prueba_movimiento.tscn -- --capturas=<carpeta>
extends Node3D

const ASCUA := preload("res://datos/cascos/forja/diseno_ascua.tres")
const MARTILLO := preload("res://datos/cascos/forja/diseno_martillo.tres")
const CRISOL := preload("res://datos/cascos/forja/diseno_crisol.tres")
## Composición de la flota por tamaño: [Crisol, Martillo, Ascua].
const FLOTAS := {5: [1, 1, 3], 10: [1, 3, 6], 20: [1, 7, 12]}
const SALIDA := Vector3(-1500, 0, 0)
const PLANO := 30.0
const SEPARACION_MIN := 40.0
const SEPARACION_MAX := 600.0
const COLOR_SELECCION := Color(1.0, 0.45, 0.2)
const COLOR_PUESTO := Color(0.35, 0.85, 1.0)
## Camino de las naves que van a toda máquina y en sobremarcha.
const COLOR_TODA := Color(1.0, 0.7, 0.3)
const COLOR_SOBREMARCHA := Color(1.0, 0.25, 0.2)

@onready var _mapa: Node3D = $MapaPrueba
@onready var _camara: Camera3D = $Pivote/Brazo/Camara
@onready var _pivote: Node3D = $Pivote
@onready var _brazo: Node3D = $Pivote/Brazo
@onready var _texto: Label = $Interfaz/Texto
@onready var _recuadro: Panel = $Interfaz/Recuadro

var motores: Array[MotorNave] = []
var grupos: Array[GrupoFlota] = []
var seleccion: Array[MotorNave] = []
var tipo := FormacionFlota.Tipo.ESCOLTA
var separacion := 160.0
var en_formacion := true
## Arcos de tiro de las naves elegidas (tecla Y).
var arcos_visibles := true
var _tamano := 5
var _distancia := 1400.0
var _girando := false
var _izq_desde: Variant = null
var _der_desde: Variant = null
var _der_pantalla := Vector2.ZERO
## El botón derecho se pulsó como segundo clic de un doble clic.
var _der_doble := false
var _anillos := {}
var _lineas: MeshInstance3D
var _mat_lineas: StandardMaterial3D
var _fantasmas: Array[MeshInstance3D] = []
var _arrastre_ancho := 0.0
var _luz: DirectionalLight3D
## Durante las capturas automáticas no se hace caso al ratón ni al teclado.
var _automatico := false
var _aviso := ""
var _aviso_t := 0.0
## Naves que no pudieron ir: su anillo sale en rojo un rato.
var _rojas := {}
var _mat_rojo: StandardMaterial3D
var _mat_sel: StandardMaterial3D


func _ready() -> void:
	_mapa.get_node("Atmosfera").camara = _camara
	# Las rutas se preparan al principio para que la primera orden no dé un tirón.
	RutasMapa.de(_mapa.get_node("Relieve"))
	_lineas = MeshInstance3D.new()
	_lineas.mesh = ImmediateMesh.new()
	_mat_lineas = _material(COLOR_PUESTO)
	_mat_lineas.vertex_color_use_as_albedo = true
	_mat_lineas.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_lineas)
	_recuadro.visible = false
	_mat_sel = _material(COLOR_SELECCION)
	_mat_rojo = _material(Color(1.0, 0.15, 0.1))
	# Luz de trabajo: en el abismo no se ve nada y aquí se viene a ver cómo se mueven.
	_luz = DirectionalLight3D.new()
	_luz.rotation_degrees = Vector3(-60, 30, 0)
	_luz.light_energy = 1.2
	_luz.light_color = Color(0.8, 0.9, 1.0)
	add_child(_luz)
	crear_flota(5)
	_aplicar_zoom()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capturas="):
			_capturar(a.get_slice("=", 1))


# --- Flota ----------------------------------------------------------------------

func crear_flota(n: int) -> void:
	Hundimiento.limpiar(self, 0)
	for m in motores:
		# Otro nombre ya, para que las nuevas puedan usar el suyo (el borrado
		# espera al final del fotograma).
		m.nave.name = "%s_borrada" % m.nave.name
		m.nave.queue_free()
		_anillos[m].queue_free()
	for g in grupos:
		g.queue_free()
	motores.clear()
	grupos.clear()
	seleccion.clear()
	_anillos.clear()
	_rojas.clear()
	_tamano = n
	var cuenta: Array = FLOTAS[n]
	var disenos: Array[DisenoNave] = []
	for i in cuenta[0]:
		disenos.append(CRISOL)
	for i in cuenta[1]:
		disenos.append(MARTILLO)
	for i in cuenta[2]:
		disenos.append(ASCUA)
	# Primero desordenadas, mirando al este; luego se forman.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in disenos.size():
		var p := SALIDA + Vector3(rng.randf_range(-250, 250), 0, rng.randf_range(-300, 300))
		motores.append(_nave(disenos[i], p))
	seleccion = motores.duplicate()
	RutasMapa.de(_mapa.get_node("Relieve")).preparar_holguras(motores.map(func(m: MotorNave) -> float: return m.holgura()))
	var g := _nuevo_grupo(motores)
	g.formar(motores, tipo, separacion)
	# Que empiecen ya en su puesto.
	var puestos := g.puestos_mundo()
	for i in g.motores.size():
		g.motores[i].nave.global_position = puestos[i]
		g.motores[i].nave.rotation.y = g.rumbo
	_pivote.position = g.centro


func _nave(diseno: DisenoNave, pos: Vector3) -> MotorNave:
	var n: Node3D = diseno.casco.modelo.instantiate()
	n.name = "%s %d" % [diseno.casco.nombre, motores.size() + 1]
	add_child(n)
	pos.y = PLANO + (10.0 if diseno == CRISOL else 0.0)
	n.position = pos
	n.rotation.y = -PI * 0.5
	var arm := ArmamentoNave.montar(n, diseno, 0)
	var m := MotorNave.montar(n, diseno.casco)
	arm.hundida.connect(_al_hundirse.bind(m))
	var anillo := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = m.radio * 1.05
	toro.outer_radius = m.radio * 1.05 + maxf(2.0, m.radio * 0.06)
	toro.rings = 48
	anillo.mesh = toro
	anillo.material_override = _mat_sel
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anillo)
	_anillos[m] = anillo
	m.mapa = _mapa.get_node("Relieve")
	return m


## Una nave propia se hunde: deja de poder elegirse y mandarse.
func _al_hundirse(_n: Node3D, m: MotorNave) -> void:
	motores.erase(m)
	seleccion.erase(m)
	_rojas.erase(m)
	if _anillos.has(m):
		_anillos[m].queue_free()
		_anillos.erase(m)
	for g in grupos.duplicate():
		g.quitar(m)
		if g.motores.is_empty():
			grupos.erase(g)
			g.queue_free()


func _nuevo_grupo(lista: Array[MotorNave]) -> GrupoFlota:
	# Las naves dejan su grupo anterior.
	for g in grupos.duplicate():
		for m in lista:
			g.quitar(m)
		if g.motores.is_empty():
			grupos.erase(g)
			g.queue_free()
	var g := GrupoFlota.new()
	g.en_formacion = en_formacion
	g.sin_ruta.connect(_avisar_sin_ruta)
	add_child(g)
	grupos.append(g)
	return g


## El grupo que tiene exactamente las naves elegidas, si lo hay.
func _grupo_exacto() -> GrupoFlota:
	for g in grupos:
		if g.motores.size() == seleccion.size() and seleccion.all(func(m): return m in g.motores):
			return g
	return null


## El grupo que tiene exactamente las naves elegidas, o uno nuevo con ellas.
func _grupo_de_seleccion() -> GrupoFlota:
	var exacto := _grupo_exacto()
	if exacto:
		return exacto
	var g := _nuevo_grupo(seleccion)
	g.formar(seleccion, tipo, separacion)
	return g


## Manda la selección a `punto`. Con `en_cola`, la orden va detrás de las que
## ya tiene el grupo (Mayús); sin ella, las borra y sale ya. `marcha`: sigilo o
## toda máquina (GrupoFlota.SIGILO / TODA).
func ordenar(punto: Vector3, rumbo := NAN, en_cola := false, marcha := GrupoFlota.TODA) -> void:
	if _automatico:
		seleccion = motores.duplicate()
	if seleccion.is_empty():
		return
	var g := _grupo_de_seleccion()
	g.en_formacion = en_formacion
	if g.tipo != tipo or not is_equal_approx(g.separacion, separacion):
		g.cambiar(tipo, separacion)
	if en_cola:
		g.encolar(punto, rumbo, marcha)
	else:
		g.cola.clear()
		g.mover_a(punto, rumbo, marcha)


## Doble clic: la orden que acaba de dar el primer clic pasa a toda máquina (la
## última en cola si se dio con Mayús). No se vuelve a buscar ruta.
func acelerar(en_cola := false) -> void:
	var g := _grupo_exacto()
	if g == null:
		return
	if en_cola and not g.cola.is_empty():
		g.cola[-1].marcha = GrupoFlota.TODA
	else:
		g.poner_marcha(GrupoFlota.TODA)


## Tecla U: enciende o apaga la sobremarcha de los grupos de las elegidas. Si
## alguna tiene el motor recalentado, no se enciende y se avisa.
func alternar_sobremarcha() -> void:
	var tocados: Array[GrupoFlota] = []
	for g in grupos:
		if seleccion.any(func(m): return m in g.motores):
			tocados.append(g)
	if tocados.is_empty():
		return
	var encender := not tocados.all(func(g): return g.sobremarcha)
	for g in tocados:
		if not g.poner_sobremarcha(encender) and encender:
			_aviso = "Motor recalentado: hay que esperar a que se enfríe para otra sobremarcha."
			_aviso_t = 4.0


## Estado de la sobremarcha de un grupo para el texto: encendida con los
## segundos que le quedan, enfriándose o lista.
func texto_sobremarcha(g: GrupoFlota) -> String:
	var queda := (1.0 - g.calor()) * MotorNave.CALOR_MAX
	if g.sobremarcha:
		return "SOBREMARCHA %.0f s" % queda
	if g.recalentado():
		return "motor recalentado, enfriando (%.0f s)" % (g.calor() * MotorNave.CALOR_MAX / MotorNave.ENFRIADO)
	if g.calor() > 0.0:
		return "sobremarcha lista (%.0f s)" % queda
	return "sobremarcha lista"


## Aviso de las naves que no caben por ningún camino (salen del grupo).
func _avisar_sin_ruta(fuera: Array[MotorNave]) -> void:
	if not fuera.is_empty():
		var nombres := fuera.map(func(m: MotorNave) -> String: return m.nave.name.get_slice(" ", 0))
		_aviso = "%s no %s por ningún camino: se %s donde %s." % [
			", ".join(nombres), "cabe" if fuera.size() == 1 else "caben",
			"queda" if fuera.size() == 1 else "quedan", "está" if fuera.size() == 1 else "están"]
		_aviso_t = 5.0
		for m in fuera:
			_rojas[m] = 5.0
		print(_aviso)


func poner_formacion(t: FormacionFlota.Tipo) -> void:
	tipo = t
	if _automatico:
		seleccion = motores.duplicate()
	if seleccion.is_empty():
		return
	var g := _grupo_de_seleccion()
	g.cambiar(tipo, separacion)


func poner_separacion(s: float) -> void:
	separacion = clampf(s, SEPARACION_MIN, SEPARACION_MAX)
	if not seleccion.is_empty():
		_grupo_de_seleccion().cambiar(tipo, separacion)


# --- Cada fotograma -------------------------------------------------------------

func _process(delta: float) -> void:
	_aviso_t = maxf(_aviso_t - delta, 0.0)
	for m in _rojas.keys():
		_rojas[m] -= delta
		if _rojas[m] <= 0.0:
			_rojas.erase(m)
	_camara_teclas(delta)
	_dibujar()
	_actualizar_texto()


func _camara_teclas(delta: float) -> void:
	var mover := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mover.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mover.z += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mover.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mover.x += 1
	if mover != Vector3.ZERO:
		_pivote.translate(mover.normalized() * 600.0 * delta * (_distancia / 600.0))


func _dibujar() -> void:
	# Con una sola nave elegida, todo el detalle; con varias, solo la zona que
	# cubren (las líneas de cada torreta se enredan).
	var detalle := seleccion.size() == 1
	for m in motores:
		var anillo: MeshInstance3D = _anillos[m]
		anillo.visible = m in seleccion or _rojas.has(m)
		anillo.material_override = _mat_rojo if _rojas.has(m) else _mat_sel
		anillo.global_position = m.nave.global_position + Vector3(0, -6, 0)
		ArcosTiro.mostrar(ArmamentoNave.de(m.nave), arcos_visibles and m in seleccion, detalle)
	var im: ImmediateMesh = _lineas.mesh
	im.clear_surfaces()
	var puntos := PackedVector3Array()
	var colores := PackedColorArray()
	# Solo de las naves elegidas: sus sombras de llegada (las de las órdenes en
	# cola, más tenues) y el camino de cada una, con sus recodos.
	var fantasmas: Array = []
	for g in grupos:
		var elegidas: Array[int] = []
		for i in g.motores.size():
			if g.motores[i] in seleccion:
				elegidas.append(i)
		if elegidas.is_empty():
			continue
		var activo := g.ocupado() or not g.cola.is_empty() \
				or g.motores.any(func(m): return m.falta() > MotorNave.LLEGADA * 2)
		if not activo:
			continue
		var finales := g.puestos_finales()
		var trazos := g.trazos()
		for i in elegidas:
			fantasmas.append([finales[i], g.rumbo_final, g.motores[i], 0.22])
			for orden in g.cola:
				if orden.puestos.size() == g.motores.size():
					fantasmas.append([orden.puestos[i], orden.rumbo, g.motores[i], 0.12])
			var r: PackedVector3Array = trazos[i]
			var col := Color(COLOR_SOBREMARCHA if g.sobremarcha else COLOR_TODA if g.marcha >= GrupoFlota.TODA else COLOR_PUESTO, 0.55)
			for k in range(1, r.size()):
				_linea(puntos, colores, r[k - 1], r[k], col)
			# Un punto en cada recodo, para leer por dónde gira.
			for k in range(1, r.size() - 1):
				_circulo(puntos, colores, r[k], 4.0, col)
	# Mientras se arrastra con el botón derecho: la flecha y los puestos.
	if _der_desde != null:
		var vista := _vista_arrastre(get_viewport().get_mouse_position())
		if not vista.is_empty():
			for i in vista.puestos.size():
				fantasmas.append([vista.puestos[i], vista.rumbo, vista.motores[i], 0.35])
			var desde: Vector3 = vista.centro
			var hasta: Vector3 = desde + MotorNave.dir_de(vista.rumbo) * maxf(_arrastre_ancho * 0.5, 80.0)
			_linea(puntos, colores, desde, hasta, COLOR_SELECCION)
			var lado := MotorNave.dir_de(vista.rumbo + PI * 0.5) * 25.0
			var atras := MotorNave.dir_de(vista.rumbo) * -35.0
			_linea(puntos, colores, hasta, hasta + atras + lado, COLOR_SELECCION)
			_linea(puntos, colores, hasta, hasta + atras - lado, COLOR_SELECCION)
	# Cada nave: una flecha por la proa, para leer rumbo y puesto desde lejos.
	for m in motores:
		var c := COLOR_SELECCION if m in seleccion else Color(1, 0.8, 0.6, 0.7)
		var proa := m.proa()
		var lado := proa.cross(Vector3.UP)
		var tam := maxf(m.radio, 22.0)
		var p := m.nave.global_position
		_linea(puntos, colores, p + proa * tam, p - proa * tam * 0.6 + lado * tam * 0.6, c)
		_linea(puntos, colores, p + proa * tam, p - proa * tam * 0.6 - lado * tam * 0.6, c)
		_linea(puntos, colores, p - proa * tam * 0.3, p - proa * tam * 0.6 + lado * tam * 0.6, c)
		_linea(puntos, colores, p - proa * tam * 0.3, p - proa * tam * 0.6 - lado * tam * 0.6, c)
	var tris := PackedVector3Array()
	var tris_col := PackedColorArray()
	for f in fantasmas:
		_sombra(tris, tris_col, puntos, colores, f[0], f[1], f[2], f[3])
	if tris.size() > 0:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat_lineas)
		for i in tris.size():
			im.surface_set_color(tris_col[i])
			im.surface_add_vertex(tris[i])
		im.surface_end()
	if puntos.size() > 0:
		im.surface_begin(Mesh.PRIMITIVE_LINES, _mat_lineas)
		for i in puntos.size():
			im.surface_set_color(colores[i])
			im.surface_add_vertex(puntos[i])
		im.surface_end()


func _linea(p: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, col: Color) -> void:
	a.y = PLANO - 4.0
	b.y = PLANO - 4.0
	p.append(a)
	p.append(b)
	c.append(col)
	c.append(col)


## Sombra de destino al estilo Total War: una flecha del largo y el ancho de la
## nave, donde quedará y mirando hacia donde mirará.
func _sombra(t: PackedVector3Array, tc: PackedColorArray, l: PackedVector3Array, lc: PackedColorArray,
		centro: Vector3, rumbo: float, m: MotorNave, alfa: float) -> void:
	var proa := MotorNave.dir_de(rumbo)
	var lado := proa.cross(Vector3.UP)
	var largo := maxf(m.largo, 24.0)
	var ancho := maxf(m.ancho * 1.3, 10.0)
	var c := Vector3(centro.x, PLANO - 4.0, centro.z)
	var punta := c + proa * largo * 0.5
	var cuello := c + proa * (largo * 0.5 - minf(largo * 0.35, ancho * 1.4))
	var cola := c - proa * largo * 0.5
	var cuerpo := ancho * 0.5
	var ala := ancho * 0.85
	var pts := [punta, cuello + lado * ala, cuello + lado * cuerpo, cola + lado * cuerpo,
		cola - lado * cuerpo, cuello - lado * cuerpo, cuello - lado * ala]
	var relleno := Color(COLOR_PUESTO, alfa)
	# Punta y cuerpo, en triángulos.
	for tri in [[0, 1, 6], [2, 3, 4], [2, 4, 5]]:
		for k in tri:
			t.append(pts[k])
			tc.append(relleno)
	for i in pts.size():
		_linea(l, lc, pts[i], pts[(i + 1) % pts.size()], Color(COLOR_PUESTO, minf(alfa * 2.5, 0.9)))


func _circulo(p: PackedVector3Array, c: PackedColorArray, centro: Vector3, r: float, col: Color) -> void:
	var lados := 24
	for i in lados:
		var a := TAU * i / lados
		var b := TAU * (i + 1) / lados
		_linea(p, c, centro + Vector3(cos(a), 0, sin(a)) * r, centro + Vector3(cos(b), 0, sin(b)) * r, col)


## Lo que pasaría al soltar el arrastre derecho en `raton` (en pantalla): naves,
## rumbo y puestos. Vacío si no llega a ser un arrastre.
func _vista_arrastre(raton: Vector2) -> Dictionary:
	if seleccion.is_empty() or _der_desde == null:
		return {}
	if raton.distance_to(_der_pantalla) < 12.0:
		return {}
	var desde: Vector3 = _der_desde
	var una := seleccion.size() == 1
	# Una nave sola con el arrastre empezado sobre ella: gira en el sitio. En
	# cola (Mayús) no, porque para entonces estará en otro lado.
	if una and not Input.is_key_pressed(KEY_SHIFT) and _sobre_nave(seleccion[0], desde):
		desde = seleccion[0].nave.global_position
	var arrastre := _punto_arrastre(raton) - desde
	arrastre.y = 0.0
	if arrastre.length() < 0.1:
		return {}
	var rumbo := FormacionFlota.rumbo_arrastre(arrastre, una)
	var ordenadas := GrupoFlota.ordenar_por_tamano(seleccion)
	var largos := ordenadas.map(func(m: MotorNave) -> float: return m.largo)
	var sep := separacion
	var ancho_unidad := FormacionFlota.ancho(tipo, ordenadas.size(), 1.0, [])
	# Más largo que la formación más abierta no sirve: el centro se iría lejos.
	arrastre = arrastre.limit_length(SEPARACION_MAX * maxf(ancho_unidad, 1.0))
	_arrastre_ancho = arrastre.length()
	if ancho_unidad > 0.01:
		sep = clampf(_arrastre_ancho / ancho_unidad, SEPARACION_MIN, SEPARACION_MAX)
	var medio := desde if una else desde + arrastre * 0.5
	var locales := FormacionFlota.puestos(tipo, ordenadas.size(), sep, largos)
	var b := Basis(Vector3.UP, rumbo)
	var puestos: Array[Vector3] = []
	for i in locales.size():
		var q := medio + b * locales[i]
		q.y = ordenadas[i].nave.global_position.y
		puestos.append(q)
	GrupoFlota.ajustar_a_roca(puestos, medio, rumbo, ordenadas, _mapa.get_node("Relieve"))
	return {"motores": ordenadas, "rumbo": rumbo, "puestos": puestos, "separacion": sep, "centro": medio}


func _actualizar_texto() -> void:
	var estado := "-"
	var desorden := 0.0
	var g_sel: GrupoFlota = null
	for g in grupos:
		if seleccion.size() > 0 and seleccion[0] in g.motores:
			g_sel = g
	if g_sel:
		desorden = g_sel.desorden()
		if not g_sel.en_formacion:
			estado = "cada una a su puesto"
		elif g_sel.moviendo:
			estado = "formando" if g_sel.velocidad < 0.5 and desorden > g_sel.separacion * 0.5 else "en marcha %.0f m/s" % g_sel.velocidad
		else:
			estado = "quieta" if desorden < 10.0 else "colocándose"
	var aviso := ("\n\n⚠ " + _aviso) if _aviso_t > 0.0 else ""
	if g_sel:
		estado += " · " + GrupoFlota.NOMBRES_MARCHA.get(g_sel.marcha, "")
		estado += " · " + texto_sobremarcha(g_sel)
	_texto.text = "Formación: %s   Separación: %.0f m   Modo: %s\nElegidas: %d de %d   Estado: %s   Desorden: %.0f m\n\nVelocidad máx.: Ascua 40 · Martillo 25 · Crisol 10 m/s (la formación marcha a la de la más lenta)\n\nClic izq. elegir (arrastrar recuadro, Mayús suma) · Tab todas · Clic der. mover en sigilo (no se oye en el sonar pasivo), doble clic a toda máquina (Mayús = en cola) · U sobremarcha (+30 %%, 20 s) · arrastrar der. = frente y ancho (izq. a der. miran al fondo, der. a izq. a la cámara; una sola nave mira al cursor)\n1 Escolta (X) · 2 Cuña · 3 Línea · 4 Columna · 5 Despliegue · +/- separación · G modo · T flota 5/10/20 · L luz · Y arcos · H texto · F ir a la selección%s" % [
		FormacionFlota.NOMBRES[tipo], separacion, "en formación" if en_formacion else "cada una por su cuenta",
		seleccion.size(), motores.size(), estado, desorden, aviso]


# --- Entrada --------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if _automatico:
		return
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP when e.pressed:
				_distancia = maxf(80.0, _distancia * 0.88)
				_aplicar_zoom()
			MOUSE_BUTTON_WHEEL_DOWN when e.pressed:
				_distancia = minf(5000.0, _distancia * 1.12)
				_aplicar_zoom()
			MOUSE_BUTTON_MIDDLE:
				_girando = e.pressed
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					_izq_desde = e.position
				else:
					_soltar_izquierdo(e.position, e.shift_pressed)
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_der_desde = _punto_bajo_raton(e.position)
					_der_pantalla = e.position
					_der_doble = e.double_click
				else:
					_soltar_derecho(e.position, e.shift_pressed)
	elif e is InputEventMouseMotion:
		if _girando:
			_pivote.rotate_y(-e.relative.x * 0.005)
			_brazo.rotation.x = clampf(_brazo.rotation.x - e.relative.y * 0.004, deg_to_rad(-88), deg_to_rad(-15))
		if _izq_desde != null:
			var r := Rect2(_izq_desde, e.position - _izq_desde).abs()
			_recuadro.visible = r.size.length() > 8.0
			_recuadro.position = r.position
			_recuadro.size = r.size
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				poner_formacion((e.keycode - KEY_1) as FormacionFlota.Tipo)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				poner_separacion(separacion * 1.2)
			KEY_MINUS, KEY_KP_SUBTRACT:
				poner_separacion(separacion / 1.2)
			KEY_G:
				en_formacion = not en_formacion
			KEY_U:
				alternar_sobremarcha()
			KEY_T:
				crear_flota({5: 10, 10: 20, 20: 5}[_tamano])
			KEY_TAB:
				seleccion = motores.duplicate()
			KEY_L:
				_luz.visible = not _luz.visible
			KEY_Y:
				arcos_visibles = not arcos_visibles
			KEY_H:
				_texto.visible = not _texto.visible
			KEY_F:
				if not seleccion.is_empty():
					var c := Vector3.ZERO
					for m in seleccion:
						c += m.nave.global_position
					_pivote.position = Vector3(c.x / seleccion.size(), 0, c.z / seleccion.size())


func _soltar_izquierdo(pos: Vector2, sumar: bool) -> void:
	if _izq_desde == null:
		return
	var r := Rect2(_izq_desde, pos - _izq_desde).abs()
	_izq_desde = null
	_recuadro.visible = false
	_mat_sel = _material(COLOR_SELECCION)
	_mat_rojo = _material(Color(1.0, 0.15, 0.1))
	if not sumar:
		seleccion.clear()
	if r.size.length() > 8.0:
		for m in motores:
			var p := m.nave.global_position
			if not _camara.is_position_behind(p) and r.has_point(_camara.unproject_position(p)) and not m in seleccion:
				seleccion.append(m)
		return
	# Un clic: la nave más cercana en pantalla, si está cerca del cursor.
	var mejor: MotorNave = null
	var mejor_d := 40.0
	for m in motores:
		var d := _camara.unproject_position(m.nave.global_position).distance_to(pos)
		if d < mejor_d:
			mejor_d = d
			mejor = m
	if mejor and not mejor in seleccion:
		seleccion.append(mejor)


func _soltar_derecho(pos: Vector2, en_cola := false) -> void:
	if _der_desde == null:
		return
	var vista := _vista_arrastre(pos)
	var desde: Vector3 = _der_desde
	_der_desde = null
	if vista.is_empty():
		if _der_doble:
			acelerar(en_cola)
		else:
			ordenar(desde, NAN, en_cola, GrupoFlota.SIGILO)
		return
	separacion = vista.separacion
	ordenar(vista.centro, vista.rumbo, en_cola, GrupoFlota.TODA if _der_doble else GrupoFlota.SIGILO)


# --- Utilidades -----------------------------------------------------------------

func _material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	return m


func _punto_bajo_raton(pos: Vector2) -> Variant:
	var origen := _camara.project_ray_origin(pos)
	var dir := _camara.project_ray_normal(pos)
	if dir.y > -0.01:
		return null
	return origen + dir * ((PLANO - origen.y) / dir.y)


## Como _punto_bajo_raton, pero con el cursor en el horizonte o por encima da un
## punto lejano en esa dirección, para que el arrastre no se pierda ahí.
func _punto_arrastre(pos: Vector2) -> Vector3:
	var origen := _camara.project_ray_origin(pos)
	var p: Variant = _punto_bajo_raton(pos)
	if p != null and origen.distance_to(p) < _camara.far:
		return p
	var dir := _camara.project_ray_normal(pos)
	dir.y = 0.0
	var lejos := origen + dir.normalized() * _camara.far
	lejos.y = PLANO
	return lejos


## ¿Cae `punto` (en el plano) sobre la nave? Vale también cerca en pantalla,
## como al elegirla con un clic, porque de lejos las pequeñas casi no se ven.
func _sobre_nave(m: MotorNave, punto: Vector3) -> bool:
	var p := m.nave.global_position
	if Vector2(p.x - punto.x, p.z - punto.z).length() <= m.largo * 0.5:
		return true
	return not _camara.is_position_behind(p) \
			and _camara.unproject_position(p).distance_to(_camara.unproject_position(punto)) < 40.0


func _aplicar_zoom() -> void:
	_camara.position = Vector3(0, 0, _distancia)


# --- Capturas y medidas ---------------------------------------------------------

func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(carpeta: String, nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)


func _vista(centro: Vector3, distancia: float, inclinacion: float) -> void:
	_pivote.position = Vector3(centro.x, 0, centro.z)
	_distancia = distancia
	_brazo.rotation.x = deg_to_rad(inclinacion)
	_aplicar_zoom()


## Espera a que el grupo llegue y quede quieto; devuelve los segundos que tardó
## y el peor desorden durante la marcha.
func _hasta_llegar(g: GrupoFlota, tope: float, seguir_camara := true) -> Vector2:
	var t := 0.0
	var peor := 0.0
	# Unos pasos para que las naves reciban su puesto nuevo antes de mirar si llegaron.
	for k in 5:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	while t < tope:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if g.moviendo and g.velocidad > 1.0:
			peor = maxf(peor, g.desorden())
		if seguir_camara:
			_pivote.position = _pivote.position.lerp(Vector3(g.centro.x, 0, g.centro.z), 0.05)
		var quietas := g.motores.all(func(m): return absf(m.velocidad) < 0.5 and m.falta() < MotorNave.LLEGADA * 3)
		if not g.moviendo and quietas:
			break
	return Vector2(t, peor)


func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	_texto.visible = false
	var g := grupos[0]
	await _esperar(1.0)
	_vista(g.centro, 900.0, -55.0)
	await _esperar(0.5)
	await _foto(carpeta, "01_escolta_quieta")
	# Marcha al este 900 m, en Escolta.
	seleccion = motores.duplicate()
	ordenar(g.centro + Vector3(900, 0, 0))
	await _esperar(6.0)
	await _foto(carpeta, "02_escolta_en_marcha")
	var r := await _hasta_llegar(g, 240.0)
	print("Escolta 900 m al este: %.1f s, peor desorden en marcha %.0f m" % [r.x, r.y])
	await _foto(carpeta, "03_escolta_llega")
	# Media vuelta: vuelve al oeste.
	ordenar(g.centro + Vector3(-600, 0, 0))
	await _esperar(8.0)
	await _foto(carpeta, "04_escolta_media_vuelta")
	r = await _hasta_llegar(g, 240.0)
	print("Escolta media vuelta y 600 m: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Cada formación, quieta y de arriba.
	var nombres := ["escolta", "cuna", "linea", "columna", "despliegue"]
	for t in 5:
		poner_formacion(t as FormacionFlota.Tipo)
		r = await _hasta_llegar(g, 120.0)
		print("Cambio a %s: %.1f s" % [nombres[t], r.x])
		_vista(g.centro, 1000.0, -80.0)
		await _esperar(0.3)
		await _foto(carpeta, "%02d_%s" % [5 + t, nombres[t]])
	# Cuña en marcha hacia el noreste, girando 45°.
	poner_formacion(FormacionFlota.Tipo.CUNA)
	await _hasta_llegar(g, 120.0)
	ordenar(g.centro + Vector3(600, 0, -600))
	await _esperar(10.0)
	_vista(g.centro, 1000.0, -60.0)
	await _foto(carpeta, "10_cuna_girando")
	r = await _hasta_llegar(g, 240.0)
	print("Cuña 850 m al noreste: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Por su cuenta: las rápidas llegan antes.
	en_formacion = false
	ordenar(g.centro + Vector3(0, 0, 700))
	await _esperar(8.0)
	_vista(g.centro.lerp(g.destino, 0.5), 1100.0, -60.0)
	await _foto(carpeta, "11_libre_cada_una_por_su_cuenta")
	r = await _hasta_llegar(g, 240.0, false)
	print("Libre 700 m al sur: %.1f s" % r.x)
	en_formacion = true
	# Flota de 20 en Escolta.
	crear_flota(20)
	g = grupos[0]
	poner_formacion(FormacionFlota.Tipo.ESCOLTA)
	await _hasta_llegar(g, 120.0)
	_vista(g.centro, 1500.0, -60.0)
	await _esperar(0.3)
	await _foto(carpeta, "12_flota_20_escolta")
	ordenar(g.centro + Vector3(800, 0, 300))
	await _esperar(12.0)
	_vista(g.centro, 1500.0, -60.0)
	await _foto(carpeta, "13_flota_20_en_marcha")
	r = await _hasta_llegar(g, 300.0)
	print("Flota de 20, 850 m: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Órdenes en cola con la flota de 5: el camino de cada nave y las sombras.
	crear_flota(5)
	g = grupos[0]
	var c0 := g.centro
	ordenar(c0 + Vector3(700, 0, 0))
	ordenar(c0 + Vector3(900, 0, 600), NAN, true)
	ordenar(c0 + Vector3(300, 0, 900), NAN, true)
	await _esperar(3.0)
	_vista(c0 + Vector3(500, 0, 400), 1900.0, -75.0)
	await _foto(carpeta, "14_cola_caminos_elegidas")
	seleccion.clear()
	await _esperar(0.2)
	await _foto(carpeta, "15_cola_sin_elegir")
	seleccion = motores.duplicate()
	r = await _hasta_llegar(g, 400.0, false)
	print("Tres órdenes en cola: cola vacía %s, %.1f s" % [g.cola.is_empty(), r.x])
	get_tree().quit()
