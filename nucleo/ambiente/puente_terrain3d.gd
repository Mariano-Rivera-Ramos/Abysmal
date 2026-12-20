## Puente entre MapaAbismo y el addon Terrain3D (github.com/TokisanGames/Terrain3D).
##
## MapaAbismo hace el borrador (formaciones, validación) y este puente lo vuelca
## en un nodo Terrain3D, donde se esculpe y se pinta a mano. Todo va por llamadas
## dinámicas: el proyecto abre y funciona aunque el addon no esté instalado.
class_name PuenteTerrain3D
extends RefCounted

const RECURSOS := "res://datos/terreno/recursos_abismo.tres"
const TEXTURAS := "res://datos/terreno/texturas/"


static func disponible() -> bool:
	return ClassDB.class_exists(&"Terrain3D")


## Crea un nodo Terrain3D listo para el Abismo, sin datos todavía.
static func crear_terreno(nombre: String, directorio: String, espaciado: float) -> Node3D:
	if not disponible():
		push_error("[Abysmal] Terrain3D no está instalado. Instálalo desde AssetLib.")
		return null
	var t: Node3D = ClassDB.instantiate(&"Terrain3D")
	t.name = nombre
	t.set(&"vertex_spacing", espaciado)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directorio))
	t.set(&"data_directory", directorio)
	configurar_material(t)
	return t


## Texturas de roca y sedimento, mezcladas por pendiente (auto shader): las
## paredes salen de roca y el fondo de sedimento sin pintar nada.
static func configurar_material(t: Node3D) -> void:
	if ResourceLoader.exists(RECURSOS):
		t.set(&"assets", load(RECURSOS))
	var mat = t.get(&"material")
	if mat:
		mat.set(&"auto_shader_enabled", true)
		# 0 = sedimento (base, lo plano), 1 = roca (superpuesta en las pendientes).
		mat.call(&"set_shader_param", &"auto_base_texture", 0)
		mat.call(&"set_shader_param", &"auto_overlay_texture", 1)
		mat.call(&"set_shader_param", &"auto_slope", 4.0)
		mat.call(&"set_shader_param", &"auto_height_reduction", 0.0)


## Vuelca el relieve de `mapa` en el Terrain3D `t`. Borra lo que hubiera.
## Las alturas se suavizan al pasar a la rejilla más fina de Terrain3D.
static func volcar(mapa: MapaAbismo, t: Node3D) -> void:
	var g := mapa.relieve
	if g == null:
		g = mapa.generar_relieve()
	var espaciado: float = t.get(&"vertex_spacing")
	var ancho := int(round((g.puntos.x - 1) * g.resolucion / espaciado)) + 1
	var alto := int(round((g.puntos.y - 1) * g.resolucion / espaciado)) + 1

	var alturas := Image.create_empty(g.puntos.x, g.puntos.y, false, Image.FORMAT_RF)
	var color := Image.create_empty(g.puntos.x, g.puntos.y, false, Image.FORMAT_RGBA8)
	var cobre := Color(0.85, 0.55, 0.38)
	for y in g.puntos.y:
		for x in g.puntos.x:
			var i := g.indice(x, y)
			alturas.set_pixel(x, y, Color(g.alturas[i], 0, 0))
			# Mapa de color de Terrain3D: tinte del albedo y, en alfa, la rugosidad
			# (0,5 = sin cambio). Las vetas de los chasmos tiñen de cobre y brillan más.
			var v := g.veta[i]
			var c := Color.WHITE.lerp(cobre, v * 0.8)
			c.a = lerpf(0.5, 0.25, v)
			color.set_pixel(x, y, c)
	alturas.resize(ancho, alto, Image.INTERPOLATE_CUBIC)
	color.resize(ancho, alto, Image.INTERPOLATE_BILINEAR)

	var data = t.get(&"data")
	# Quitar las regiones anteriores.
	for reg in data.call(&"get_regions_active"):
		data.call(&"remove_region", reg, false)
	var esquina := mapa.global_transform * Vector3(g.origen.x, 0.0, g.origen.y)
	data.call(&"import_images", [alturas, null, color], Vector3(esquina.x, 0.0, esquina.z), mapa.global_position.y, 1.0)
	data.call(&"calc_height_range", true)
	data.call(&"update_maps")


static func guardar(t: Node3D) -> void:
	var data = t.get(&"data")
	data.call(&"save_directory", t.get(&"data_directory"))


## Altura de Terrain3D en un punto del mundo (NAN si no hay terreno ahí).
static func altura(t: Node3D, punto: Vector3) -> float:
	return t.get(&"data").call(&"get_height", punto)


## Baja las alturas de Terrain3D en un cuenco de `radio` alrededor de `punto`
## (un disparo que muerde la pared). Solo toca roca: lo que ya está por
## debajo de `umbral` sobre `base` es fondo navegable y no cambia.
## Devuelve {"cambio": bool, "abre": bool} (abre = algún punto pasó a navegable).
static func morder(t: Node3D, punto: Vector3, radio: float, profundidad: float, base: float, umbral: float) -> Dictionary:
	var data = t.get(&"data")
	var r := {"cambio": false, "abre": false}
	if data == null:
		return r
	var paso: float = maxf(t.get(&"vertex_spacing"), 0.25)
	var n := int(ceil(radio / paso))
	var regiones := {}
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var off := Vector2(ix, iy) * paso
			var d := off.length() / radio
			if d > 1.0:
				continue
			var p := Vector3(punto.x + off.x, 0.0, punto.z + off.y)
			var h: float = data.call(&"get_height", p)
			if is_nan(h) or h - base < umbral:
				continue
			var nueva := maxf(h - profundidad * (1.0 - d * d), base)
			data.call(&"set_height", p, nueva)
			r.cambio = true
			if nueva - base < umbral:
				r.abre = true
			if data.has_method(&"get_regionp"):
				var reg = data.call(&"get_regionp", p)
				if reg:
					regiones[reg] = true
	if not r.cambio:
		return r
	for reg in regiones:
		if reg.has_method(&"set_edited"):
			reg.call(&"set_edited", true)
	# 0 = mapa de alturas; solo las regiones tocadas.
	data.call(&"update_maps", 0, regiones.is_empty(), false)
	var col = t.get(&"collision")
	if col and col.has_method(&"update"):
		col.call(&"update", Vector2i(2147483647, 2147483647), true)
	return r
