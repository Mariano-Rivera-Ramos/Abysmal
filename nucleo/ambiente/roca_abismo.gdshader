// Roca del Abismo: basalto oscuro con estrías verticales en las paredes,
// sedimento en el fondo y vetas de cobre y bronce en los chasmos.
// COLOR.r del vértice = fuerza de la veta y COLOR.b = 0 (lo escribe MapaAbismo).
// Una malla sin colores llega en blanco (b = 1): así no le salen vetas.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

group_uniforms roca;
uniform vec3 color_roca : source_color = vec3(0.17, 0.175, 0.19);
uniform vec3 color_roca_clara : source_color = vec3(0.32, 0.31, 0.32);
uniform vec3 color_sedimento : source_color = vec3(0.25, 0.255, 0.245);
uniform float escala_detalle = 0.08;
uniform float estrias = 0.6;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.85;

group_uniforms vetas;
uniform vec3 color_cobre : source_color = vec3(0.55, 0.28, 0.12);
uniform vec3 color_bronce : source_color = vec3(0.45, 0.36, 0.16);
uniform float brillo_veta : hint_range(0.0, 4.0) = 0.15;
uniform float escala_veta = 0.025;

varying vec3 pos_mundo;
varying vec3 normal_mundo;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float ruido(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				   mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				   mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(normal_mundo);
	float pared = 1.0 - smoothstep(0.35, 0.8, n.y);
	vec3 p = pos_mundo * escala_detalle;

	// Paredes: estrías verticales (estiramos el ruido en Y).
	float estria = fbm(vec3(p.x * 2.0, p.y * 0.15, p.z * 2.0));
	// Superficies horizontales: ruido redondo.
	float manchas = fbm(p * 0.6);
	float d = mix(manchas, mix(manchas, estria, estrias), pared);

	vec3 roca = mix(color_roca, color_roca_clara, smoothstep(0.4, 0.85, d));
	// El suelo navegable (cerca de altura 0) lleva sedimento.
	float suelo = (1.0 - pared) * (1.0 - smoothstep(4.0, 14.0, pos_mundo.y));
	vec3 albedo = mix(roca, color_sedimento * (0.8 + 0.4 * manchas), suelo);

	// Vetas de cobre y bronce: líneas finas y sinuosas en la roca de los chasmos.
	// Las vetas están en las paredes de los chasmos, casi nada en lo horizontal.
	float fuerza = COLOR.r * (1.0 - COLOR.b) * (0.05 + 0.95 * pared);
	float emision_veta = 0.0;
	if (fuerza > 0.001) {
		vec3 q = pos_mundo * escala_veta;
		float linea = abs(fbm(q + vec3(0.0, q.y * 0.5, 0.0)) - 0.5);
		float veta = (1.0 - smoothstep(0.0, 0.025, linea)) * fuerza;
		vec3 metal = mix(color_cobre, color_bronce, ruido(q * 3.0));
		albedo = mix(albedo, metal, veta);
		METALLIC = veta * 0.8;
		emision_veta = veta;
		EMISSION = metal * veta * brillo_veta;
	}

	ALBEDO = albedo;
	ROUGHNESS = mix(rugosidad, 0.45, emision_veta);
	SPECULAR = 0.3;
}
