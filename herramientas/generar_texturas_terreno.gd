## Genera las texturas del terreno (sedimento y roca) y el recurso de Terrain3D
## que las usa. Son procedurales y tileables: un punto de partida hasta tener
## texturas pintadas o escaneadas.
## Uso: godot --headless --path . -s res://herramientas/generar_texturas_terreno.gd [-- --rehacer]
## Con Terrain3D instalado crea también datos/terreno/recursos_abismo.tres.
extends SceneTree

const LADO := 512
const CARPETA := "res://datos/terreno/texturas/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	# Las texturas solo se rehacen con --rehacer: así una segunda pasada (ya
	# importadas) crea el recurso de Terrain3D sin invalidarlas.
	if "--rehacer" in OS.get_cmdline_user_args() or not FileAccess.file_exists(CARPETA + "roca_albedo_altura.png"):
		_texturas()
	if not ResourceLoader.exists(CARPETA + "roca_albedo_altura.png"):
		print("Importa las texturas (abre el editor o usa --import) y vuelve a ejecutar para crear el recurso de Terrain3D.")
	elif ClassDB.class_exists(&"Terrain3DAssets"):
		_recursos()
	else:
		print("Terrain3D no está instalado: solo se generan las texturas.")
	print("Texturas de terreno listas.")
	quit()


func _texturas() -> void:
	# Sedimento: limo fino, oscuro y frío, con manchas suaves.
	_textura("sedimento", 11, 0.012, 3, Color(0.16, 0.17, 0.17), Color(0.26, 0.27, 0.26), 0.95, 2.0)
	# Roca: basalto con vetas y grietas, más contraste.
	_textura("roca", 23, 0.02, 6, Color(0.1, 0.105, 0.115), Color(0.3, 0.29, 0.3), 0.8, 7.0)


## Albedo con la altura en alfa, y normal con la rugosidad en alfa: el formato
## empaquetado que pide Terrain3D.
func _textura(nombre: String, s: int, frecuencia: float, octavas: int, oscuro: Color, claro: Color, rugosidad: float, relieve: float) -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = s
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = frecuencia
	ruido.fractal_octaves = octavas
	ruido.fractal_type = FastNoiseLite.FRACTAL_RIDGED if nombre == "roca" else FastNoiseLite.FRACTAL_FBM
	var alto := ruido.get_seamless_image(LADO, LADO, false, false, 0.15, true)
	alto.convert(Image.FORMAT_RGBA8)
	var detalle := FastNoiseLite.new()
	detalle.seed = s + 1
	detalle.frequency = frecuencia * 6.0
	var fino := detalle.get_seamless_image(LADO, LADO, false, false, 0.15, true)

	var albedo := Image.create_empty(LADO, LADO, false, Image.FORMAT_RGBA8)
	var normal: Image = alto.duplicate()
	normal.bump_map_to_normal_map(relieve)
	for y in LADO:
		for x in LADO:
			var h := alto.get_pixel(x, y).r
			var f := fino.get_pixel(x, y).r
			var c := oscuro.lerp(claro, clampf(h * 0.8 + f * 0.3 - 0.1, 0.0, 1.0))
			c.a = h
			albedo.set_pixel(x, y, c)
			var n := normal.get_pixel(x, y)
			n.a = clampf(rugosidad - f * 0.1, 0.0, 1.0)
			normal.set_pixel(x, y, n)
	albedo.save_png(CARPETA + "%s_albedo_altura.png" % nombre)
	normal.save_png(CARPETA + "%s_normal_rugosidad.png" % nombre)
	_ajustes_importacion(CARPETA + "%s_albedo_altura.png" % nombre, false)
	_ajustes_importacion(CARPETA + "%s_normal_rugosidad.png" % nombre, true)


## Terrain3D pide todas las texturas del mismo tamaño y formato, con mipmaps.
func _ajustes_importacion(ruta: String, es_normal: bool) -> void:
	var f := FileAccess.open(ruta + ".import", FileAccess.WRITE)
	f.store_string("""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%s"

[params]

compress/mode=2
compress/high_quality=true
compress/channel_pack=0
mipmaps/generate=true
roughness/mode=0
process/fix_alpha_border=false
process/normal_map_invert_y=false
detect_3d/compress_to=0
compress/normal_map=%d
""" % [ruta, 2 if es_normal else 0])


func _recursos() -> void:
	var assets = ClassDB.instantiate(&"Terrain3DAssets")
	var nombres := ["sedimento", "roca"]
	var escalas := [0.08, 0.05]
	for k in nombres.size():
		var t = ClassDB.instantiate(&"Terrain3DTextureAsset")
		t.set(&"name", nombres[k].capitalize())
		t.set(&"id", k)
		t.set(&"albedo_texture", load(CARPETA + "%s_albedo_altura.png" % nombres[k]))
		t.set(&"normal_texture", load(CARPETA + "%s_normal_rugosidad.png" % nombres[k]))
		t.set(&"uv_scale", escalas[k])
		t.set(&"detiling_rotation", 0.3)
		assets.call(&"set_texture_asset", k, t)
	var err := ResourceSaver.save(assets, PuenteTerrain3D.RECURSOS)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [PuenteTerrain3D.RECURSOS, err])
