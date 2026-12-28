## Un hueco de la nave tal como se elige en el astillero: agrupa uno o más anclajes que
## llevan siempre el mismo módulo. Biblia: tecnologia/naves.md.
class_name HuecoNave
extends RefCounted

## Tipos.Hueco.
var tipo: int
var titulo: String
var anclajes: Array[Anclaje] = []
## Los `anclaje_id` de sus asignaciones: los de `anclajes` o, a popa, ut_01, ut_02...
var ids: Array[String] = []
## Su centro en el modelo.
var punto := Vector3.ZERO


## Los demás llevan siempre algo: sin ellos la nave no se mueve, no ve o no pelea.
static func puede_ir_vacio(tipo_hueco: int) -> bool:
	return tipo_hueco == Tipos.Hueco.DEFENSA or tipo_hueco == Tipos.Hueco.UTIL_TRASERA


## Los del casco, con sus anclajes agrupados como en la tabla de la biblia. `caja` es lo
## que ocupa el modelo.
static func de_casco(casco: CascoDef, caja: AABB) -> Array[HuecoNave]:
	var huecos: Array[HuecoNave] = []
	var por_clave := {}
	var orden: Array[String] = []
	for a in casco.anclajes:
		var tipo := Tipos.hueco_de_anclaje(a.tipo)
		if tipo < 0:
			continue
		var clave := a.id
		var titulo: String = Tipos.NOMBRES_HUECO[tipo]
		match tipo:
			Tipos.Hueco.DEFENSA:
				var lado := "estribor" if a.posicion.x > 0.0 else "babor"
				clave = "defensa_" + lado
				titulo += " · " + lado
			Tipos.Hueco.UTIL_DELANTERA:
				clave = "util_delantera"
			Tipos.Hueco.TORRETA:
				titulo += " · " + ("proa" if a.posicion.z < 0.0 else "popa")
		if not por_clave.has(clave):
			var h := HuecoNave.new()
			h.tipo = tipo
			h.titulo = titulo
			por_clave[clave] = h
			orden.append(clave)
		var hh: HuecoNave = por_clave[clave]
		hh.anclajes.append(a)
		hh.ids.append(a.id)
	for clave in orden:
		var h: HuecoNave = por_clave[clave]
		var suma := Vector3.ZERO
		for a in h.anclajes:
			suma += a.posicion
		h.punto = suma / h.anclajes.size()
		huecos.append(h)
	# Utilidad trasera: el modelo aún no la marca, va repartida por la popa.
	var n := casco.huecos_utilidad_trasera
	for i in n:
		var h := HuecoNave.new()
		h.tipo = Tipos.Hueco.UTIL_TRASERA
		h.titulo = "Utilidad trasera" + (" %d" % (i + 1) if n > 1 else "")
		h.ids.append("ut_%02d" % (i + 1))
		var x := 0.0 if n == 1 else lerpf(-0.25, 0.25, float(i) / (n - 1)) * caja.size.x
		h.punto = Vector3(x, caja.position.y + caja.size.y * 0.45, caja.end.z - caja.size.z * 0.08)
		huecos.append(h)
	return huecos


## Módulos del catálogo que caben físicamente en el hueco.
func opciones(casco: CascoDef, catalogo: CatalogoModulos) -> Array[ModuloDef]:
	var lista: Array[ModuloDef] = []
	for m in catalogo.de_hueco(tipo):
		if not anclajes.is_empty() and m.anclaje_compatible != anclajes[0].tipo:
			continue
		if not FlotaJugador.cambia_el_canon(casco, ids[0], m):
			lista.append(m)
	return lista


## Energía que gasta `m` montado en todo el hueco; 0 si es null.
func energia(m: ModuloDef, casco: CascoDef) -> float:
	return m.energia_en(casco.potencia_nucleo) * ids.size() if m else 0.0
