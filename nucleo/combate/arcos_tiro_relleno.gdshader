// Relleno de los arcos de tiro (ArcosTiro): una sola mancha del mismo tono para
// todas las naves elegidas. El stencil deja pintar cada píxel una vez: donde se
// solapan dos naves no se suman ni se ven los bordes de cada una.
// Como arcos_tiro.gdshader, se desvanece junto a la nave y descuenta la exposición.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
stencil_mode read, write, compare_not_equal, 77;

#include "res://nucleo/combate/arcos_tiro_comun.gdshaderinc"
