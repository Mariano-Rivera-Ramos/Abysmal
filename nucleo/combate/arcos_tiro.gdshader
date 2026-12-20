// Arcos de tiro (ArcosTiro): relleno tenue y líneas finas, planos bajo el casco.
// Se desvanecen junto a la nave para no velarla, y no les afecta la niebla
// del agua ni la exposición de la escena (atenuacion = 1 / exposición).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;

uniform float atenuacion = 1.0;
instance uniform float radio_nave = 20.0;

varying float dist;

void vertex() {
	dist = length(VERTEX.xz);
}

void fragment() {
	float cerca = smoothstep(radio_nave * 1.1, radio_nave * 2.5, dist);
	ALBEDO = COLOR.rgb * atenuacion;
	ALPHA = clamp(COLOR.a * cerca, 0.0, 1.0);
}
