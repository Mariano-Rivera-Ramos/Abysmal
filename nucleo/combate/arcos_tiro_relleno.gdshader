// Relleno de los arcos de tiro (ArcosTiro): una sola mancha del mismo tono para
// todas las naves elegidas. El stencil deja pintar cada píxel una vez: donde se
// solapan dos naves no se suman ni se ven los bordes de cada una.
// Como arcos_tiro.gdshader, se desvanece junto a la nave y descuenta la exposición.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
stencil_mode read, write, compare_not_equal, 77;

uniform float atenuacion = 1.0;
instance uniform float radio_nave = 20.0;

varying float dist;

void vertex() {
	dist = length(VERTEX.xz);
}

void fragment() {
	float cerca = smoothstep(radio_nave * 1.1, radio_nave * 2.5, dist);
	// Lo transparente junto a la nave no marca el stencil: ahí puede pintar otra.
	if (cerca < 0.5) {
		discard;
	}
	ALBEDO = COLOR.rgb * atenuacion;
	ALPHA = clamp(COLOR.a, 0.0, 1.0);
}
