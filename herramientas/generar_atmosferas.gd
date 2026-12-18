## Genera los perfiles de atmósfera de cada zona en res://datos/atmosferas/.
## Uso: godot --headless --path . -s res://herramientas/generar_atmosferas.gd
##
## Son un punto de partida: se retocan después en el inspector.
extends SceneTree

const Z := PerfilAtmosfera.Zona


func _init() -> void:
	_guardar(_llanura(), "llanura_abisal")
	_guardar(_trinchera(), "trinchera")
	_guardar(_fumarola_viva(), "fumarola_viva")
	_guardar(_zona_muerta(), "zona_muerta")
	_guardar(_sima(), "sima")
	_guardar(_chasmo(), "chasmo")
	print("Perfiles de atmósfera generados.")
	quit()


func _guardar(p: PerfilAtmosfera, archivo: String) -> void:
	var ruta := "res://datos/atmosferas/%s.tres" % archivo
	var err := ResourceSaver.save(p, ruta)
	if err != OK:
		push_error("No se pudo guardar %s (%d)" % [ruta, err])


func _base(nombre: String, zona: PerfilAtmosfera.Zona, lore: String) -> PerfilAtmosfera:
	var p := PerfilAtmosfera.new()
	p.nombre = nombre
	p.zona = zona
	p.lore = lore
	return p


func _llanura() -> PerfilAtmosfera:
	var p := _base("Llanura abisal", Z.LLANURA,
		"El lado oscuro: fuera de las fumarolas no hay casi nada, ni luz. Es la atmósfera más negra. La niebla se traga la distancia y casi no hay motas vivas: lo poco que brilla, se nota.")
	p.color_fondo = Color(0.015, 0.03, 0.04)
	p.color_ambiente = Color(0.18, 0.25, 0.3)
	p.energia_ambiente = 0.8
	p.energia_luz_lectura = 0.35
	p.color_niebla = Color(0.025, 0.05, 0.065)
	p.densidad_volumetrica = 0.0004
	p.cantidad_nieve = 2500
	p.color_nieve = Color(0.4, 0.45, 0.47, 0.3)
	p.cantidad_motas = 15
	p.color_motas = Color(0.55, 0.75, 1.0)
	p.energia_motas = 2.5
	p.saturacion = 0.7
	p.vision_clara = 200.0
	p.alcance_niebla = 500.0
	return p


func _trinchera() -> PerfilAtmosfera:
	var p := _base("Trinchera", Z.TRINCHERA,
		"Paredes verticales que se pierden hacia arriba en la negrura. Algo más de vida que en la llanura (motas azul pálido pegadas a la roca), pero sigue siendo el lado oscuro.")
	p.color_fondo = Color(0.025, 0.06, 0.075)
	p.color_ambiente = Color(0.25, 0.36, 0.42)
	p.energia_ambiente = 1.0
	p.color_niebla = Color(0.045, 0.1, 0.12)
	p.densidad_volumetrica = 0.0006
	p.cantidad_nieve = 3000
	p.cantidad_motas = 35
	p.color_motas = Color(0.5, 0.8, 1.0)
	p.energia_motas = 3.0
	p.energia_luz_lectura = 0.6
	p.vision_clara = 300.0
	p.alcance_niebla = 800.0
	return p


func _fumarola_viva() -> PerfilAtmosfera:
	var p := _base("Fumarola viva", Z.FUMAROLA_VIVA,
		"Oasis del Abismo. La salmuera caliente arrastra minerales y energía mágica: el agua está turbia y brilla débilmente en verde enfermizo por los microorganismos. Mucha nieve orgánica y muchas motas vivas. Aun así no hay luz general: brilla la vida, no el agua.")
	p.color_fondo = Color(0.03, 0.08, 0.05)
	p.color_ambiente = Color(0.28, 0.42, 0.3)
	p.energia_ambiente = 1.0
	p.color_niebla = Color(0.06, 0.14, 0.08)
	p.densidad_volumetrica = 0.0012
	p.albedo_volumetrico = Color(0.55, 0.75, 0.5)
	p.emision_volumetrica = Color(0.002, 0.008, 0.004)
	p.anisotropia = 0.55
	p.cantidad_nieve = 6500
	p.color_nieve = Color(0.45, 0.6, 0.42, 0.4)
	p.caida_nieve = 0.35
	p.corriente = Vector3(0.1, 0.0, 0.05)
	p.cantidad_motas = 450
	p.color_motas = Color(0.45, 1.0, 0.35)
	p.energia_motas = 4.0
	p.umbral_brillo = 0.75
	p.saturacion = 1.0
	p.energia_luz_lectura = 0.5
	p.vision_clara = 350.0
	p.alcance_niebla = 700.0
	return p


