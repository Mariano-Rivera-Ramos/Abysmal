// Implosión del flak de Hadal, en un cuadro de cara a la cámara. Hebras de frío caen en
// espiral hacia un anillo que se rellena de fuera hacia dentro hasta ser un disco macizo;
// entonces se desploma, con el contorno roto a trazos cayendo detrás, y en `reventon`
// salta en chispas y deja una nube de nieve que cae despacio.
// Las formas salen de una textura de ruido, más barata que calcularlo por píxel.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D ruido : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 color_nucleo : source_color = vec3(0.2, 0.13, 1.0);
uniform vec3 color_escarcha : source_color = vec3(0.75, 0.85, 0.95);
// Partes de la vida en las que el disco está lleno y en la que salta en chispas.
uniform float lleno = 0.32;
uniform float reventon = 0.5;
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

// Radio del anillo ya abierto; 1 es el borde del área que daña, hasta donde llegan las hebras.
const float BORDE = 0.34;
const float TRAZOS = 13.0;
const float CHISPAS = 9.0;

float campana(float x, float ancho) {
	return exp(-x * x / (ancho * ancho));
}

float azar(float n) {
	return fract(sin(n * 91.7) * 4375.5);
}

// Luz (rgb) y opacidad de las hebras que caen hacia el centro, sin entrar en `nucleo`;
// `t` va de 0 a 1 hasta el reventón.
vec4 hebras(float r, float vuelta, float t, float nucleo, float s) {
	float ancho = mix(1.0, 0.45, t * t * t);
	// Ruido en polares: al avanzar `t` las hebras se acercan al centro girando. Las
	// vueltas son enteras para que cierren; sin mipmaps, o se vería la costura.
	float giro = vuelta + (1.0 - r) * 0.35 + t * 0.25;
	float hondo = log(max(r, 0.02)) * 0.22 + t * 0.5;
	float n = textureLod(ruido, vec2(giro * 3.0 + s, hondo + s * 1.7), 0.0).r;
	float dentro = 1.0 - smoothstep(ancho * 0.55, ancho, r);
	float hebra = smoothstep(0.56, 0.88, n) * dentro * smoothstep(nucleo, nucleo + 0.05, r) * smoothstep(0.0, 0.25, t);
	float cerca = 1.0 - smoothstep(nucleo, ancho, r);
	float sombra = dentro * 0.5 * smoothstep(0.0, 0.4, t);
	return vec4(mix(color_escarcha * 0.35, color_nucleo * 1.4, cerca) * hebra, max(sombra, hebra * 0.5));
}

// Luz (rgb) y opacidad del disco. `llenado` y `colapso` van de 0 a 1, uno tras otro.
vec4 disco(float r, float vuelta, float llenado, float colapso, float s) {
	float caida = colapso * colapso;
	float borde = BORDE * mix(0.72, 1.0, smoothstep(0.0, 1.0, llenado)) * mix(1.0, 0.12, caida);
	// El filo es algo irregular, para que parezca agua y no un círculo dibujado.
	float mella = textureLod(ruido, vec2(vuelta * 2.0 + s, progreso * 0.6 + s), 0.0).r - 0.5;
	float dentro = r / (borde * (0.96 + mella * 0.12));
	// Vetas que siguen cayendo hacia el centro, con el mismo truco que las hebras.
	float giro = vuelta + (1.0 - dentro) * 0.3 + llenado * 0.12 + colapso * 0.2;
	float hondo = log(max(dentro, 0.03)) * 0.2 + llenado * 0.45 + colapso * 0.5;
	float n = textureLod(ruido, vec2(giro * 3.0 + s, hondo + s * 1.7), 0.0).r;
	// El hueco del centro, que se cierra. Al final baja de cero para no dejar un punto.
	float hueco = mix(0.84, -0.25, llenado) + (n - 0.5) * 0.3 * smoothstep(0.0, 0.3, llenado);
	float masa = smoothstep(hueco - 0.05, hueco + 0.05, dentro) * (1.0 - smoothstep(0.96, 1.0, dentro));
	float frente = campana(dentro - hueco - 0.04, 0.07) * (1.0 - smoothstep(0.85, 1.0, llenado));
	float aro = campana(dentro - 0.94, 0.045) * (0.45 + 0.9 * n);
	float vetas = smoothstep(0.42, 0.85, n);
	// Cuanto más se comprime, más brilla.
	float apretado = caida * caida * (1.0 - 0.7 * dentro);
	vec3 luz = color_nucleo * (0.22 + 1.1 * vetas) + mix(color_nucleo, color_escarcha, 0.4) * (frente * 1.1 + aro * 1.5)
			+ mix(color_nucleo, color_escarcha, 0.7) * apretado * 2.5;
	return vec4(luz * (1.0 + caida * 0.6), 0.8) * masa * smoothstep(0.0, 0.12, llenado);
}

