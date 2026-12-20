## Tema de la interfaz del astillero (Forja de Batis), escrito con ThemeGen.
## Para regenerarlo: abre este script en el editor y pulsa Archivo > Ejecutar
## (Ctrl+Mayús+X), o en consola:
##   godot --headless --script res://herramientas/temas/generar_temas.gd
## Esquinas achaflanadas (corner_detail = 1), bronce ennegrecido y carmesí:
## una consola de astillero, no una web.
@tool
extends ProgrammaticTheme

const UPDATE_ON_SAVE = true

# Paleta (biblia: metal oscuro, bronce, gemas; la tecnología solo da puntos de luz).
var fondo := Color(0.015, 0.035, 0.045, 0.86)
var fondo_hondo := Color(0.005, 0.015, 0.02, 0.94)
var bronce := Color(0.52, 0.36, 0.2)
var bronce_tenue := Color(0.3, 0.21, 0.12)
var carmesi := Color(0.95, 0.16, 0.1)
var brasa := Color(1.0, 0.55, 0.25)
var texto := Color(0.78, 0.9, 0.93)
var texto_tenue := Color(0.45, 0.55, 0.58)
var bloqueado := Color(0.32, 0.34, 0.35)
var cian := Color(0.35, 0.85, 0.95)


func setup() -> void:
	set_save_path("res://datos/temas/astillero_forja.tres")


func _chaflan(color_fondo: Color, color_borde: Color, grosor := 1, chaflan := 8) -> Dictionary:
	return stylebox_flat({
		bg_color = color_fondo,
		border_color = color_borde,
		border_ = border_width(grosor),
		corners_ = corner_radius(chaflan),
		corner_detail = 1,
		anti_aliasing = false,
		content_ = content_margins(10, 6, 10, 6),
	})


func define_theme() -> void:
	var fuente := SystemFont.new()
	fuente.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Sans-Serif"])
	fuente.font_weight = 500
	define_default_font(fuente)
	define_default_font_size(16)

	define_style("Label", {
		font_color = texto,
		font_shadow_color = Color(0, 0, 0, 0.8),
		shadow_offset_x = 1,
		shadow_offset_y = 1,
	})
	define_variant_style("Titulo", "Label", {
		font_size = 26,
		font_color = brasa,
	})
	define_variant_style("Subtitulo", "Label", {
		font_size = 13,
		font_color = texto_tenue,
	})
	define_variant_style("Cifra", "Label", {
		font_size = 20,
		font_color = cian,
	})

	define_style("PanelContainer", {
		panel = _chaflan(fondo, bronce_tenue, 1, 10),
	})
	define_variant_style("Ficha", "PanelContainer", {
		panel = merge(_chaflan(fondo_hondo, bronce, 2, 14), {content_ = content_margins(16, 12, 16, 12)}),
	})

	var boton := _chaflan(fondo, bronce_tenue)
	define_style("Button", {
		normal = boton,
		hover = merge(boton, {border_color = bronce, bg_color = Color(0.06, 0.07, 0.065, 0.92)}),
		pressed = merge(boton, {border_color = brasa, bg_color = Color(0.18, 0.05, 0.03, 0.95)}),
		hover_pressed = merge(boton, {border_color = brasa, bg_color = Color(0.22, 0.07, 0.04, 0.95)}),
		disabled = merge(boton, {border_color = Color(0.15, 0.15, 0.15), bg_color = Color(0.02, 0.025, 0.03, 0.7)}),
		focus = stylebox_empty({}),
		font_color = texto,
		font_hover_color = Color.WHITE,
		font_pressed_color = brasa,
		font_hover_pressed_color = brasa,
		font_disabled_color = bloqueado,
	})
	# Recuadro de un hueco alrededor de la nave.
	define_variant_style("Recuadro", "Button", {
		normal = merge(boton, {content_ = content_margins(12, 8, 12, 8)}),
		hover = merge(boton, {border_color = brasa, border_ = border_width(2), content_ = content_margins(12, 8, 12, 8)}),
		pressed = merge(boton, {border_color = carmesi, border_ = border_width(2), bg_color = Color(0.16, 0.03, 0.02, 0.94), content_ = content_margins(12, 8, 12, 8)}),
		hover_pressed = merge(boton, {border_color = carmesi, border_ = border_width(2), bg_color = Color(0.2, 0.04, 0.02, 0.94), content_ = content_margins(12, 8, 12, 8)}),
	})
	# Tarjeta de una nave en la barra de la flota.
	define_variant_style("BotonFlota", "Button", {
		normal = merge(boton, {chaflan_ = corner_radius(12), content_ = content_margins(14, 10, 14, 10)}),
		hover = merge(boton, {border_color = bronce, content_ = content_margins(14, 10, 14, 10)}),
		pressed = merge(boton, {border_color = brasa, border_ = border_width(2), bg_color = Color(0.14, 0.05, 0.03, 0.95), content_ = content_margins(14, 10, 14, 10)}),
		hover_pressed = merge(boton, {border_color = brasa, border_ = border_width(2), bg_color = Color(0.18, 0.06, 0.03, 0.95), content_ = content_margins(14, 10, 14, 10)}),
		font_size = 15,
	})
	# Opción de módulo en la ficha.
	define_variant_style("Opcion", "Button", {
		normal = merge(boton, {content_ = content_margins(12, 8, 12, 8)}),
		hover = merge(boton, {border_color = brasa, content_ = content_margins(12, 8, 12, 8)}),
		pressed = merge(boton, {border_color = carmesi, border_ = border_width(2), bg_color = Color(0.16, 0.03, 0.02, 0.94), content_ = content_margins(12, 8, 12, 8)}),
		disabled = merge(boton, {border_color = Color(0.12, 0.12, 0.12), bg_color = Color(0.015, 0.02, 0.025, 0.75), content_ = content_margins(12, 8, 12, 8)}),
	})

	define_style("ProgressBar", {
		background = _chaflan(fondo_hondo, bronce_tenue, 1, 4),
		fill = stylebox_flat({bg_color = carmesi, corners_ = corner_radius(4), corner_detail = 1}),
		font_color = texto,
	})
	define_style("TooltipPanel", {
		panel = _chaflan(fondo_hondo, bronce, 1, 6),
	})
	define_style("TooltipLabel", {
		font_color = texto,
	})
	define_style("HSeparator", {
		separator = stylebox_line({color = bronce_tenue, thickness = 1}),
	})
