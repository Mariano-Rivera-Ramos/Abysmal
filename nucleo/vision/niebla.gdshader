// Niebla de guerra en pantalla, en tres capas (dibujo de Mariano, 2026-12-18):
//   1. Cerca: lo que tus naves ven ahora, tal cual o aclarado si el perfil de
//      dificultad tiene realce de lectura.
//   2. Nebuloso: lo explorado que ya no ves. Se adivina el relieve tras una
//      bruma; no se ven las naves enemigas.
//   3. Opaco: lo nunca visto. Casi una pared de oscuridad.
// En las capas 2 y 3 se ve la onda del sonar: cada barrido sale de todas tus
// naves a la vez y los frentes se unen en una sola onda (el borde de la unión
// de los círculos). Dentro de la capa 1 la onda no se dibuja.
//
// Reconstruye el punto del mundo de cada píxel con la profundidad y mira su
// celda en la textura de visión. Se dibuja antes que los efectos transparentes
// (prioridad mínima), así los fogonazos, trazos y explosiones siempre se ven.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

const int MAX_NAVES = 32;
const int MAX_PINGS = 4;

uniform sampler2D pantalla : hint_screen_texture, filter_nearest;
uniform sampler2D profundidad : hint_depth_texture, filter_nearest;
// R = visible ahora (suavizado), G = explorado.
uniform sampler2D vision : filter_linear, repeat_disable;
// Rectángulo del mapa en XZ: origen (x, z) y tamaño (ancho, fondo).
uniform vec4 zona = vec4(-2500.0, -2500.0, 5000.0, 5000.0);
uniform float realce = 1.0;
// Prueba: la escena tal cual, sin círculos de visión (ni realce, ni borde, ni
// oscurecer lo de fuera). Solo alumbran las luces del mundo.
uniform bool sin_circulos = false;

group_uniforms nebuloso;
// Cuánto de la escena real se adivina tras la bruma.
uniform float penumbra_explorado = 0.5;
uniform vec3 color_bruma = vec3(0.04, 0.058, 0.07);
uniform float densidad_bruma = 0.5;

group_uniforms opaco;
uniform float penumbra_sin_explorar = 0.12;
uniform vec3 color_opaco = vec3(0.003, 0.004, 0.006);

group_uniforms borde;
uniform vec3 color_borde = vec3(0.35, 0.85, 1.0);
uniform float intensidad_borde = 1.0;

group_uniforms sonar;
// xz de cada nave propia que emite (w = 1 si cuenta).
uniform vec4 naves[MAX_NAVES];
uniform int cantidad_naves = 0;
// Radio actual del frente de la onda, en metros (negativo = sin onda).
uniform float radio_pulso = -1.0;
uniform float alcance_pulso = 1500.0;
uniform float ancho_pulso = 25.0;
uniform vec3 color_pulso = vec3(0.3, 0.95, 0.85);
uniform float intensidad_pulso = 1.0;
// Metros hasta la roca: una fila por nave y una columna por dirección
// (PerfilRocaSonar). Tras ella la onda avanza a `freno_roca` de su velocidad.
uniform sampler2D perfil_roca : filter_nearest, repeat_enable;
uniform float freno_roca = 1.0;
// Pings: origen (x, z), radio de la onda y hasta dónde revela, en metros.
uniform vec4 pings[MAX_PINGS];
// Color de cada onda (rgb) y metros a los que se apaga (a).
uniform vec4 colores_ping[MAX_PINGS];
uniform int cantidad_pings = 0;
uniform float intensidad_ping = 1.0;