// El contorno que deja el disco al desplomarse: trazos sueltos que caen detrás de él.
vec3 contorno(float r, float vuelta, float colapso, float s) {
	float celda = vuelta * TRAZOS + s * 7.0;
	float cual = mod(floor(celda), TRAZOS);
	float trazo = 1.0 - smoothstep(0.24, 0.32, abs(fract(celda) - 0.5) * mix(0.8, 2.0, azar(cual + 5.0)));
	float donde = BORDE * mix(1.0, 0.2, pow(colapso, 3.0 + azar(cual + 1.0)));
	float visible = smoothstep(0.0, 0.15, colapso) * (1.0 - smoothstep(0.8, 1.0, colapso));
	return mix(color_nucleo, color_escarcha, 0.45) * trazo * campana(r - donde, 0.008) * visible * 1.2;
}

// Las chispas del final: rayas cortas que salen del punto; `t` va de 0 a 1.
vec3 chispas(float r, float vuelta, float t, float s) {
	float celda = vuelta * CHISPAS + s * 5.0;
	float cual = mod(floor(celda), CHISPAS);
	float suerte = azar(cual + floor(s * 50.0));
	float abierta = 1.0 - pow(1.0 - t, 3.0);
	float centro = mix(0.06, 0.35 + 0.5 * suerte, abierta);
	float largo = mix(0.05, 0.11, suerte) * (1.0 - 0.5 * t);
	// A lo ancho se mide en metros del cuadro, no en ángulo, para que no se abran en abanico.
	float ancho = (fract(celda) - mix(0.35, 0.65, azar(cual + 3.0))) / CHISPAS * TAU * r;
	float raya = campana(ancho, 0.01) * campana(r - centro, largo) * pow(1.0 - t, 1.5);
	float destello = campana(r, 0.13) * pow(1.0 - t, 6.0);
	return mix(color_nucleo, color_escarcha, 0.5) * (raya * 2.5 + destello * 3.0);
}

// Copos de una capa: como mucho uno por casilla, y dos de cada cinco casillas vacías.
float copos(vec2 q, float s) {
	vec2 casilla = floor(q);
	vec2 suerte = fract(sin(vec2(dot(casilla, vec2(127.1, 311.7)), dot(casilla, vec2(269.5, 183.3))) + s * 40.0) * 4375.5);
	float tamano = max(fract(suerte.x * 7.3 + suerte.y * 3.1) - 0.4, 0.0) * 0.27;
	return smoothstep(tamano, tamano * 0.3, length(fract(q) - mix(vec2(0.16), vec2(0.84), suerte))) * step(0.02, tamano);
}

// Luz (rgb) y opacidad de la nube de nieve: polvo tenue y dos capas de copos que se abren
// con el estallido y caen. Va en el mismo cuadro, así no gasta partículas.
vec4 nieve(vec2 p, float r, float t, float s) {
	float abierta = 1.0 - pow(1.0 - t, 4.0);
	vec2 caido = p - vec2(0.0, 0.12 * t * t);
	vec2 q = caido / mix(0.2, 0.8, abierta);
	float lejos = length(q);
	float n = texture(ruido, q * 0.4 + vec2(s, s * 1.7)).r;
	float apagado = 1.0 - smoothstep(0.3, 1.0, t);
	float polvo = smoothstep(0.1, 1.1, 1.0 - lejos + (n - 0.5) * 1.1) * n * 0.3 * apagado * apagado;
	// Las capas van giradas y caen a distinto paso, para que no se note la cuadrícula.
	vec2 girado = vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8);
	float copo = copos(girado * 9.0 + s * 9.0, s) + copos((q.yx - vec2(t * 0.12, 0.0)) * 14.0 + s * 5.0, s + 0.3) * 0.7;
	copo *= (1.0 - smoothstep(0.35, 1.1, lejos + (0.5 - n) * 0.8)) * apagado * (1.0 - smoothstep(0.85, 1.0, r));
	return vec4(color_escarcha * (polvo + copo) + color_nucleo * polvo * 0.6, polvo + copo * 0.5);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float vuelta = atan(p.y, p.x) / TAU + 0.5;
	vec4 c;
	if (progreso < reventon) {
		float colapso = clamp((progreso - lleno) / (reventon - lleno), 0.0, 1.0);
		// Las hebras se quedan fuera del hueco que deja el disco al desplomarse.
		c = hebras(r, vuelta, progreso / reventon, BORDE * mix(1.0, 0.2, pow(colapso, 3.5)), semilla);
		vec4 d = disco(r, vuelta, min(progreso / lleno, 1.0), colapso, semilla);
		c = d + c * (1.0 - d.a);
		c.rgb += contorno(r, vuelta, colapso, semilla);
	} else {
		float t = (progreso - reventon) / (1.0 - reventon);
		c = nieve(p, r, t, semilla);
		// Las chispas se van antes que la nieve.
		c.rgb += chispas(r, vuelta, min(t * 1.8, 1.0), semilla);
	}
	c *= borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
