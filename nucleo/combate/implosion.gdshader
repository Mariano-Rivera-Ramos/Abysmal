// Implosión del flak de Hadal, en un cuadro de cara a la cámara. Hebras de frío caen en
// espiral hacia un círculo con el borde de escarcha, que se rellena de fuera hacia dentro:
// primero índigo, girando, y detrás negro. Lleno, se desploma, y en `reventon`
// salta en chispas con un estallido pequeño y muy brillante que deja una nube de nieve.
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

// Radio del círculo ya abierto; 1 es el borde del área que daña, hasta donde llegan las hebras.
const float BORDE = 0.32;
const float CHISPAS = 9.0;

float campana(float x, float ancho) {
	return exp(-x * x / (ancho * ancho));
}

float azar(float n) {
	return fract(sin(n * 91.7) * 4375.5);
}

// Ruido en polares: al avanzar `t` las vetas se acercan al centro girando. Las vueltas son
// enteras para que cierren; sin mipmaps, o se vería la costura.
float remolino(float r, float vuelta, float t, float s) {
	float giro = vuelta + (1.0 - r) * 0.35 + t * 0.25;
	return textureLod(ruido, vec2(giro * 3.0 + s, log(max(r, 0.02)) * 0.22 + t * 0.5 + s * 1.7), 0.0).r;
}

// Luz (rgb) y opacidad de las hebras que caen hacia el centro, sin entrar en `nucleo`.
vec4 hebras(float r, float n, float t, float nucleo) {
	float ancho = mix(1.0, 0.45, t * t * t);
	float dentro = 1.0 - smoothstep(ancho * 0.55, ancho, r);
	float hebra = smoothstep(0.56, 0.88, n) * dentro * smoothstep(nucleo, nucleo + 0.05, r) * smoothstep(0.0, 0.25, t);
	float cerca = 1.0 - smoothstep(nucleo, ancho, r);
	float sombra = dentro * 0.5 * smoothstep(0.0, 0.4, t);
	return vec4(mix(color_escarcha * 0.35, color_nucleo * 1.4, cerca) * hebra, max(sombra, hebra * 0.5));
}

// Luz (rgb) y opacidad del círculo de radio `borde`. Dos frentes van del borde al centro:
// el índigo y, detrás, el negro. `llenado` y `colapso` van de 0 a 1, uno tras otro.
vec4 disco(float r, float vuelta, float borde, float llenado, float colapso, float s) {
	float dentro = r / borde;
	float n = remolino(dentro, vuelta, llenado * 1.2 + colapso, s);
	float mella = (n - 0.5) * 0.5;
	// Acaban por debajo de cero para no dejar un punto en el centro.
	float indigo = mix(0.9, -0.3, smoothstep(0.0, 0.6, llenado)) + mella * smoothstep(0.0, 0.2, llenado);
	float negro = mix(1.25, -0.35, smoothstep(0.25, 1.0, llenado)) + mella;
	float masa = smoothstep(indigo - 0.06, indigo + 0.06, dentro);
	float apagado = smoothstep(negro - 0.12, negro + 0.12, dentro);
	vec3 luz = color_nucleo * (0.12 + 0.65 * smoothstep(0.4, 0.85, n)) * (1.0 - apagado);
	// Al final, comprimido, se enciende: es el punto que va a saltar.
	luz += mix(color_nucleo, color_escarcha, 0.7) * smoothstep(0.75, 1.0, colapso) * 3.0;
	return vec4(luz, mix(0.75, 1.0, apagado)) * masa * (1.0 - smoothstep(0.9, 1.02, dentro)) * smoothstep(0.0, 0.1, llenado);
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

// Luz (rgb) y opacidad del estallido: una bola pequeña casi blanca que se deshace por los
// bordes y se enfría al color de la gema.
vec4 estallido(vec2 p, float r, float t, float s) {
	float abierta = 1.0 - pow(1.0 - t, 4.0);
	float n = texture(ruido, p * mix(1.3, 0.8, abierta) + vec2(s, s * 1.7)).r;
	float bola = smoothstep(0.0, 0.5, 1.0 - r / mix(0.1, 0.42, abierta) + (n - 0.5) * 1.2 - t * t * 1.9);
	float halo = campana(r, 0.28) * pow(1.0 - t, 5.0);
	vec3 tono = mix(vec3(1.0), color_nucleo, smoothstep(0.0, 0.7, t + (0.5 - n) * 0.5));
	return vec4(tono * bola * mix(5.0, 0.8, abierta) * (0.4 + n) + mix(color_nucleo, color_escarcha, 0.4) * halo * 1.5, bola * 0.7);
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
		float llenado = min(progreso / lleno, 1.0);
		float t = progreso / reventon;
		float n = remolino(r, vuelta, t, semilla);
		float borde = BORDE * mix(0.72, 1.0, smoothstep(0.0, 1.0, llenado)) * mix(1.0, 0.12, colapso * colapso);
		c = hebras(r, n, t, borde);
		if (r < borde * 1.02) {
			vec4 d = disco(r, vuelta, borde, llenado, colapso, semilla);
			c = d + c * (1.0 - d.a);
		}
		float aro = campana(r - borde * (0.9 + 0.25 * n), 0.028) * smoothstep(0.0, 0.12, llenado) * n;
		c.rgb += mix(color_nucleo, color_escarcha, 0.35) * aro * 3.2;
	} else {
		float t = (progreso - reventon) / (1.0 - reventon);
		// El estallido y las chispas se van antes y dejan ver la nieve.
		vec4 e = estallido(p, r, min(t * 1.4, 1.0), semilla);
		c = e + nieve(p, r, t, semilla) * (1.0 - e.a);
		c.rgb += chispas(r, vuelta, min(t * 1.8, 1.0), semilla);
	}
	c *= borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
