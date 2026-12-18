// Niebla de guerra en pantalla. Reconstruye el punto del mundo de cada píxel
// con la profundidad, mira su celda en la textura de visión y:
//   - lo que tus naves ven ahora se realza para leerlo bien (realce de lectura),
//   - lo explorado que ya no ves queda en penumbra, frío y desaturado,
//   - lo nunca visto casi desaparece en la oscuridad.
// Se dibuja antes que los efectos transparentes (prioridad mínima), así los
// fogonazos, trazos y explosiones siempre se ven: la luz delata.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D pantalla : hint_screen_texture, filter_nearest;
uniform sampler2D profundidad : hint_depth_texture, filter_nearest;
// R = visible ahora (suavizado), G = explorado.
uniform sampler2D vision : filter_linear, repeat_disable;
// Rectángulo del mapa en XZ: origen (x, z) y tamaño (ancho, fondo).
uniform vec4 zona = vec4(-2500.0, -2500.0, 5000.0, 5000.0);
uniform float penumbra_explorado = 0.35;
uniform float penumbra_sin_explorar = 0.05;
uniform float realce = 1.0;
uniform vec3 tinte_memoria = vec3(0.75, 0.9, 1.0);
uniform vec3 color_borde = vec3(0.35, 0.85, 1.0);
uniform float intensidad_borde = 1.0;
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
	float visto = m.r;
	float explorado = max(m.g, visto);

	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float memoria = mix(penumbra_sin_explorar, penumbra_explorado, explorado);
	vec3 recuerdo = mix(c, vec3(lum) * tinte_memoria, 0.65) * memoria;
	// Realce de lectura: levanta las sombras más que las luces (una curva, no
	// un multiplicador), así los cascos oscuros se despegan del fondo sin que
	// las gemas y los fogonazos se quemen.
	float gamma = 1.0 / (1.0 + 0.6 * realce);
	vec3 realzado = pow(max(c, vec3(0.0)), vec3(gamma)) * (1.0 + 0.25 * realce);
	vec3 color = mix(recuerdo, realzado, smoothstep(0.0, 1.0, visto));

	// Borde de lo que ves: una línea tenue que dice hasta dónde llega tu vista.
	float borde = smoothstep(0.3, 0.5, visto) * (1.0 - smoothstep(0.5, 0.65, visto));
	color += color_borde * borde * 0.025 * intensidad_borde;

	ALBEDO = color;
	ALPHA = 1.0;
}
