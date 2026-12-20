// Resplandor tenue alrededor del rayo del Aliento: un cilindro ancho que brilla
// más en el centro y se desvanece hacia los bordes (sin borde duro). Aditivo.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.35, 0.08);
uniform float energia = 0.6;
uniform float intensidad = 1.0;

void fragment() {
	// De frente (centro del cilindro en pantalla) = 1; de canto (borde) = 0.
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = pow(f, 3.0) * intensidad;
	ALBEDO = color * energia * a;
}
