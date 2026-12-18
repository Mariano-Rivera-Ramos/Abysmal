// Material de gema de Abysmal.
// Un solo material para todas las gemas: color y estado van por instancia,
// con MeshInstance3D.set_instance_shader_parameter().
shader_type spatial;
render_mode blend_mix, cull_back;

instance uniform vec4 color_gema : source_color = vec4(0.25, 0.85, 0.9, 1.0);
instance uniform float intensidad = 2.0;
instance uniform float velocidad_pulso = 0.5;
instance uniform float parpadeo = 0.0;
instance uniform float grietas = 0.0;
// Desfase para que no todas las gemas pulsen a la vez.
instance uniform float fase = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Distancia al borde de celda de Voronoi: líneas finas = grietas.
float bordes_voronoi(vec3 p) {
	vec3 celda = floor(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 c = celda + vec3(float(x), float(y), float(z));
		vec3 punto = c + vec3(hash(c), hash(c + 7.1), hash(c + 13.7));
		float d = length(p - punto);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return d2 - d1;
}

varying vec3 pos_local;

void vertex() {
	pos_local = VERTEX;
}

void fragment() {
	float t = TIME + fase;
	float pulso = 0.75 + 0.25 * sin(t * velocidad_pulso * TAU);
	// Parpadeo irregular para sobrecarga y daño.
	float ruido_t = hash(vec3(floor(t * 18.0), fase, 3.0));
	pulso = mix(pulso, pulso * (0.35 + 0.65 * ruido_t), parpadeo);

	float grieta = 1.0 - smoothstep(0.0, 0.06, bordes_voronoi(pos_local * 6.0));
	grieta *= grietas;

	vec3 base = color_gema.rgb * 0.15;
	ALBEDO = mix(base, vec3(0.02), grieta);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.08, 0.6, grieta);
	SPECULAR = 0.8;
	EMISSION = color_gema.rgb * intensidad * pulso * (1.0 - 0.85 * grieta);
}
