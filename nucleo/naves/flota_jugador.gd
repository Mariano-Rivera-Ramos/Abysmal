## La facción del jugador y sus naves: un diseño por clase, con los módulos que eligió
## en el astillero. Lo llevan todas las naves de esa clase en las batallas. Todo se
## guarda en `ruta` al cambiarlo; cada facción conserva los suyos.
##
##   FlotaJugador.faccion            # &"forja" o &"hadal"; al cambiarla se guarda
##   FlotaJugador.fabrica(&"hadal")  # sus tres diseños de serie, el Arca primero
##   FlotaJugador.naves()            # las tres de su facción, con sus módulos
##   FlotaJugador.guardar()          # después de cambiar un módulo
##   FlotaJugador.equipar(disenos)   # diseños de fábrica -> los suyos, para una batalla
class_name FlotaJugador
extends RefCounted

const FACCIONES: Dictionary[StringName, FaccionDef] = {
	&"forja": preload("res://datos/facciones/forja.tres"),
	&"hadal": preload("res://datos/facciones/hadal.tres"),
}
const GEMA: GemaDef = preload("res://datos/gemas/gema_fumarola.tres")
const CRISOL: DisenoNave = preload("res://datos/cascos/forja/diseno_crisol.tres")
const MARTILLO: DisenoNave = preload("res://datos/cascos/forja/diseno_martillo.tres")
const ASCUA: DisenoNave = preload("res://datos/cascos/forja/diseno_ascua.tres")
const ROMANOS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]

## Módulos que han cambiado de archivo, para las flotas ya guardadas.
const RENOMBRADOS := {"res://datos/modulos/forja/amplificador_escudo.tres": "res://datos/modulos/forja/refuerzo_casco.tres"}

## Huecos que una clase ha ganado, para las flotas guardadas antes: el nuevo lleva lo
## mismo que el de al lado (casco -> {hueco nuevo: hueco que copia}).
const HUECOS_NUEVOS := {"res://datos/cascos/forja/martillo.tres": {"anc_tubo_03": "anc_tubo_01", "anc_tubo_04": "anc_tubo_02"}}

## Sube al renumerar huecos: las flotas guardadas con una menor pasan por HUECOS_RENUMERADOS.
const VERSION := 2

## Al quitar antiproximidad, los números que quedan son otros sitios: cada una se queda
## con lo que llevaba la de su sitio (casco -> {ahora: antes}).
const HUECOS_RENUMERADOS := {
	"res://datos/cascos/forja/crisol.tres": {"anc_antiprox_01": "anc_antiprox_02", "anc_antiprox_02": "anc_antiprox_03", "anc_antiprox_03": "anc_antiprox_04", "anc_antiprox_04": "anc_antiprox_05", "anc_antiprox_05": "anc_antiprox_07", "anc_antiprox_06": "anc_antiprox_08", "anc_antiprox_07": "anc_antiprox_09", "anc_antiprox_08": "anc_antiprox_10"},
	"res://datos/cascos/hadal/tenebrario.tres": {"anc_antiprox_01": "anc_antiprox_01", "anc_antiprox_02": "anc_antiprox_02", "anc_antiprox_03": "anc_antiprox_04", "anc_antiprox_04": "anc_antiprox_05", "anc_antiprox_05": "anc_antiprox_06", "anc_antiprox_06": "anc_antiprox_07", "anc_antiprox_07": "anc_antiprox_09", "anc_antiprox_08": "anc_antiprox_10"},
	"res://datos/cascos/forja/martillo.tres": {"anc_antiprox_01": "anc_antiprox_02", "anc_antiprox_02": "anc_antiprox_03", "anc_antiprox_03": "anc_antiprox_05", "anc_antiprox_04": "anc_antiprox_06"},
}

## Dónde se guarda. Las pruebas usan otra, para no tocar la del jugador.
static var ruta := "user://flota.json":
	set(v):
		ruta = v
		_naves = []
## La que eligió en el astillero: una clave de FACCIONES.
static var faccion: StringName:
	get:
		_cargar()
		return _faccion
	set(v):
		_cargar()
		if v == _faccion or not FACCIONES.has(v):
			return
		_faccion = v
		guardar()
static var _faccion := &"forja"
## Las de todas las facciones, en el orden de FACCIONES.
static var _naves: Array[DisenoNave] = []


