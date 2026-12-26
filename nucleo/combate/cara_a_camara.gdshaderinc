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

// Acerca el cuadro `metros` hacia la cámara y lo encoge lo mismo: en pantalla mide
// igual, pero tapa el casco que atraviesa.
mat4 adelantar(mat4 modelo_vista, float metros) {
	vec3 centro = modelo_vista[3].xyz;
	float lejos = max(length(centro), 0.001);
	float k = 1.0 - min(metros, lejos * 0.5) / lejos;
	return mat4(modelo_vista[0] * k, modelo_vista[1] * k, modelo_vista[2], vec4(centro * k, 1.0));
}