func _zona_muerta() -> PerfilAtmosfera:
	var p := _base("Zona muerta", Z.ZONA_MUERTA,
		"Una fumarola que se apagó. Sin salmuera no hay microorganismos ni vida: agua quieta y limpia, gris y fría, sin motas. Ruinas, silencio y gemas fósiles. La quietud es lo inquietante.")
	p.color_fondo = Color(0.05, 0.055, 0.06)
	p.color_ambiente = Color(0.32, 0.33, 0.35)
	p.energia_ambiente = 0.9
	p.color_niebla = Color(0.07, 0.075, 0.08)
	p.densidad_volumetrica = 0.0003
	p.albedo_volumetrico = Color(0.6, 0.62, 0.65)
	p.cantidad_nieve = 700
	p.color_nieve = Color(0.5, 0.5, 0.52, 0.25)
	p.caida_nieve = 0.25
	p.corriente = Vector3(0.02, 0.0, 0.0)
	p.cantidad_motas = 0
	p.saturacion = 0.45
	p.contraste = 1.2
	p.energia_luz_lectura = 0.55
	p.color_luz_lectura = Color(0.6, 0.62, 0.65)
	p.vision_clara = 600.0
	p.alcance_niebla = 1400.0
	return p


func _sima() -> PerfilAtmosfera:
	var p := _base("Sima", Z.SIMA,
		"Gran abertura por donde caen los cadáveres de titán. Lluvia constante de restos desde lo alto y agua cargada. Motas violetas: el brillo de las gemas de titán que se desprenden. Algo enorme pudo pasar por aquí.")
	p.color_fondo = Color(0.04, 0.03, 0.08)
	p.color_ambiente = Color(0.3, 0.27, 0.42)
	p.energia_ambiente = 1.0
	p.color_niebla = Color(0.07, 0.05, 0.12)
	p.densidad_volumetrica = 0.001
	p.albedo_volumetrico = Color(0.6, 0.55, 0.75)
	p.anisotropia = 0.6
	p.cantidad_nieve = 9000
	p.color_nieve = Color(0.5, 0.47, 0.55, 0.4)
	p.tamano_nieve = 0.35
	p.caida_nieve = 1.6
	p.corriente = Vector3(0.05, 0.0, 0.05)
	p.cantidad_motas = 140
	p.color_motas = Color(0.65, 0.35, 1.0)
	p.energia_motas = 4.5
	p.saturacion = 0.95
	p.energia_luz_lectura = 0.45
	p.color_luz_lectura = Color(0.55, 0.5, 0.75)
	p.vision_clara = 300.0
	p.alcance_niebla = 700.0
	return p


func _chasmo() -> PerfilAtmosfera:
	var p := _base("Chasmo", Z.CHASMO,
		"Conexión estrecha entre sistemas de trincheras. El agua corre con fuerza por el paso y la niebla se cierra. Las vetas de cobre y bronce de las paredes son lo único que devuelve algo de luz.")
	p.color_fondo = Color(0.02, 0.045, 0.06)
	p.color_ambiente = Color(0.22, 0.3, 0.36)
	p.energia_ambiente = 0.9
	p.color_niebla = Color(0.035, 0.075, 0.095)
	p.densidad_volumetrica = 0.0008
	p.cantidad_nieve = 4000
	p.caida_nieve = 0.4
	p.corriente = Vector3(1.4, 0.0, 0.3)
	p.cantidad_motas = 25
	p.color_motas = Color(0.55, 0.75, 1.0)
	p.energia_motas = 2.5
	p.energia_luz_lectura = 0.45
	p.vision_clara = 200.0
	p.alcance_niebla = 400.0
	return p
