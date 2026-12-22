// Lo común a las líneas y al relleno de los arcos de tiro: se desvanecen junto a
// la nave para no velarla y descuentan la exposición (atenuacion = 1 / exposición).
uniform float atenuacion = 1.0;
instance uniform float radio_nave = 20.0;

varying float dist;

void vertex() {
	dist = length(VERTEX.xz);
}

void fragment() {
	float cerca = smoothstep(radio_nave * 1.1, radio_nave * 2.5, dist);
	ALBEDO = COLOR.rgb * atenuacion;
	ALPHA = clamp(COLOR.a * cerca, 0.0, 1.0);
}
