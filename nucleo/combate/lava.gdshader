// Chorro del Aliento de Batis: la misma espuma ardiente de las explosiones
// (efecto_atlas.gdshader) estirada a lo largo del rayo, con grumos que corren,
// un alma casi blanca, costra oscura y una funda de vapor. El borde lo recorta
// el ruido: nunca se ve el cilindro.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color_nucleo : source_color = vec3(1.0, 0.42, 0.1);
uniform vec3 color_espuma : source_color = vec3(0.62, 0.66, 0.7);
uniform float energia_calor = 2.3;

// La funda de vapor mide esto respecto al chorro.
const float FUNDA = 1.7;

varying vec3 en_metros;
varying vec3 camara;
varying float ancho_aqui;

#include "res://nucleo/combate/chorro_aliento.gdshaderinc"
#include "res://nucleo/ruido.gdshaderinc"

void vertex() {
	VERTEX = en_chorro(VERTEX, FUNDA);
	ancho_aqui = ancho_en(VERTEX.y);
	en_metros = VERTEX;
	camara = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float ancho = max(radio * ancho_aqui, 0.05);
	vec3 dir = normalize(en_metros - camara);
	float plano = max(dot(dir.xz, dir.xz), 0.02);
	// Donde la mirada pasa más cerca del eje: r = 0 en el centro del chorro, 1 en
	// su borde y FUNDA en el de la funda de vapor.
	float t = clamp(-dot(en_metros.xz, dir.xz) / plano, 0.0, ancho * 6.0);
	vec3 centro = en_metros + dir * t;
	float r = length(centro.xz) / ancho;
	// La cara del chorro que mira a la cámara: da bulto a los grumos.
	vec3 cara = centro - dir * sqrt(max(1.0 - r * r, 0.0) / plano) * ancho;

	float corre = TIME * 9.0;
	float grumos = fbm(vec3(cara.xz * 2.2, cara.y * 0.95) / radio - vec3(0.0, 0.0, corre));
	float hondo = fbm(vec3(centro.xz * 1.6, centro.y * 0.35) / radio - vec3(5.0, 3.0, corre * 1.3));
	// Donde se estrecha, el ruido se lo come: acaba en jirones y no en una aguja.
	float roto = 1.0 - ancho_aqui;
	float borde = r + (grumos - 0.45) * (0.9 + roto) + roto * 0.35
			+ roto * 2.6 * max(hondo - 0.42, 0.0);
	float cuerpo = 1.0 - smoothstep(0.72, 0.95, borde);
	// Las dos puntas también se deshacen.
	float punta = min(en_metros.y - cola, frente - en_metros.y) / radio;
	cuerpo *= smoothstep(0.0, 1.0, punta + (grumos - 0.5) * 1.5);

	float alma = 1.0 - smoothstep(0.0, 0.6, r + (hondo - 0.42) * 1.5);
	float costra = smoothstep(0.42, 0.6, grumos) * (1.0 - alma * 0.8);
	float calor = clamp(0.35 + 0.75 * alma + (0.5 - grumos) * 1.1, 0.0, 1.0) * (1.0 - costra * 0.75) * cuerpo;
	float vapor = (1.0 - smoothstep(0.7, FUNDA, r + (hondo - 0.3) * 0.9)) * (1.0 - cuerpo) * grosor * clamp(punta, 0.0, 1.0);

	vec3 lava = mix(color_nucleo, vec3(1.0, 0.92, 0.8), calor * calor * 0.55) * calor * energia_calor;
	vec3 bruma = mix(color_espuma, color_nucleo, 0.7) * vapor * 0.10;
	ALBEDO = lava + bruma;
	ALPHA = clamp(cuerpo * 0.9 + vapor * 0.18, 0.0, 1.0);
}
