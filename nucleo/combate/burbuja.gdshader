// Burbuja de partícula, siempre de cara a la cámara. La iluminan las luces de
// la escena (en la oscuridad apenas se ve). COLOR.rgb es el calor con el que
// nace (brilla y se apaga) y COLOR.a su opacidad.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec3 color_agua : source_color = vec3(0.62, 0.68, 0.72);
uniform float energia_calor = 3.0;
// Color de bando del agua de la burbuja (negro = sin teñir). Solo se ve con luz.
uniform vec3 tinte : source_color = vec3(0.0);

#include "res://nucleo/combate/cara_a_camara.gdshaderinc"

void vertex() {
	MODELVIEW_MATRIX = cara_a_camara(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r > 1.0) {
		discard;
	}
	float aro = smoothstep(0.55, 0.92, r) * (1.0 - smoothstep(0.92, 1.0, r));
	float reflejo = 1.0 - smoothstep(0.0, 0.28, length(d - vec2(-0.38, -0.38)));
	float a = clamp(aro * 0.85 + reflejo * 0.9 + 0.06, 0.0, 1.0) * COLOR.a;
	// Normal de esfera para que la luz la recorra como a una burbuja.
	vec3 n = normalize(vec3(d.x, -d.y, sqrt(max(1.0 - r * r, 0.0))));
	NORMAL = n;
	ALBEDO = mix(color_agua, tinte, step(0.001, dot(tinte, vec3(1.0))) * 0.6);
	ROUGHNESS = 0.15;
	METALLIC = 0.0;
	EMISSION = COLOR.rgb * energia_calor * (aro + reflejo * 0.5 + 0.25);
	ALPHA = a;
}
