// Material de casco (metal PBR con detalle procedural). Nació para la Forja y
// lo usan también las naves de Hadal, con óxido en vez de pátina y con nieve.
// Los modelos salen de Blender sin UVs: el detalle se proyecta en las tres
// direcciones del espacio del objeto (triplanar), en metros reales.
//   - Placas escalonadas con juntas hundidas y filas de remaches.
//   - Metal desnudo en remaches y bordes gastados; pintura oscura en el resto.
//   - Regueros de suciedad verticales y manchas que cambian la rugosidad.
//   - Pátina en el bronce y el cobre.
// El detalle fino se desvanece con la distancia (vista estratégica) para que
// no parpadee; de lejos queda el color medio de cada material.
// Mapa horneado (opcional): Blender hornea por nave una textura en UV con
// R = oclusión y G = bordes (kit_forja.hornear). Con ella la suciedad entra en
// los rincones de verdad y la pintura se gasta en los cantos de verdad.
// Lo asigna ProcesadorModelo al importar, según el nombre del material de Blender.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

group_uniforms pintura;
uniform vec3 color_pintura : source_color = vec3(0.27, 0.26, 0.27);
uniform float metalico_pintura : hint_range(0.0, 1.0) = 0.35;
uniform float rugosidad_pintura : hint_range(0.0, 1.0) = 0.5;
// Variación de tono entre placas (0 = todas iguales).
uniform float variacion_placas : hint_range(0.0, 1.0) = 0.25;

group_uniforms metal_desnudo;
uniform vec3 color_metal : source_color = vec3(0.56, 0.55, 0.53);
uniform float rugosidad_metal : hint_range(0.0, 1.0) = 0.3;
// Cuánto metal asoma en los bordes de las placas.
uniform float desgaste : hint_range(0.0, 1.0) = 0.45;

group_uniforms placas;
uniform bool usar_placas = true;
// Tamaño de placa en metros (a lo largo, alto).
uniform vec2 tam_placa = vec2(2.6, 1.3);
uniform float ancho_junta : hint_range(0.0, 0.2) = 0.03;
uniform float profundidad_junta : hint_range(0.0, 0.1) = 0.02;
uniform float paso_remache = 0.32;
uniform float radio_remache = 0.035;

group_uniforms suciedad;
uniform float suciedad : hint_range(0.0, 1.0) = 0.5;
uniform vec3 color_patina : source_color = vec3(0.1, 0.24, 0.2);
uniform float patina : hint_range(0.0, 1.0) = 0.0;

group_uniforms nieve;
// Nieve y escarcha en lo que mira hacia arriba (0 = sin nieve).
uniform float nieve : hint_range(0.0, 1.0) = 0.0;
uniform vec3 color_nieve : source_color = vec3(0.62, 0.72, 0.8);
// Escarcha del flak en esta nave (ArmamentoNave): de manchas sueltas a cubrirla casi entera.
instance uniform float escarcha : hint_range(0.0, 1.0) = 0.0;

group_uniforms horneado;
uniform bool usar_horneado = false;
uniform sampler2D mapa_horneado : hint_default_white, filter_linear_mipmap, repeat_disable;
// Cuánto oscurece la oclusión horneada (0 = nada, 1 = tal cual, 2 = el doble).
uniform float fuerza_oclusion : hint_range(0.0, 2.0) = 1.4;
// Cuánta suciedad se acumula en los rincones ocluidos.
uniform float suciedad_rincones : hint_range(0.0, 1.0) = 0.8;
// Cuánto metal asoma en los cantos horneados.
uniform float fuerza_bordes : hint_range(0.0, 2.0) = 1.3;

varying vec3 p_obj;
varying vec3 n_obj;

