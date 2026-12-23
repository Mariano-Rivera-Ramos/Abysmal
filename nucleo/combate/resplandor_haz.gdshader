// Resplandor tenue alrededor del chorro del Aliento: un cilindro ancho que brilla
// más en el centro y se desvanece hacia los bordes y hacia las dos puntas (sin
// borde duro). Aditivo.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.35, 0.08);
uniform float energia = 0.16;
// Radio de la malla respecto al del chorro.
uniform float veces = 3.5;
// Metros en los que se desvanece cada punta.
uniform float punta = 50.0;

#include "res://nucleo/combate/chorro_aliento.gdshaderinc"

varying float a_lo_largo;

void vertex() {
	VERTEX = en_chorro(VERTEX, veces);
	a_lo_largo = VERTEX.y;
}

void fragment() {
	// De frente (centro del cilindro en pantalla) = 1; de canto (borde) = 0.
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float al_extremo = min(a_lo_largo - cola, frente - a_lo_largo);
	float a = pow(f, 6.0) * smoothstep(0.0, max(min(punta, (frente - cola) * 0.5), 0.01), al_extremo) * grosor;
	ALBEDO = color * energia * a;
}
