// Onda de presión de una explosión submarina: una cáscara casi invisible que
// se abre muy rápido. Solo se ve su borde, como el aro de cavitación que
// blanquea el agua un instante.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.75, 0.85, 0.9);
uniform float intensidad = 1.0;

void fragment() {
	float n = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	// Se apaga justo en el contorno: un aro difuso, sin el filo de la malla.
	float borde = pow(1.0 - n, 5.0) * smoothstep(0.0, 0.35, n) * 3.0;
	ALBEDO = color * borde * intensidad;
}