void vertex() {
	p_obj = VERTEX;
	n_obj = NORMAL;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * ruido(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

// Placas sobre un plano. aa: tamaño del píxel en metros.
// Devuelve: x alto (0 junta, 1 placa, >1 remache), y junta, z remache,
// w borde (franja junto a la junta donde se gasta la pintura).
// tono: número aleatorio de la placa.
vec4 placas(vec2 uv, float aa, out float tono) {
	vec2 q = uv / tam_placa;
	float fila = floor(q.y);
	q.x += fila * 0.5 + hash12(vec2(fila, 7.0)) * 0.3;
	vec2 id = floor(q);
	vec2 f = fract(q);
	vec2 d = min(f, 1.0 - f) * tam_placa;
	float dist = min(d.x, d.y);
	float junta = 1.0 - smoothstep(ancho_junta * 0.5, ancho_junta + aa, dist);
	float borde = 1.0 - smoothstep(ancho_junta, ancho_junta * 5.0 + aa, dist);
	float sep = ancho_junta * 3.0 + radio_remache;
	// Remaches en fila paralela a cada junta.
	float r1 = length(vec2((fract(f.x * tam_placa.x / paso_remache) - 0.5) * paso_remache, d.y - sep));
	float r2 = length(vec2((fract(f.y * tam_placa.y / paso_remache) - 0.5) * paso_remache, d.x - sep));
	float rem = 1.0 - smoothstep(radio_remache * 0.4, radio_remache + aa, min(r1, r2));
	tono = hash12(id + vec2(fila * 13.0, 3.0));
	return vec4(1.0 - junta + rem * 0.7, junta, rem, borde * (1.0 - junta));
}

// Normal desplazada a partir de una altura en metros (método del gradiente
// de superficie con derivadas de pantalla, en espacio de vista).
vec3 relieve(vec3 pos, vec3 n, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}

void fragment() {
	vec3 p = p_obj;
	vec3 an = abs(normalize(n_obj));
	vec3 w = pow(an, vec3(6.0));
	w /= (w.x + w.y + w.z);
	float aa = length(fwidth(p));
	// Detalle fino visible solo si un píxel es bastante más pequeño que la junta.
	float cerca = 1.0 - smoothstep(ancho_junta * 0.6, ancho_junta * 2.5, aa);

	float alto = 1.0;
	float junta = 0.0;
	float rem = 0.0;
	float borde = 0.0;
	float tono = 0.5;
	if (usar_placas) {
		// Costados: a lo largo de la nave (z) por alto (y). Cubierta: z por x.
		float t1; float t2; float t3;
		vec4 a = placas(vec2(p.z, p.y), aa, t1);
		vec4 b = placas(vec2(p.z, p.x) + vec2(0.0, 31.0), aa, t2);
		vec4 c = placas(vec2(p.x, p.y) + vec2(57.0, 0.0), aa, t3);
		vec4 s = a * w.x + b * w.y + c * w.z;
		tono = t1 * w.x + t2 * w.y + t3 * w.z;
		alto = mix(0.85, s.x, cerca);
		junta = s.y * cerca;
		rem = s.z * cerca;
		borde = s.w;
	}

	// Mapa horneado: oclusión y cantos reales de la geometría.
	float ao_h = 1.0;
	float canto = 0.0;
	if (usar_horneado) {
		vec3 hb = texture(mapa_horneado, UV).rgb;
		ao_h = clamp(1.0 - (1.0 - hb.r) * fuerza_oclusion, 0.0, 1.0);
		// Solo cantos salientes: en un rincón la oclusión es baja.
		canto = clamp(hb.g * fuerza_bordes, 0.0, 1.0) * smoothstep(0.4, 0.8, hb.r);
	}

	// Manchas grandes y regueros verticales (y es arriba en el objeto).
	vec2 lado = vec2(p.x * w.x + p.z * (1.0 - w.x), p.y);
	float manchas = fbm(vec2(p.x + p.y * 0.3, p.z) * 0.35 + p.y * 0.05);
	float regueros = fbm(vec2(lado.x * 1.6, lado.y * 0.07));
	float sucio = smoothstep(0.42, 0.75, regueros * 0.7 + manchas * 0.5) * suciedad;
	sucio = clamp(sucio + junta * 0.6 * suciedad + (1.0 - ao_h) * suciedad_rincones, 0.0, 1.0);

	// Metal desnudo: remaches y bordes gastados donde el ruido lo permite.
	float rasgu = smoothstep(0.55, 0.72, fbm(p.xz * 3.1 + p.y * 2.3));
	float metal = clamp(rem * 0.85 + borde * rasgu * desgaste * 1.6 + canto * (0.35 + desgaste * (0.6 + rasgu * 1.2)), 0.0, 1.0);
	metal *= (1.0 - sucio * 0.6);

	vec3 pintura = color_pintura * (1.0 + (tono - 0.5) * variacion_placas);
	pintura *= 0.9 + 0.2 * manchas;
	vec3 col = mix(pintura, color_metal, metal);
	// Pátina verdosa en huecos y manchas (bronce, cobre).
	float pat = patina * clamp(junta + smoothstep(0.45, 0.8, manchas) * 0.8, 0.0, 1.0);
	col = mix(col, color_patina, pat * (1.0 - metal));
	col *= 1.0 - 0.55 * sucio;
	col *= 1.0 - 0.6 * junta;
	// En el abismo casi toda la luz es directa (fogonazos, faros): AO solo
	// tocaría la ambiental, así que la oclusión también oscurece el color.
	col *= mix(1.0, ao_h, 0.85);

	ALBEDO = col;
	METALLIC = mix(mix(metalico_pintura, 1.0, metal), 0.0, pat * 0.8);
	float rug = rugosidad_pintura + (manchas - 0.5) * 0.25;
	rug = mix(rug, rugosidad_metal, metal);
	rug = mix(rug, 0.9, max(sucio * 0.6, pat * 0.7));
	if (nieve > 0.0 || escarcha > 0.0) {
		float copos = fbm(p.xz * 0.45 + p.y * 0.2);
		float capa = smoothstep(0.58, 0.72, normalize(n_obj).y * 0.22 + copos) * nieve;
		float umbral = 0.75 - 0.45 * escarcha;
		capa = max(capa, smoothstep(umbral, umbral + 0.15, copos) * min(escarcha * 3.0, 0.9));
		ALBEDO = mix(ALBEDO, color_nieve * mix(1.0, ao_h, 0.6), capa);
		METALLIC *= 1.0 - capa;
		rug = mix(rug, 0.8, capa);
	}
	ROUGHNESS = clamp(rug, 0.05, 1.0);
	AO = (1.0 - 0.6 * junta) * ao_h;
	AO_LIGHT_AFFECT = 0.35;
	if (usar_placas) {
		NORMAL = relieve(VERTEX, NORMAL, alto * profundidad_junta);
	}
}
