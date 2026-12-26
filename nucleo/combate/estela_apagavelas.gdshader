// El velo que arrastra el anillo de la Apagavelas: un tubo oscuro que se deshace
// hacia atrás, con el labio índigo delante. Es lo que se ve del pulso desde
// arriba, donde el anillo queda de canto. La malla es un cilindro de radio 1 y
// alto 1 con +Y hacia delante.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.2, 0.13, 1.0);
uniform float energia = 2.2;
uniform float opacidad = 1.0;
// Metros en los que se funde al cruzar el fondo, la roca o un casco.
uniform float suavizado = 14.0;

// 0 en la cola, 1 en el anillo.
varying float adelante;
varying vec3 sitio;

#include "res://nucleo/ruido.gdshaderinc"
#include "res://nucleo/combate/borde_suave.gdshaderinc"

void vertex() {
	adelante = VERTEX.y + 0.5;
	sitio = vec3(VERTEX.xz * 3.0, adelante * 3.0);
	// El borde del anillo está al 88 % de su malla (anillo_apagavelas).
	VERTEX.xz *= 0.88 * mix(0.75, 1.0, adelante);
}

void fragment() {
	float n = fbm(sitio + vec3(0.0, 0.0, TIME * 1.5));
	// Se rompe en jirones hacia la cola.
	float cuerpo = smoothstep(0.0, 1.0, adelante * 1.5 - (1.0 - n) * 0.8);
	float labio = pow(adelante, 24.0);
	float hilos = pow(ruido(vec3(sitio.xy * 5.0, adelante * 1.5 + TIME * 3.0)), 5.0) * adelante;
	// De canto el tubo se vería como un filo duro: ahí se desvanece.
	float canto = smoothstep(0.0, 0.35, abs(dot(normalize(NORMAL), normalize(VIEW))));
	canto *= borde_suave(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, suavizado);

	ALBEDO = color * energia * (labio + hilos * cuerpo * 0.6 + cuerpo * 0.04) * canto * opacidad;
	ALPHA = clamp(cuerpo * 0.4 + labio * 0.3, 0.0, 1.0) * canto * opacidad;
}
