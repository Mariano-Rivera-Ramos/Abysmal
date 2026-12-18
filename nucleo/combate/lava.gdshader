// Rayo de lava del Aliento de Batis: corre hacia el punto con vetas que se
// enfrían en negro rojizo y un alma casi blanca.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform float intensidad = 1.4;
uniform float velocidad = 2.5;
uniform float opacidad = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// UV.x da la vuelta al cilindro; UV.y recorre su largo.
	vec2 p = vec2(UV.x * 6.0, UV.y * 40.0 - TIME * velocidad * 6.0);
	float n = ruido(p) * 0.55 + ruido(p * 2.3 + 7.0) * 0.3 + ruido(p * 5.1) * 0.15;
	float alma = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	vec3 negro = vec3(0.18, 0.02, 0.0);
	vec3 rojo = vec3(1.0, 0.18, 0.02);
	vec3 naranja = vec3(1.0, 0.55, 0.1);
	vec3 blanco = vec3(1.0, 0.92, 0.7);
	vec3 c = mix(negro, rojo, smoothstep(0.2, 0.5, n));
	c = mix(c, naranja, smoothstep(0.5, 0.75, n));
	c = mix(c, blanco, alma * alma * smoothstep(0.35, 0.8, n));
	ALBEDO = c * intensidad * opacidad * (0.35 + alma);
}
