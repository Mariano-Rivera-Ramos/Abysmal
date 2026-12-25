// Nube de humo del flak de Hadal: un cuadro de cara a la cámara que se abre, sube y
// se deshace en jirones, con un rescoldo del color del elemento que dura un instante.
// Las formas salen de una textura de ruido, más barata que calcularlo por píxel.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D ruido : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 color_nucleo : source_color = vec3(0.2, 0.13, 1.0);
uniform vec3 color_humo : source_color = vec3(0.81, 0.83, 0.85);
// Parte del color del elemento que coge el humo.
uniform float tinte = 0.3;
uniform float opacidad = 0.85;
uniform float energia_rescoldo = 2.5;
// 0..1 a lo largo de la vida de la nube.
instance uniform float progreso = 0.0;
// Cambia la forma de una nube a otra.
instance uniform float semilla = 0.0;
instance uniform float suavizado = 2.0;
instance uniform float adelanto = 0.0;

#include "res://nucleo/combate/cara_a_camara.gdshaderinc"
#include "res://nucleo/combate/borde_suave.gdshaderinc"

void vertex() {
	MODELVIEW_MATRIX = adelantar(cara_a_camara(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX), adelanto);
}

// Cuánto humo hay en `p` (el cuadro va de -1 a 1); por debajo de 0, nada.
float masa(vec2 p, float abierta) {
	vec2 q = p * mix(0.4, 0.55, abierta) + vec2(semilla, semilla * 1.7);
	float n = texture(ruido, q + vec2(0.0, progreso * 0.05)).r * 0.65
			+ texture(ruido, q * 2.3 - vec2(progreso * 0.08, 0.0)).r * 0.35;
	float hondo = 1.0 - length(p) / mix(0.3, 0.85, abierta);
	return hondo + (n - 0.5) * 1.3 - progreso * progreso * 0.75;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float abierta = 1.0 - pow(1.0 - progreso, 3.0);
	float m = masa(p, abierta);
	float densidad = smoothstep(0.0, 0.6, m) * (1.0 - smoothstep(0.8, 1.0, r));
	densidad *= borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);
	// Relieve: claro donde hay menos humo por encima, como alumbrado desde arriba.
	float alumbrado = clamp(0.4 + (m - masa(p + vec2(0.04, -0.1), abierta)) * 1.5, 0.0, 1.0);
	vec3 humo = mix(color_humo, color_nucleo, tinte) * mix(0.05, 0.42, alumbrado);
	float rescoldo = pow(1.0 - progreso, 6.0) * densidad * densidad * (1.0 - smoothstep(0.0, 0.6, r));
	float a = densidad * opacidad * (1.0 - smoothstep(0.55, 1.0, progreso));
	ALBEDO = humo * a + color_nucleo * rescoldo * energia_rescoldo;
	ALPHA = a;
}
