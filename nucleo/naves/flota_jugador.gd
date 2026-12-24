## Las naves del jugador: un diseño por clase, con los módulos que eligió en el
## astillero. Lo llevan todas las naves de esa clase en las batallas, y se guarda en
## `ruta` al cambiarlo.
##
##   FlotaJugador.naves()            # el Crisol, el Martillo y la Ascua del astillero
##   FlotaJugador.guardar()          # después de cambiar un módulo
##   FlotaJugador.equipar(disenos)   # diseños de fábrica -> los suyos, para una batalla
class_name FlotaJugador
extends RefCounted

const CATALOGO: CatalogoModulos = preload("res://datos/astillero/catalogo_forja.tres")
const GEMA: GemaDef = preload("res://datos/gemas/gema_fumarola.tres")
const CRISOL: DisenoNave = preload("res://datos/cascos/forja/diseno_crisol.tres")
const MARTILLO: DisenoNave = preload("res://datos/cascos/forja/diseno_martillo.tres")
const ASCUA: DisenoNave = preload("res://datos/cascos/forja/diseno_ascua.tres")
const FABRICA: Array[DisenoNave] = [CRISOL, MARTILLO, ASCUA]
const ROMANOS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]

## Módulos que han cambiado de archivo, para las flotas ya guardadas.
const RENOMBRADOS := {"res://datos/modulos/forja/amplificador_escudo.tres": "res://datos/modulos/forja/refuerzo_casco.tres"}

## Dónde se guarda. Las pruebas usan otra, para no tocar la del jugador.
static var ruta := "user://flota.json":
	set(v):
		ruta = v
		_naves = []
static var _naves: Array[DisenoNave] = []


static func naves() -> Array[DisenoNave]:
	if _naves.is_empty():
		for d in FABRICA:
			var c := d.copiar()
			c.nombre = d.casco.nombre
			_naves.append(c)
		_leer()
	return _naves


## Cambia cada diseño de fábrica por el del jugador para esa clase, o lo deja con
## los módulos de serie con `de_fabrica`. Las de una misma clase salen numeradas:
## Martillo I, Martillo II...
static func equipar(disenos: Array[DisenoNave], de_fabrica := false) -> Array[DisenoNave]:
	var lista: Array[DisenoNave] = []
	var vistas := {}
	for d in disenos:
		var i: int = vistas.get(d.casco, 0)
		vistas[d.casco] = i + 1
		var suya: DisenoNave = null if de_fabrica else _de_clase(naves(), d.casco)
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
	guardar()


static func guardar() -> void:
	var datos := []
	for d in naves():
		var modulos := {}
		for a in d.asignaciones:
			if a.modulo:
				modulos[a.anclaje_id] = a.modulo.resource_path
		datos.append({"casco": d.casco.resource_path, "modulos": modulos})
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la flota en %s (%s)" % [ruta, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify(datos, "\t"))


static func _de_serie(casco: CascoDef) -> DisenoNave:
	return _de_clase(FABRICA, casco)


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


## Monta lo guardado sobre las naves de fábrica. Un hueco que no esté guardado
## queda vacío; un módulo que ya no exista o no quepa se cambia por el de serie.
static func _leer() -> void:
	if not FileAccess.file_exists(ruta):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(ruta)) != OK or not json.data is Array:
		push_warning("La flota guardada en %s no se puede leer: sale la de fábrica" % ruta)
		return
	var catalogo := {}
	for m in CATALOGO.modulos:
		catalogo[m.resource_path] = m
	var datos: Array = json.data
	for d in _naves:
		# Las flotas guardadas antes traen varias naves por clase: vale la primera.
		var suyos := datos.filter(func(x: Variant) -> bool:
			return x is Dictionary and x.get("casco") == d.casco.resource_path and x.get("modulos") is Dictionary)
		if suyos.is_empty():
			continue
		var de_serie := {}
		for a in d.asignaciones:
			de_serie[a.anclaje_id] = a
		var nuevas: Array[AsignacionModulo] = []
		var guardados: Dictionary = suyos[0].modulos
		for id: String in guardados:
			var m: ModuloDef = catalogo.get(RENOMBRADOS.get(guardados[id], guardados[id]))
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


static func _cabe(casco: CascoDef, id: String, m: ModuloDef) -> bool:
	# La tecnología no se mira: si está guardado, ya estaba desbloqueado.
	if m.motivo_bloqueo(casco.tonelaje, 3) != "" or cambia_el_canon(casco, id, m):
		return false
	var anclaje := casco.buscar_anclaje(id)
	if anclaje:
		return m.acepta_anclaje(anclaje)
	return id.begins_with("ut_") and m.hueco() == Tipos.Hueco.UTIL_TRASERA