## Diseños de serie de una facción, del más grande al más chico.
static func fabrica(id: StringName) -> Array[DisenoNave]:
	return FACCIONES[id].disenos


## Las naves del jugador en la facción elegida, del más grande al más chico.
static func naves() -> Array[DisenoNave]:
	_cargar()
	var cascos := fabrica(_faccion).map(func(d: DisenoNave) -> CascoDef: return d.casco)
	return _naves.filter(func(d: DisenoNave) -> bool: return d.casco in cascos)


## Cambia cada diseño de fábrica por el del jugador para esa clase, o lo deja con
## los módulos de serie con `de_fabrica`. Las de una misma clase salen numeradas:
## Martillo I, Martillo II...
static func equipar(disenos: Array[DisenoNave], de_fabrica := false) -> Array[DisenoNave]:
	_cargar()
	var lista: Array[DisenoNave] = []
	var vistas := {}
	for d in disenos:
		var i: int = vistas.get(d.casco, 0)
		vistas[d.casco] = i + 1
		var suya: DisenoNave = null if de_fabrica else _de_clase(_naves, d.casco)
		var c := (suya if suya else d).copiar()
		c.nombre = d.casco.nombre
		# El Arca es una por flota: no lleva número.
		if d.casco.tonelaje != Tipos.Tonelaje.INSIGNIA or i > 0:
			c.nombre += " " + (ROMANOS[i] if i < ROMANOS.size() else str(i + 1))
		lista.append(c)
	return lista


## Devuelve una nave del jugador a sus módulos de serie y guarda.
static func restaurar(d: DisenoNave) -> void:
	d.asignaciones = _de_serie(d.casco).copiar().asignaciones
	_completar(d, faccion_de(d.casco).catalogo)
	guardar()


static func guardar() -> void:
	_cargar()
	var lista := []
	for d in _naves:
		var modulos := {}
		for a in d.asignaciones:
			if a.modulo:
				modulos[a.anclaje_id] = a.modulo.resource_path
		lista.append({"casco": d.casco.resource_path, "modulos": modulos})
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la flota en %s (%s)" % [ruta, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify({"version": VERSION, "faccion": _faccion, "naves": lista}, "\t"))


## La facción que tiene ese casco entre sus naves de serie, o null.
static func faccion_de(casco: CascoDef) -> FaccionDef:
	for id in FACCIONES:
		if _de_clase(fabrica(id), casco):
			return FACCIONES[id]
	return null


static func _de_serie(casco: CascoDef) -> DisenoNave:
	var f := faccion_de(casco)
	return _de_clase(f.disenos, casco) if f else null


static func _de_clase(lista: Array[DisenoNave], casco: CascoDef) -> DisenoNave:
	for d in lista:
		if d.casco == casco:
			return d
	return null


## En los huecos de torreta se elige la munición, no el cañón: siempre es del tamaño
## y con los cañones del de serie.
static func cambia_el_canon(casco: CascoDef, id: String, m: ModuloDef) -> bool:
	var serie := _de_serie(casco)
	if m.anclaje_compatible != Tipos.TipoAnclaje.TORRETA or serie == null:
		return false
	return serie.asignaciones.any(func(a: AsignacionModulo) -> bool: return a.anclaje_id == id and (a.modulo.tamano != m.tamano or a.modulo.get("canones") != m.get("canones")))


static func _cargar() -> void:
	if not _naves.is_empty():
		return
	_faccion = &"forja"
	var guardadas := _leer()
	for id in FACCIONES:
		for d in fabrica(id):
			var c := d.copiar()
			c.nombre = d.casco.nombre
			_montar_guardado(c, guardadas, FACCIONES[id].catalogo)
			_completar(c, FACCIONES[id].catalogo)
			_naves.append(c)


## Lee el archivo: fija la facción y devuelve las naves guardadas, sin comprobar.
static func _leer() -> Array:
	if not FileAccess.file_exists(ruta):
		return []
	var json := JSON.new()
	var leido := json.parse(FileAccess.get_file_as_string(ruta)) == OK
	# Las flotas guardadas antes de haber facciones son solo la lista de naves.
	if leido and json.data is Array:
		return _renumerar(json.data)
	if leido and json.data is Dictionary and json.data.get("naves") is Array:
		var id := StringName(str(json.data.get("faccion")))
		if FACCIONES.has(id):
			_faccion = id
		return json.data.naves if int(json.data.get("version", 1)) >= VERSION else _renumerar(json.data.naves)
	push_warning("La flota guardada en %s no se puede leer: sale la de fábrica" % ruta)
	return []


