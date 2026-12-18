// Fogonazo de disparo: núcleo blanco ardiente, halo del color del arma y
// lenguas irregulares que se encogen mientras se apaga. Va sobre la esfera
// de Destello; todo se controla por instancia, un material para todos.
//   vida 0 -> recién nacido, 1 -> apagado.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 color_fogonazo : source_color = vec4(1.0, 0.4, 0.15, 1.0);
instance uniform float energia = 3.0;
instance uniform float vida = 0.0;
instance uniform float semilla = 0.0;

float lenguas(float a, float s) {
	// Suma de senos con frecuencias enteras: continua al dar la vuelta.
	float v = 0.5 * sin(a * 5.0 + s * 6.1) + 0.3 * sin(a * 9.0 - s * 3.7)
			+ 0.2 * sin(a * 14.0 + s * 11.3);
	return clamp(0.5 + 0.5 * v, 0.0, 1.0);
}

void fragment() {
	// 1 en el centro de la esfera vista de frente, 0 en el contorno.
	float c = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ang = atan(NORMAL.y, NORMAL.x);
	float l = lenguas(ang, semilla + vida * 2.0);
	float queda = 1.0 - vida;
	// Las lenguas llegan al borde al nacer y se recogen hacia el centro.
	float alcance = mix(0.0, 0.55, l) * queda + (1.0 - queda) * 0.35;
	float forma = smoothstep(alcance - 0.05, alcance + 0.35, c);
	float nucleo = pow(c, 5.0 + vida * 10.0);
	vec3 caliente = vec3(1.0, 0.95, 0.85);
	vec3 col = mix(color_fogonazo.rgb, caliente, nucleo * queda);
	float i = energia * queda * queda * (forma * 0.8 + nucleo * 2.0);
	ALBEDO = col * i;
	ALPHA = 1.0;
}
