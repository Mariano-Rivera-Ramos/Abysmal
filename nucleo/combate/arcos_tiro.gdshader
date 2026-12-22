// Arcos de tiro (ArcosTiro): relleno tenue y líneas finas, planos bajo el casco.
// Se desvanecen junto a la nave para no velarla, y no les afecta la niebla
// del agua ni la exposición de la escena (atenuacion = 1 / exposición).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "res://nucleo/combate/arcos_tiro_comun.gdshaderinc"