## Pasa los módulos de naves guardadas a los números de hueco de ahora.
static func _renumerar(guardadas: Array) -> Array:
	for x: Variant in guardadas:
		if not (x is Dictionary and x.get("modulos") is Dictionary and HUECOS_RENUMERADOS.has(x.get("casco"))):
			continue
		var antes: Dictionary = x.modulos
		var huecos: Dictionary = HUECOS_RENUMERADOS[x.casco]
		var ahora := {}
		for id: String in antes:
			if not id in huecos.values():
				ahora[id] = antes[id]
		for id: String in huecos:
			ahora.erase(id)
			if antes.has(huecos[id]):
				ahora[id] = antes[huecos[id]]
		x.modulos = ahora
	return guardadas


## Monta lo guardado sobre una nave de fábrica. Un hueco que no esté guardado
## queda vacío (salvo lo que ponga _completar); un módulo que ya no exista o no quepa
## se cambia por el de serie.
static func _montar_guardado(d: DisenoNave, guardadas: Array, catalogo: CatalogoModulos) -> void:
	# Las flotas guardadas antes traen varias naves por clase: vale la primera.
	var suyas := guardadas.filter(func(x: Variant) -> bool:
		return x is Dictionary and x.get("casco") == d.casco.resource_path and x.get("modulos") is Dictionary)
	if suyas.is_empty():
		return
	var por_ruta := {}
	for m in catalogo.modulos:
		por_ruta[m.resource_path] = m
	var de_serie := {}
	for a in d.asignaciones:
		de_serie[a.anclaje_id] = a
	var nuevas: Array[AsignacionModulo] = []
	var guardados: Dictionary = suyas[0].modulos.duplicate()
	var ganados: Dictionary = HUECOS_NUEVOS.get(d.casco.resource_path, {})
	for id: String in ganados:
		if not guardados.has(id) and guardados.has(ganados[id]):
			guardados[id] = guardados[ganados[id]]
	for id: String in guardados:
		var m: ModuloDef = por_ruta.get(RENOMBRADOS.get(guardados[id], guardados[id]))
		if m == null or not _cabe(d.casco, id, m):
			if de_serie.has(id):
				nuevas.append(de_serie[id])
			continue
		var a: AsignacionModulo = de_serie.get(id)
		if a == null:
			a = AsignacionModulo.new()
			a.anclaje_id = id
			a.gema = GEMA
		a.modulo = m
		nuevas.append(a)
	d.asignaciones = nuevas


## Llena los huecos que no pueden ir vacíos con lo de serie o, si la nave de fábrica no lo
## trae (el sonar), con el primero del catálogo que quepa. Solo al crear la nave: lo que
## el jugador deje vacío en el astillero se queda vacío.
static func _completar(d: DisenoNave, catalogo: CatalogoModulos) -> void:
	var serie := _de_serie(d.casco)
	for a in d.casco.anclajes:
		var tipo := Tipos.hueco_de_anclaje(a.tipo)
		if tipo < 0 or HuecoNave.puede_ir_vacio(tipo) or d.modulo_en(a.id):
			continue
		var m := serie.modulo_en(a.id)
		if m == null:
			for otro in catalogo.de_hueco(tipo):
				if otro.nivel == 1 and _cabe(d.casco, a.id, otro):
					m = otro
					break
		if m:
			d.montar(a.id, m, GEMA)


static func _cabe(casco: CascoDef, id: String, m: ModuloDef) -> bool:
	# La tecnología no se mira: si está guardado, ya estaba desbloqueado.
	if m.motivo_bloqueo(casco.tonelaje, 3) != "" or cambia_el_canon(casco, id, m):
		return false
	var anclaje := casco.buscar_anclaje(id)
	if anclaje:
		return m.acepta_anclaje(anclaje)
	return id.begins_with("ut_") and m.hueco() == Tipos.Hueco.UTIL_TRASERA
