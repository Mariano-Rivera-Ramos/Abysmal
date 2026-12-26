// El pulso de la Apagavelas visto de frente: un borde índigo fino y desigual, y
// dentro un velo negro que tapa la luz, con hilos que el centro se bebe. La malla
// es un cuadro de lado 2 (radio 1).
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.2, 0.13, 1.0);
uniform float energia = 3.0;
uniform float opacidad = 1.0;
// Metros en los que se funde al cruzar el fondo, la roca o un casco.
uniform float suavizado = 14.0;

#include "res://nucleo/ruido.gdshaderinc"
#include "res://nucleo/combate/borde_suave.gdshaderinc"

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 dir = p / max(r, 0.001);
	float n = fbm(vec3(dir * 3.0, r * 2.5 + TIME * 1.5));
	// El borde ondula, pero nunca llega al filo de la malla.
	float d = r - 0.88 + (n - 0.47) * 0.12;
	float filo = exp(-d * d / 0.0006);
	float halo = exp(-d * d / 0.012) * 0.22;
	float dentro = 1.0 - smoothstep(-0.02, 0.05, d);
	// Hilos que corren hacia el centro.
	float hilos = pow(ruido(vec3(dir * 14.0, r * 4.0 + TIME * 5.0)), 5.0) * smoothstep(0.15, 0.85, r) * dentro;
	float velo = dentro * mix(0.35, 0.85, smoothstep(0.0, 0.8, r)) * (0.75 + 0.5 * (n - 0.47));

	vec3 luz = color * energia * (filo * (0.5 + n) + halo + hilos * 0.5) + vec3(0.7, 0.75, 1.0) * filo * filo * 0.5;
	float fin = (1.0 - smoothstep(0.95, 1.0, r)) * borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);
	ALBEDO = luz * opacidad * fin;
	ALPHA = clamp(velo + filo * 0.5, 0.0, 1.0) * opacidad * fin;
}
