// Implosión del flak de Hadal, en un cuadro de cara a la cámara. Primero traga: hebras
// de frío que caen en espiral hacia un núcleo negro que apaga lo que tiene detrás. En
// `reventon` el núcleo se cierra y revienta en una nube de escarcha pequeña.
// Las formas salen de una textura de ruido, más barata que calcularlo por píxel.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D ruido : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 color_nucleo : source_color = vec3(0.2, 0.13, 1.0);
uniform vec3 color_escarcha : source_color = vec3(0.75, 0.85, 0.95);
// Parte de la vida en la que deja de tragar y revienta.
uniform float reventon = 0.55;
// 0..1 a lo largo de la vida.
instance uniform float progreso = 0.0;
// Cambia la forma de una a otra.
instance uniform float semilla = 0.0;
instance uniform float suavizado = 2.0;
instance uniform float adelanto = 0.0;

#include "res://nucleo/combate/cara_a_camara.gdshaderinc"
#include "res://nucleo/combate/borde_suave.gdshaderinc"

void vertex() {
	MODELVIEW_MATRIX = adelantar(cara_a_camara(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX), adelanto);
}

float campana(float x, float ancho) {
	return exp(-x * x / (ancho * ancho));
}

// Luz (rgb) y opacidad mientras traga; `t` va de 0 a 1.
vec4 tragar(vec2 p, float r, float t) {
	float ancho = mix(1.0, 0.3, t * t * t);
	float nucleo = 0.26 * smoothstep(0.0, 0.6, t) * (1.0 - smoothstep(0.8, 1.0, t));
	// Ruido en polares: al avanzar `t` las hebras se acercan al centro girando. Las
	// vueltas son enteras para que cierren; sin mipmaps, o se vería la costura.
	float vuelta = atan(p.y, p.x) / TAU + (1.0 - r) * 0.35 + t * 0.25;
	float hondo = log(max(r, 0.02)) * 0.22 + t * 0.5 + semilla;
	float hebras = textureLod(ruido, vec2(vuelta * 2.0 + semilla, hondo), 0.0).r * 0.6
			+ textureLod(ruido, vec2(vuelta * 5.0, hondo * 1.6 + 0.3), 0.0).r * 0.4;
	float dentro = 1.0 - smoothstep(ancho * 0.35, ancho, r);
	float hebra = smoothstep(0.42, 0.75, hebras) * dentro * smoothstep(nucleo, nucleo + 0.05, r) * smoothstep(0.0, 0.25, t);
	float aro = campana(r - nucleo * (0.9 + 0.25 * hebras), 0.028) * smoothstep(0.0, 0.3, t) * hebras;
	float negro = (1.0 - smoothstep(nucleo * 0.85, nucleo + 0.02, r)) * step(0.001, nucleo);
	float sombra = max(negro, dentro * 0.65 * smoothstep(0.0, 0.4, t));
	float cerca = 1.0 - smoothstep(nucleo, ancho, r);
	vec3 luz = mix(color_escarcha * 0.35, color_nucleo * 2.2, cerca) * hebra
			+ mix(color_nucleo, color_escarcha, 0.35) * aro * 3.2;
	return vec4(luz, max(sombra, hebra * 0.5));
}

// Lo mismo para el reventón del final.
vec4 reventar(vec2 p, float r, float t) {
	float abierta = 1.0 - pow(1.0 - t, 3.0);
	vec2 q = p * mix(0.5, 0.7, abierta) + vec2(semilla, semilla * 1.7);
	float n = texture(ruido, q).r * 0.65 + texture(ruido, q * 2.3).r * 0.35;
	float masa = 1.0 - r / mix(0.15, 0.55, abierta) + (n - 0.5) * 1.3 - t * t * 0.75;
	float nube = smoothstep(0.0, 0.6, masa) * (1.0 - smoothstep(0.5, 1.0, t));
	float chispa = campana(r, mix(0.1, 0.25, abierta)) * pow(1.0 - t, 5.0) * 3.0;
	float onda = campana(r - mix(0.1, 0.8, abierta), 0.03) * pow(1.0 - t, 3.0) * 0.22 * n;
	vec3 luz = mix(color_escarcha, color_nucleo, 0.25) * nube * mix(0.12, 0.4, n)
			+ mix(color_nucleo, color_escarcha, 0.4) * chispa + color_escarcha * onda;
	return vec4(luz, nube * 0.75);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec4 c = progreso < reventon ? tragar(p, r, progreso / reventon)
			: reventar(p, r, (progreso - reventon) / (1.0 - reventon));
	c *= borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