group_uniforms;
// Altura del plano que se usa donde no hay geometría (agua de fondo).
uniform float plano_fondo = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec3 c = texture(pantalla, SCREEN_UV).rgb;
	float z = texture(profundidad, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 mundo = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	if (z <= 0.000001) {
		// Sin geometría: el rayo de la cámara contra el plano del fondo.
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 dir = normalize(mundo - cam);
		float t = dir.y < -0.001 ? (plano_fondo - cam.y) / dir.y : 100000.0;
		mundo = cam + dir * t;
	}
	vec2 uv = (mundo.xz - zona.xy) / zona.zw;
	vec2 m = texture(vision, uv).rg;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		m = vec2(0.0);
	}
	float visto = smoothstep(0.0, 1.0, m.r);
	float explorado = max(m.g, m.r);

	// 1. Cerca: levanta las sombras más que las luces (una curva, no un
	// multiplicador), así los cascos oscuros se despegan del fondo sin que las
	// gemas y los fogonazos se quemen.
	float gamma = 1.0 / (1.0 + 0.6 * realce);
	vec3 cerca = pow(max(c, vec3(0.0)), vec3(gamma)) * (1.0 + 0.25 * realce);

	// 2. Nebuloso: la escena apagada y desaturada tras una bruma clara.
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 apagada = mix(c, vec3(lum), 0.7) * penumbra_explorado;
	vec3 nebuloso = mix(apagada, color_bruma, densidad_bruma);

	// 3. Opaco: casi nada atraviesa.
	vec3 opaco = mix(color_opaco, c, penumbra_sin_explorar);

	vec3 fuera = mix(opaco, nebuloso, explorado);
	vec3 color = mix(fuera, cerca, visto);

	// Borde de lo que ves: una línea tenue que dice hasta dónde llega tu vista.
	float borde = smoothstep(0.3, 0.5, m.r) * (1.0 - smoothstep(0.5, 0.65, m.r));
	color += color_borde * borde * 0.025 * intensidad_borde;
	if (sin_circulos) {
		color = c;
	}

	// Onda de sonar: distancia a la nave propia más cercana. El nivel
	// d = radio es el borde de la unión de los círculos: una sola onda.
	if (radio_pulso > 0.0 && cantidad_naves > 0) {
		float d = 1e9;
		for (int i = 0; i < MAX_NAVES; i++) {
			if (i >= cantidad_naves) {
				break;
			}
			vec2 hacia = mundo.xz - naves[i].xy;
			float suya = length(hacia);
			// La roca solo aleja: si ya pierde o no llega, no hace falta mirarla.
			if (freno_roca < 1.0 && suya < min(d, alcance_pulso)) {
				vec2 celda = vec2(atan(hacia.y, hacia.x) / TAU, (float(i) + 0.5) / float(MAX_NAVES));
				float roca = textureLod(perfil_roca, celda, 0.0).r;
				suya += max(suya - roca, 0.0) * (1.0 / freno_roca - 1.0);
			}
			d = min(d, suya);
		}
		float frente = 1.0 - smoothstep(0.0, ancho_pulso, abs(d - radio_pulso));
		// Una estela suave detrás del frente.
		float estela = (1.0 - smoothstep(0.0, ancho_pulso * 6.0, radio_pulso - d)) * step(d, radio_pulso) * 0.25;
		float vida = 1.0 - smoothstep(alcance_pulso * 0.6, alcance_pulso, radio_pulso);
		float onda = (frente + estela) * vida * (1.0 - visto);
		color += color_pulso * onda * 0.06 * intensidad_pulso;
	}

	// Pings: una onda viva hasta donde revela y tenue hasta donde se oye.
	for (int i = 0; i < min(cantidad_pings, MAX_PINGS); i++) {
		float r = pings[i].z;
		float fin = colores_ping[i].a;
		float d = distance(mundo.xz, pings[i].xy);
		float frente = 1.0 - smoothstep(0.0, ancho_pulso, abs(d - r));
		float estela = (1.0 - smoothstep(0.0, ancho_pulso * 8.0, r - d)) * step(d, r) * 0.3;
		float vida = mix(1.0, 0.35, step(pings[i].w, r)) * (1.0 - smoothstep(fin * 0.85, fin, r));
		color += colores_ping[i].rgb * (frente + estela) * vida * 0.25 * intensidad_ping;
	}

	ALBEDO = color;
	ALPHA = 1.0;
}
