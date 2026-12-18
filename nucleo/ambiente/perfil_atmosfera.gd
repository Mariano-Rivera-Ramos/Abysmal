## Cómo se ve y se siente el agua en una zona del Abismo: oscuridad, niebla,
## nieve marina y bioluminiscencia. Ver biblia/mundo/abismo.md y ecologia.md.
##
## Regla de la biblia: la oscuridad domina. La naturaleza aporta verde enfermizo,
## violeta y azul pálido, siempre en puntos localizados; nunca una luz general.
@tool
class_name PerfilAtmosfera
extends Resource

## Zonas de la geografía canon del Abismo.
enum Zona { LLANURA, TRINCHERA, FUMAROLA_VIVA, ZONA_MUERTA, SIMA, CHASMO }

@export var nombre: String = "Atmósfera"
@export var zona: Zona = Zona.LLANURA
## Por qué se ve así, según la biblia. Solo documentación.
@export_multiline var lore: String = ""

@export_group("Fondo y ambiente")
## Color del agua donde no llega nada. Casi negro.
@export var color_fondo: Color = Color(0.03, 0.07, 0.085)
## Luz ambiente mínima para que las siluetas existan.
@export var color_ambiente: Color = Color(0.25, 0.36, 0.42)
@export_range(0.0, 2.0, 0.01) var energia_ambiente: float = 1.0
## Exposición final. Bajarla oscurece todo sin tocar los colores.
@export_range(0.1, 4.0, 0.01) var exposicion: float = 1.0

@export_group("Luz de lectura")
## No es luz del sol (en el Abismo no llega). Es una concesión de juego, muy
## tenue y desde arriba, para leer el relieve desde la cámara estratégica.
@export var color_luz_lectura: Color = Color(0.35, 0.5, 0.6)
@export_range(0.0, 1.0, 0.005) var energia_luz_lectura: float = 0.6

@export_group("Niebla")
## La niebla se mide desde el punto que mira la cámara, no desde la cámara: así
## funciona igual con el zoom cerca o lejos. Metros alrededor del foco que se
## ven limpios.
@export_range(0.0, 3000.0, 1.0, "suffix:m") var vision_clara: float = 300.0
## Metros más allá del foco en los que todo acaba disuelto en la niebla.
@export_range(10.0, 5000.0, 1.0, "suffix:m") var alcance_niebla: float = 800.0
## Opacidad máxima de la niebla (1 = tapa del todo).
@export_range(0.0, 1.0, 0.01) var opacidad_niebla: float = 1.0
## Color del agua lejana. Algo más claro que el fondo: las siluetas se recortan
## contra él, como en la imagen de referencia.
@export var color_niebla: Color = Color(0.05, 0.11, 0.13)
## Niebla volumétrica: da halos a las gemas, fumarolas y disparos.
@export_range(0.0, 0.2, 0.0005) var densidad_volumetrica: float = 0.0006
@export var albedo_volumetrico: Color = Color(0.5, 0.65, 0.7)
## Brillo propio de la niebla (salmuera mineral, microorganismos).
@export var emision_volumetrica: Color = Color(0, 0, 0)
@export_range(0.0, 1.0, 0.01) var anisotropia: float = 0.4

@export_group("Nieve marina")
## Partículas que caen sin parar. Dan escala y movimiento al agua.
@export_range(0, 20000, 1) var cantidad_nieve: int = 3000
@export var color_nieve: Color = Color(0.45, 0.5, 0.5, 0.35)
@export_range(0.01, 3.0, 0.01) var tamano_nieve: float = 0.25
@export_range(0.0, 10.0, 0.01) var caida_nieve: float = 0.6
## Corriente que arrastra la nieve (m/s).
@export var corriente: Vector3 = Vector3(0.3, 0.0, 0.1)

@export_group("Bioluminiscencia")
## Motas vivas que flotan y laten. Pocas y localizadas.
@export_range(0, 5000, 1) var cantidad_motas: int = 60
@export var color_motas: Color = Color(0.35, 0.95, 0.55)
@export_range(0.0, 20.0, 0.1) var energia_motas: float = 3.0
@export_range(0.01, 3.0, 0.01) var tamano_motas: float = 0.35

@export_group("Brillo y color")
@export_range(0.0, 4.0, 0.01) var intensidad_brillo: float = 0.9
@export_range(0.0, 1.0, 0.01) var bloom: float = 0.05
## Por encima de esta luminancia algo empieza a brillar.
@export_range(0.0, 4.0, 0.01) var umbral_brillo: float = 0.9
@export_range(0.0, 2.0, 0.01) var saturacion: float = 0.85
@export_range(0.5, 2.0, 0.01) var contraste: float = 1.1


## Crea un Environment nuevo con este perfil.
func crear_environment() -> Environment:
	var env := Environment.new()
	aplicar_a(env)
	return env


## Vuelca el perfil en un Environment existente.
func aplicar_a(env: Environment) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = color_fondo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = color_ambiente
	env.ambient_light_energy = energia_ambiente
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = exposicion

	env.fog_enabled = opacidad_niebla > 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = color_niebla
	env.fog_light_energy = 1.0
	env.fog_density = opacidad_niebla
	env.fog_sky_affect = 1.0
	env.fog_depth_curve = 1.6
	ajustar_niebla_a_distancia(env, 450.0)

	env.volumetric_fog_enabled = densidad_volumetrica > 0.0
	env.volumetric_fog_density = densidad_volumetrica
	env.volumetric_fog_albedo = albedo_volumetrico
	env.volumetric_fog_emission = emision_volumetrica
	env.volumetric_fog_anisotropy = anisotropia
	env.volumetric_fog_length = 1200.0
	env.volumetric_fog_detail_spread = 2.0
	# La niebla recoge la luz ambiente: así las siluetas se recortan contra el agua.
	env.volumetric_fog_ambient_inject = 1.0

	env.glow_enabled = intensidad_brillo > 0.0
	env.glow_intensity = intensidad_brillo
	env.glow_bloom = bloom
	env.glow_hdr_threshold = umbral_brillo
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.adjustment_enabled = true
	env.adjustment_saturation = saturacion
	env.adjustment_contrast = contraste


## Coloca la niebla según la distancia de la cámara a su foco.
func ajustar_niebla_a_distancia(env: Environment, distancia_foco: float) -> void:
	env.fog_depth_begin = maxf(0.0, distancia_foco - vision_clara * 0.5)
	env.fog_depth_end = distancia_foco + alcance_niebla


## Mezcla dos perfiles. t = 0 devuelve `a`, t = 1 devuelve `b`.
## Los números, colores y vectores se interpolan; el resto lo toma del más cercano.
static func mezclar(a: PerfilAtmosfera, b: PerfilAtmosfera, t: float) -> PerfilAtmosfera:
	t = clampf(t, 0.0, 1.0)
	var r := PerfilAtmosfera.new()
	for p in a.get_property_list():
		if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var nombre_prop: String = p.name
		var va = a.get(nombre_prop)
		var vb = b.get(nombre_prop)
		match typeof(va):
			TYPE_FLOAT:
				r.set(nombre_prop, lerpf(va, vb, t))
			TYPE_INT:
				if p.hint == PROPERTY_HINT_ENUM:
					r.set(nombre_prop, va if t < 0.5 else vb)
				else:
					r.set(nombre_prop, int(round(lerpf(va, vb, t))))
			TYPE_COLOR, TYPE_VECTOR3:
				r.set(nombre_prop, va.lerp(vb, t))
			_:
				r.set(nombre_prop, va if t < 0.5 else vb)
	return r
