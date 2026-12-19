## Generador de burbujas ascendentes: suelta, al azar, burbujas sueltas que
## suben hasta perderse por arriba. Se usa donde haga falta: en ráfaga para
## las explosiones grandes (la nube de gas se rompe y algunas burbujas se
## escapan hacia arriba) y en continuo para los motores a toda potencia.
##
## Las burbujas delatan, como el ruido: una columna que sube marca dónde
## estalló algo o dónde empuja un motor fuerte. Por eso `intensidad` las
## corta del todo (motor al ralentí, modo silencio, cascos silenciosos).
##
## Cada burbuja sube cada vez más rápido hasta su velocidad de ascenso (las
## grandes suben más rápido), se bambolea en espiral, crece al subir porque
## baja la presión y se desvanece al acercarse a `altura`. Viven en el mundo:
## si el emisor se mueve, las que ya salieron se quedan atrás.
##
## Uso:
##   var g := GeneradorBurbujas.new()
##   g.tamano = 1.5
##   padre.add_child(g)
##   g.rafaga(40, 2.0)            # 40 burbujas repartidas en 2 s
##   g.por_segundo = 6.0          # o un goteo continuo
##   g.intensidad = 0.0..1.0      # escala el goteo (motores)
## O desde EfectosArmas.burbujas_ascendentes(padre, pos, cantidad, tamano).
class_name GeneradorBurbujas
extends Node3D

## Radio medio de una burbuja al nacer (m). Las hay de 0,4 a 1,8 veces este.
@export_range(0.05, 20.0, 0.05) var tamano := 1.0
## Radio de la zona donde nacen alrededor del generador (m).
@export_range(0.0, 200.0, 0.1) var dispersion := 2.0
## Metros que suben antes de perderse.
@export_range(5.0, 1000.0, 1.0) var altura := 150.0
## Velocidad de ascenso de una burbuja de tamaño medio (m/s).
@export_range(0.5, 60.0, 0.1) var velocidad := 7.0
## Cuánto crece una burbuja al llegar arriba (1 = nada).
@export_range(1.0, 4.0, 0.05) var crecimiento := 1.8
## Amplitud del bamboleo en espiral, en radios de la burbuja.
@export_range(0.0, 10.0, 0.1) var bamboleo := 1.5
## Corriente que arrastra a las burbujas de lado (m/s).
@export var corriente := Vector3.ZERO
## Color con el que brillan al nacer y se apagan (negro = burbuja fría).
@export var calor := Color.BLACK
## Goteo continuo: burbujas por segundo con intensidad 1.
@export_range(0.0, 200.0, 0.1) var por_segundo := 0.0
## Escala el goteo (0 = no sale ninguna). Lo mueve quien lo usa.
@export_range(0.0, 1.0, 0.01) var intensidad := 1.0
## Tope de burbujas vivas a la vez.
@export_range(1, 2000, 1) var max_burbujas := 400
## Se borra solo cuando no queda ninguna burbuja ni ráfaga pendiente.
@export var autoborrar := false
## Color de bando del agua de la burbuja (negro = sin teñir).
@export var tinte := Color.BLACK

# Una burbuja: posición de nacimiento, subida, radio y fase del bamboleo.
class _Burbuja:
	var origen: Vector3
	var deriva: Vector3
	var subida := 0.0
	var vel := 0.0
	var vel_max := 0.0
	var radio := 1.0
	var edad := 0.0
	var fase := 0.0
	var giro := 1.0
	var empuje := Vector3.ZERO

var _vivas: Array[_Burbuja] = []
## Nacimientos pendientes de las ráfagas: segundos que faltan para cada uno.
var _pendientes: Array[float] = []
var _acumulado := 0.0
var _mm: MultiMesh
var _malla: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = QuadMesh.new()
	_mm.instance_count = max_burbujas
	_mm.visible_instance_count = 0
	_malla = MultiMeshInstance3D.new()
	_malla.multimesh = _mm
	_malla.material_override = EfectosArmas.material_burbuja(tinte)
	_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Las burbujas viven en el mundo: la malla no sigue al generador.
	_malla.top_level = true
	add_child(_malla)
	_malla.global_transform = Transform3D.IDENTITY


