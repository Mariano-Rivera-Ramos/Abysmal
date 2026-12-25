// Funde un efecto translúcido contra lo que tiene detrás o atraviesa, sin cortes
// rectos: 0 donde toca la superficie, 1 a `metros` de ella. Solo en fragment().
uniform sampler2D profundidad : hint_depth_texture, filter_nearest;

float borde_suave(vec2 en_pantalla, mat4 inv_proyeccion, float z_vista, float metros) {
	vec4 p = inv_proyeccion * vec4(en_pantalla * 2.0 - 1.0, texture(profundidad, en_pantalla).r, 1.0);
	return clamp((z_vista - p.z / p.w) / max(metros, 0.01), 0.0, 1.0);
}
