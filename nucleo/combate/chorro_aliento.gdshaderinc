// Forma del chorro del Aliento, común al chorro (lava.gdshader) y a su
// resplandor (resplandor_haz.gdshader). La malla (RayoAliento) es un cilindro de
// radio 1 y alto 1 con +Y hacia delante; aquí se estira en metros.

// Metros desde la boca entre los que se ve el chorro, y hasta dónde llegaría.
uniform float cola = 0.0;
uniform float frente = 100.0;
uniform float alcance = 2400.0;
// Radio del chorro en la boca, y cuánto queda de él (1 entero, 0 nada).
uniform float radio = 10.0;
uniform float grosor = 1.0;
// Parte del alcance en la que empieza a estrecharse. Lo pone RayoAliento, que
// calcula lo mismo en `grosor_a`.
uniform float inicio_estrecho = 0.55;

// Fracción del radio que queda a `d` metros de la boca.
float ancho_en(float d) {
	return grosor * (1.0 - smoothstep(inicio_estrecho, 1.0, d / alcance));
}

// Lleva un vértice del cilindro unidad a metros; `ensanche` agranda la malla.
vec3 en_chorro(vec3 v, float ensanche) {
	float d = mix(cola, frente, v.y + 0.5);
	return vec3(v.x, 0.0, v.z) * max(radio * ancho_en(d), 0.05) * ensanche + vec3(0.0, d, 0.0);
}