## Suelta `cantidad` burbujas repartidas en `durante` segundos (más al
## principio). `empuje` es la velocidad con la que salen despedidas hacia
## fuera antes de empezar a subir (explosiones).
func rafaga(cantidad: int, durante := 0.0, empuje := 0.0) -> void:
	for i in cantidad:
		var t := durante * pow(_rng.randf(), 2.0)
		if t <= 0.0:
			_nacer(empuje)
		else:
			_pendientes.append(t)
			_pendientes.append(empuje)


## Burbujas vivas ahora mismo.
func vivas() -> int:
	return _vivas.size()


## Simula `delta` segundos (lo llama _process; las pruebas, a mano).
func avanzar(delta: float) -> void:
	# Ráfagas pendientes (pares tiempo, empuje).
	var i := 0
	while i < _pendientes.size():
		_pendientes[i] -= delta
		if _pendientes[i] <= 0.0:
			_nacer(_pendientes[i + 1])
			_pendientes.remove_at(i + 1)
			_pendientes.remove_at(i)
		else:
			i += 2
	# Goteo: al azar, con la media de por_segundo * intensidad.
	var ritmo := por_segundo * clampf(intensidad, 0.0, 1.0)
	if ritmo > 0.0:
		_acumulado += ritmo * delta * _rng.randf_range(0.3, 1.7)
		while _acumulado >= 1.0:
			_acumulado -= 1.0
			_nacer(0.0)
	# Subida.
	i = 0
	while i < _vivas.size():
		var b := _vivas[i]
		b.edad += delta
		b.vel = move_toward(b.vel, b.vel_max, b.vel_max * 0.8 * delta)
		b.subida += b.vel * delta
		b.deriva += (corriente + b.empuje) * delta
		b.empuje = b.empuje.move_toward(Vector3.ZERO, maxf(b.empuje.length(), 1.0) * 2.5 * delta)
		if b.subida >= altura:
			_vivas.remove_at(i)
		else:
			i += 1
	_pintar()
	if autoborrar and _vivas.is_empty() and _pendientes.is_empty() and ritmo <= 0.0:
		queue_free()


func _process(delta: float) -> void:
	avanzar(delta)


func _nacer(empuje: float) -> void:
	if _vivas.size() >= max_burbujas:
		return
	var b := _Burbuja.new()
	# Pocas grandes y muchas pequeñas.
	b.radio = tamano * lerpf(0.4, 1.8, pow(_rng.randf(), 2.2))
	var dir := Vector3(_rng.randfn(), _rng.randfn() * 0.5, _rng.randfn()).normalized()
	b.origen = global_position + dir * dispersion * sqrt(_rng.randf())
	b.empuje = dir * empuje * _rng.randf_range(0.3, 1.0)
	# Las grandes suben más rápido (como la raíz del radio).
	b.vel_max = velocidad * sqrt(b.radio / tamano) * _rng.randf_range(0.85, 1.15)
	b.vel = b.vel_max * 0.15
	b.fase = _rng.randf() * TAU
	b.giro = _rng.randf_range(1.2, 2.4) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_vivas.append(b)


func _pintar() -> void:
	if _mm == null:
		return
	var n := _vivas.size()
	_mm.visible_instance_count = n
	if n == 0:
		return
	var caja := AABB()
	for i in n:
		var b := _vivas[i]
		var k := b.subida / altura
		# Crece al subir: menos presión, más volumen.
		var r := b.radio * lerpf(1.0, crecimiento, k)
		var amp := r * bamboleo * minf(b.edad * 0.7, 1.0)
		var a := b.fase + b.edad * b.giro
		var pos := b.origen + b.deriva + Vector3(cos(a) * amp, b.subida, sin(a) * amp)
		# Achatada como una burbuja real que sube (más ancha que alta).
		var base := Basis.from_scale(Vector3(r * 2.0, r * 1.6, r * 2.0))
		_mm.set_instance_transform(i, Transform3D(base, pos))
		var alfa := minf(b.edad / 0.25, 1.0) * (1.0 - smoothstep(0.75, 1.0, k)) * 0.85
		var brillo := exp(-b.edad * 2.5)
		_mm.set_instance_color(i, Color(calor.r * brillo, calor.g * brillo, calor.b * brillo, alfa))
		if i == 0:
			caja = AABB(pos, Vector3.ZERO)
		else:
			caja = caja.expand(pos)
	_malla.custom_aabb = caja.grow(tamano * crecimiento * 2.0 + 1.0)
