## Una variante jugable: casco + módulos + gemas + afinación.
## Las estadísticas se calculan aquí, no se escriben a mano.
@tool
class_name DisenoNave
extends Resource

@export var nombre: String = "Diseño"
@export var casco: CascoDef
@export var afinacion: Afinacion
@export var asignaciones: Array[AsignacionModulo] = []


## Otra nave igual: cambiar los módulos de una no cambia los de la otra.
func copiar() -> DisenoNave:
	var c := DisenoNave.new()
	c.nombre = nombre
	c.casco = casco
	c.afinacion = afinacion
	for a in asignaciones:
		c.asignaciones.append(a.duplicate())
	return c


## Lo que lleva en un hueco (`anclaje_id`), o null si está vacío.
func modulo_en(id: String) -> ModuloDef:
	var a := _asignacion(id)
	return a.modulo if a else null


## Pone `m` en un hueco, o lo vacía si es null. Un hueco que estaba vacío estrena `gema`.
func montar(id: String, m: ModuloDef, gema: GemaDef) -> void:
	var a := _asignacion(id)
	if m == null:
		asignaciones.erase(a)
		return
	if a == null:
		a = AsignacionModulo.new()
		a.anclaje_id = id
		a.gema = gema
		asignaciones.append(a)
	a.modulo = m


func _asignacion(id: String) -> AsignacionModulo:
	for a in asignaciones:
		if a and a.anclaje_id == id:
			return a
	return null


## Lo que gastan todos sus módulos, para comparar con `casco.potencia_nucleo`.
func energia_usada() -> float:
	var total := 0.0
	for a in asignaciones:
		if a and a.modulo:
			total += a.modulo.energia_en(casco.potencia_nucleo)
	return total


## Multiplicador que dan entre todos los módulos en `campo` (un mult_ de
## ModuloDef). Los porcentajes se suman: +20 % y +10 % son 1,3.
func mejora(campo: StringName) -> float:
	var total := 1.0
	for a in asignaciones:
		if a and a.modulo:
			total += float(a.modulo.get(campo)) - 1.0
	return maxf(total, 0.1)


## Velocidad máxima con los motores que lleva (m/s).
func velocidad_max() -> float:
	return casco.velocidad_max * mejora(&"mult_velocidad")


## Hasta dónde revela su ping (m).
func alcance_ping() -> float:
	var total := casco.alcance_ping
	for a in asignaciones:
		if a and a.modulo:
			total += a.modulo.ping_extra
	return total


## Lista de problemas del diseño. Vacía = diseño válido.
func validar() -> PackedStringArray:
	var errores := PackedStringArray()
	if casco == null:
		errores.append("El diseño no tiene casco.")
		return errores
	var usados := {}
	for asig in asignaciones:
		if asig == null or asig.modulo == null:
			errores.append("Hay una asignación sin módulo.")
			continue
		var anclaje := casco.buscar_anclaje(asig.anclaje_id)
		if anclaje == null:
			errores.append("%s: el anclaje '%s' no existe en el casco." % [asig.modulo.nombre, asig.anclaje_id])
		elif not asig.modulo.acepta_anclaje(anclaje):
			errores.append("%s no cabe en el anclaje '%s'." % [asig.modulo.nombre, asig.anclaje_id])
		if usados.has(asig.anclaje_id):
			errores.append("El anclaje '%s' tiene dos módulos." % asig.anclaje_id)
		usados[asig.anclaje_id] = true
		if asig.gema == null:
			errores.append("%s no tiene gema." % asig.modulo.nombre)
		elif not asig.modulo.acepta_gema(asig.gema):
			errores.append("%s necesita una gema de grado mayor." % asig.modulo.nombre)
	return errores


## Ruido total. `estados` asigna un EstadoGemaDef a cada anclaje_id;
## los anclajes que falten usan `estado_por_defecto`.
func calcular_ruido(velocidad_normalizada: float, estado_por_defecto: EstadoGemaDef, estados: Dictionary = {}) -> float:
	var total := 0.0
	if casco != null and casco.firma != null:
		total += casco.firma.ruido_base + casco.firma.ruido_por_movimiento(velocidad_normalizada)
	for asig in asignaciones:
		if asig == null or asig.modulo == null:
			continue
		var estado: EstadoGemaDef = estados.get(asig.anclaje_id, estado_por_defecto)
		total += ruido_de_modulo(asig, estado)
	return total


## Luz total, con las mismas reglas que calcular_ruido.
func calcular_luz(estado_por_defecto: EstadoGemaDef, estados: Dictionary = {}) -> float:
	var total := 0.0
	if casco != null and casco.firma != null:
		total += casco.firma.luz_base
	for asig in asignaciones:
		if asig == null or asig.modulo == null:
			continue
		var estado: EstadoGemaDef = estados.get(asig.anclaje_id, estado_por_defecto)
		total += luz_de_modulo(asig, estado)
	return total


## Eco que devuelve la nave al recibir un ping.
func calcular_eco() -> float:
	var total := 0.0
	if casco != null and casco.firma != null:
		total += casco.firma.eco_base
	for asig in asignaciones:
		if asig == null or asig.modulo == null or asig.gema == null:
			continue
		total += asig.gema.eco_resonancia * (1.0 - asig.modulo.amortiguacion)
	return total


static func potencia_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float:
	if asig.gema == null or estado == null:
		return 0.0
	return asig.gema.potencia_base * estado.mult_potencia


static func ruido_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float:
	var ruido := asig.modulo.ruido_mecanico
	if asig.gema != null and estado != null:
		var vibracion := potencia_de_modulo(asig, estado) * asig.gema.ruido_por_potencia * estado.mult_ruido
		ruido += vibracion * (1.0 - asig.modulo.amortiguacion)
	return ruido


static func luz_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float:
	var luz := asig.modulo.luz_mecanica
	if asig.gema != null and estado != null:
		var brillo := potencia_de_modulo(asig, estado) * asig.gema.luz_por_potencia * estado.mult_luz
		luz += brillo * (1.0 - asig.modulo.amortiguacion)
	return luz
