// Bola de una explosión submarina: espuma de burbujas blanca alrededor de un
// núcleo incandescente (referencia: facciones/referencias/explosion-submarina).
// Cada elemento tiñe el núcleo con su color.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 color_espuma : source_color = vec3(0.86, 0.84, 0.86);
uniform vec3 color_nucleo : source_color = vec3(1.0, 0.55, 0.3);
// 0 = recién nacida, 1 = deshecha.
uniform float progreso = 0.0;
uniform float calor = 1.0;
uniform float opacidad = 1.0;
uniform float semilla = 0.0;
uniform float rugosidad_forma = 0.3;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3) + semilla);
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
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

varying float v_bulto;

void vertex() {
	vec3 p = VERTEX * 3.0 + vec3(0.0, -TIME * 0.6, 0.0);
	float b = fbm(p) - 0.5;
	v_bulto = b;
	// La bola se aplasta un poco al subir y se vuelve más grumosa al deshacerse.
	VERTEX += NORMAL * b * (rugosidad_forma + progreso * 0.25);
	VERTEX.y *= 1.0 + progreso * 0.15;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float espuma = fbm(vec3(UV * 18.0, semilla + TIME * 0.3));
	float puntos = smoothstep(0.62, 0.75, fbm(vec3(UV * 60.0, semilla)));
	ALBEDO = color_espuma * (0.55 + espuma * 0.6) - puntos * 0.25;
	ROUGHNESS = 0.6;
	// El núcleo se ve a través de la espuma donde la bola mira a la cámara.
	float centro = pow(1.0 - fresnel, 3.0);
	vec3 brasa = mix(color_nucleo, vec3(1.0, 0.93, 0.8), centro);
	// Espuma blanquecina por fuera; el núcleo de color solo asoma en el centro.
	vec3 luz = mix(color_espuma * 0.45, brasa * 2.2, centro * (0.4 + espuma));
	EMISSION = luz * calor * (0.35 + espuma * 0.9) - puntos * calor * 0.3;
	ALPHA = opacidad * clamp(0.55 + fresnel * 0.6 + espuma * 0.2 - progreso * 0.3, 0.0, 1.0);
}
