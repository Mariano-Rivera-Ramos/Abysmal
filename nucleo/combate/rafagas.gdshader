// Mueve las partículas de todas las ráfagas a la vez (RafagasParticulas). Cada
// tanda de `por_hueco` partículas lee en `datos` la ráfaga que le toca: dónde y
// cuándo nació, su velocidad, su vida... Las cuentas son las de
// ParticleProcessMaterial, para que se vean como un emisor normal.
shader_type particles;

// Una columna por hueco. Filas: 0 posición e instante; 1 dirección y apertura;
// 2 gravedad y vida; 3 velocidad y freno (mín., máx.); 4 tamaño (mín., máx.),
// radio de la esfera y cuántas usa; 5 primera, total, explosividad y fila de la
// rampa; 6 tinte y semilla; 7 subida: aceleración (mín., máx.) y segundos que
// acelera (0 = usa la gravedad).
uniform sampler2D datos : filter_nearest, repeat_disable;
uniform sampler2D rampas : filter_nearest, repeat_disable;
uniform sampler2D curva_tamano : filter_linear, repeat_disable, hint_default_white;
uniform int por_hueco = 20;
uniform float ahora = 0.0;

float azar(inout uint semilla) {
	semilla = semilla * 747796405u + 2891336453u;
	uint x = ((semilla >> ((semilla >> 28u) + 4u)) ^ semilla) * 277803737u;
	return float(((x >> 22u) ^ x) & 65535u) / 65535.0;
}

vec3 hacia(vec3 direccion, float apertura, inout uint semilla) {
	float a = (azar(semilla) * 2.0 - 1.0) * apertura;
	float b = (azar(semilla) * 2.0 - 1.0) * apertura;
	float z = cos(b) / max(0.0001, sqrt(abs(cos(b))));
	vec3 d = vec3(sin(a) * z, sin(b), cos(a) * z);
	vec3 binormal = cross(vec3(0.0, 1.0, 0.0), direccion);
	binormal = length(binormal) < 0.0001 ? vec3(0.0, 0.0, 1.0) : normalize(binormal);
	return normalize(binormal * d.x + cross(binormal, direccion) * d.y + direccion * d.z);
}

vec4 rampa(float fila, float k) {
	float x = clamp(k, 0.0, 1.0) * 255.0;
	ivec2 a = ivec2(int(x), int(fila));
	return mix(texelFetch(rampas, a, 0), texelFetch(rampas, ivec2(min(a.x + 1, 255), a.y), 0), fract(x));
}

void ocultar(inout mat4 t) {
	t[0] = vec4(0.0);
	t[1] = vec4(0.0);
	t[2] = vec4(0.0);
}

void start() {
	ocultar(TRANSFORM);
	VELOCITY = vec3(0.0);
	USERDATA1 = vec4(-1.0);
}

void process() {
	int hueco = int(INDEX) / por_hueco;
	float k = float(int(INDEX) % por_hueco);
	vec4 d0 = texelFetch(datos, ivec2(hueco, 0), 0);
	vec4 d2 = texelFetch(datos, ivec2(hueco, 2), 0);
	vec4 d4 = texelFetch(datos, ivec2(hueco, 4), 0);
	vec4 d5 = texelFetch(datos, ivec2(hueco, 5), 0);
	float edad = ahora - d0.w - (d5.x + k) / max(d5.y, 1.0) * (1.0 - d5.z) * d2.w;
	bool nueva = USERDATA1.x != d0.w;
	// Una que no nació a su hora (el emisor acaba de despertar) ya no sale.
	if (k >= d4.w || edad < 0.0 || edad >= d2.w || (nueva && edad > 0.5)) {
		ocultar(TRANSFORM);
		VELOCITY = vec3(0.0);
	} else {
		vec4 d1 = texelFetch(datos, ivec2(hueco, 1), 0);
		vec4 d3 = texelFetch(datos, ivec2(hueco, 3), 0);
		vec4 d6 = texelFetch(datos, ivec2(hueco, 6), 0);
		uint semilla = uint(INDEX) * 1973u + floatBitsToUint(d6.w);
		azar(semilla);
		float tamano = mix(d4.x, d4.y, azar(semilla));
		float rapidez = mix(d3.x, d3.y, azar(semilla));
		float freno = mix(d3.z, d3.w, azar(semilla));
		vec4 d7 = texelFetch(datos, ivec2(hueco, 7), 0);
		vec3 subida = vec3(0.0, mix(d7.x, d7.y, azar(semilla)) * min(edad, d7.z), 0.0);
		if (nueva) {
			USERDATA1.x = d0.w;
			float s = azar(semilla) * 2.0 - 1.0;
			float t = azar(semilla) * TAU;
			float r = sqrt(1.0 - s * s);
			TRANSFORM[3] = vec4(d0.xyz + vec3(r * cos(t), r * sin(t), s) * azar(semilla) * d4.z, 1.0);
			VELOCITY = hacia(d1.xyz, d1.w, semilla) * rapidez;
		}
		if (d7.y <= 0.0) {
			VELOCITY += d2.xyz * DELTA;
		}
		// El freno gasta el empujón, no la subida.
		vec3 empujon = VELOCITY - subida;
		float v = length(empujon);
		VELOCITY = subida + (v > freno * DELTA ? empujon / v * (v - freno * DELTA) : vec3(0.0));
		// La posición la avanza Godot con VELOCITY.
		float vida = edad / d2.w;
		tamano *= texture(curva_tamano, vec2(vida, 0.5)).r;
		tamano = max(tamano, 0.001);
		TRANSFORM[0] = vec4(tamano, 0.0, 0.0, 0.0);
		TRANSFORM[1] = vec4(0.0, tamano, 0.0, 0.0);
		TRANSFORM[2] = vec4(0.0, 0.0, tamano, 0.0);
		COLOR = rampa(d5.w, vida);
		COLOR.rgb *= d6.rgb;
	}
}
