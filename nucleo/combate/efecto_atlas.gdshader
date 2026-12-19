// Efecto animado desde un atlas de Blender (herramientas/blender/efectos_armas.py):
// explosión e impacto. Va sobre un QuadMesh que mira siempre a la cámara.
// Canales del atlas (en raíz cuadrada; aquí se elevan al cuadrado):
//   R espuma iluminada por fuera, G calor (luz del núcleo a través de la
//   espuma), B metal fundido, A opacidad.
// La espuma se pinta poco: en el abismo casi no hay luz que la alumbre. El
// calor se tiñe con el color del elemento; el metal fundido, siempre naranja.
// Sin niebla: con alfa premultiplicado se sumaría también donde no hay efecto
// y dejaría ver el cuadrado.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D atlas : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D profundidad : hint_depth_texture, filter_nearest;
uniform int columnas = 8;
uniform int filas = 8;
// 0..1 a lo largo de la animación. Mezcla dos fotogramas para que no salte.
uniform float progreso = 0.0;
uniform vec3 color_espuma : source_color = vec3(0.62, 0.66, 0.7);
// Luz que recibe la espuma de fuera: la de su propio núcleo ya va en G.
uniform float luz_espuma = 0.12;
uniform vec3 color_nucleo : source_color = vec3(1.0, 0.45, 0.2);
uniform float energia_calor = 4.0;
uniform vec3 color_metal : source_color = vec3(1.0, 0.5, 0.18);
uniform float energia_metal = 5.0;
uniform float opacidad = 1.0;
// Metros en los que el efecto se funde al cruzar un casco (sin cortes rectos).
uniform float suavizado = 2.0;
// Metros que el cuadro se adelanta hacia la cámara: el efecto es una bola, no
// un plano; así su mitad delantera tapa el casco en vez de cortarse contra él.
uniform float adelanto = 0.0;

void vertex() {
	vec3 escala = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat4 mundo = mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * escala.x, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * escala.y, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * escala.z, 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * mundo;
	// Se encoge lo mismo que se acerca: en pantalla mide igual.
	vec3 centro = MODELVIEW_MATRIX[3].xyz;
	float lejos = max(length(centro), 0.001);
	float k = 1.0 - min(adelanto, lejos * 0.5) / lejos;
	MODELVIEW_MATRIX[3].xyz = centro * k;
	MODELVIEW_MATRIX[0].xyz *= k;
	MODELVIEW_MATRIX[1].xyz *= k;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

vec4 celda(int i, vec2 uv) {
	int n = columnas * filas;
	i = clamp(i, 0, n - 1);
	vec2 tam = vec2(1.0 / float(columnas), 1.0 / float(filas));
	vec2 origen = vec2(float(i % columnas), float(i / columnas)) * tam;
	vec4 c = texture(atlas, origen + uv * tam);
	return vec4(c.rgb * c.rgb, c.a);
}

void fragment() {
	float n = float(columnas * filas - 1);
	float f = clamp(progreso, 0.0, 1.0) * n;
	int i = int(floor(f));
	vec4 c = mix(celda(i, UV), celda(i + 1, UV), fract(f));
	// Fundido suave contra la geometría que tiene detrás o atraviesa.
	float d = texture(profundidad, SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float escena = -p.z / p.w;
	float propio = -VERTEX.z;
	float blando = clamp((escena - propio) / max(suavizado, 0.01), 0.0, 1.0);
	float a = c.a * opacidad * blando;
	vec3 espuma = color_espuma * c.r * luz_espuma;
	// El calor más intenso se acerca al blanco sin perder el tono del elemento.
	vec3 calor = mix(color_nucleo, vec3(1.0, 0.92, 0.8), c.g * c.g * 0.5) * c.g * energia_calor;
	vec3 metal = color_metal * c.b * energia_metal;
	ALBEDO = espuma * a + (calor + metal) * opacidad * blando;
	ALPHA = a;
}
