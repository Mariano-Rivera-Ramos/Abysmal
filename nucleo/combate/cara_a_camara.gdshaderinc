// MODELVIEW_MATRIX de un cuadro que mira siempre a la cámara y conserva su escala.
mat4 cara_a_camara(mat4 modelo, mat4 vista, mat4 inv_vista) {
	vec3 escala = vec3(length(modelo[0].xyz), length(modelo[1].xyz), length(modelo[2].xyz));
	mat4 mundo = mat4(
		vec4(normalize(inv_vista[0].xyz) * escala.x, 0.0),
		vec4(normalize(inv_vista[1].xyz) * escala.y, 0.0),
		vec4(normalize(inv_vista[2].xyz) * escala.z, 0.0),
		modelo[3]);
	return vista * mundo;
}
