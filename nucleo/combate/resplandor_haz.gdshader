// Resplandor tenue alrededor del rayo del Aliento: un cilindro ancho que brilla
// más en el centro y se desvanece hacia los bordes y hacia las dos puntas (sin
// borde duro). Aditivo.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.35, 0.08);
uniform float energia = 0.16;
uniform float intensidad = 1.0;
// Metros que mide el tramo visible y metros en los que se desvanece cada punta.
uniform float largo = 100.0;
uniform float punta = 50.0;

varying float a_lo_largo;

void vertex() {
	// El cilindro mide 1 de alto, centrado.
	a_lo_largo = VERTEX.y;
}

void fragment() {
	// De frente (centro del cilindro en pantalla) = 1; de canto (borde) = 0.
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float al_extremo = (0.5 - abs(a_lo_largo)) * largo;
	float a = pow(f, 6.0) * smoothstep(0.0, min(punta, largo * 0.5), al_extremo) * intensidad;
	ALBEDO = color * energia * a;
}
