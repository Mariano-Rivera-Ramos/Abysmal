## Fogonazo: una esfera que suma luz y una luz puntual que se apagan rápido.
## Su tamaño no depende de la distancia al blanco (biblia: armas).
## La esfera usa fogonazo.gdshader: núcleo blanco, halo del color del arma y
## lenguas irregulares que se recogen al apagarse.
class_name Destello
extends Node3D

const MATERIAL_FOGONAZO := preload("res://nucleo/combate/fogonazo_material.tres")

var tamano := 1.0
var color := Color(1.0, 0.4, 0.15)
var alcance_luz := 20.0
var duracion := 0.12
var energia_luz := 4.0
## Efecto de Effekseer que sale con el destello ("" = ninguno) y hacia dónde.
var efecto_effekseer := ""
var direccion := Vector3.ZERO
## Foco visual (FocoLuz) sobre la luz: multiplica su energía. 0 = sin foco.
## Los cañones lo llevan, así cada salva alumbra un instante la nave que
## dispara y la delata.
var foco := 0.0
## Para armas que disparan muy seguido (antiproximidad): en vez de la luz y su
## foco, una sola luz pequeña, separada de la chapa para que la alumbre, y de
## las primeras que el GestorLuces apaga si no caben todas. La niebla la abre
## `destello_revelador` con `alcance_luz`. Se fija antes de entrar al árbol.
var luz_corta := false
## Bando al que no le abre la niebla (-1 = se la abre a todos).
var salvo_bando := -1
## Alcance de esa luz, en veces `alcance_luz`, y metros que se separa: hacia
## fuera (`direccion`) y hacia arriba, para que dé de lleno en el costado.
const ALCANCE_CORTA := 2.0
const FUERA_CORTA := 5.0
const ARRIBA_CORTA := 3.0
const IMPORTANCIA_CORTA := 0.5

var _t := 0.0
var _malla: MeshInstance3D
## La misma para todos.
static var _esfera: SphereMesh
var _luz: OmniLight3D
var _semilla := randf() * TAU


func _ready() -> void:
	if _esfera == null:
		_esfera = SphereMesh.new()
		_esfera.radius = 0.5
		_esfera.height = 1.0
		_esfera.radial_segments = 12
		_esfera.rings = 6
	_malla = EfectosArmas.malla_sin_sombra(_esfera, MATERIAL_FOGONAZO)
	_malla.set_instance_shader_parameter(&"color_fogonazo", color)
	_malla.set_instance_shader_parameter(&"energia", 3.0)
	_malla.set_instance_shader_parameter(&"semilla", randf() * 100.0)
	_malla.set_instance_shader_parameter(&"vida", 0.0)
	_malla.scale = Vector3.ONE * tamano
	add_child(_malla)
	if luz_corta:
		_luz = OmniLight3D.new()
		_luz.light_color = color
		_luz.light_energy = energia_luz
		_luz.omni_range = alcance_luz * ALCANCE_CORTA
		_luz.shadow_enabled = false
		GestorLuces.registrar(_luz, IMPORTANCIA_CORTA)
	else:
		_luz = EfectosArmas.luz(color, alcance_luz, energia_luz)
	add_child(_luz)


func _process(delta: float) -> void:
	var primero := _t == 0.0
	if primero:
		if luz_corta:
			_luz.global_position = global_position + direccion * FUERA_CORTA + Vector3.UP * ARRIBA_CORTA
		# Disparar delata: aunque el fogonazo se apague antes del siguiente
		# cálculo de visión, su zona se abre igual. Aquí y no en _ready, que
		# corre antes de que se le dé su posición.
		SistemaVision.destello_revelador(global_position, alcance_luz, maxf(duracion, 0.3), salvo_bando)
		if efecto_effekseer != "":
			EfectosEffekseer.lanzar(get_parent(), efecto_effekseer, global_position, tamano, color, direccion)
	_t += delta
	var k := clampf(_t / duracion, 0.0, 1.0)
	# Con las lenguas de Effekseer la esfera se encoge para no taparlas.
	var esfera := 0.55 if efecto_effekseer != "" and EfectosEffekseer.disponible() else 1.0
	_malla.scale = Vector3.ONE * tamano * esfera * (0.6 + 0.6 * k)
	_malla.set_instance_shader_parameter(&"vida", k)
	_luz.light_energy = EfectosArmas.energia_luz(_t, duracion, energia_luz, _semilla)
	_luz.light_color = EfectosArmas.color_luz(color, _t, duracion)
	# Aquí y no en _ready: fogonazo() pone `foco` después de añadirlo. Se pone al
	# día ya: si esperase a su primer _process se perdería el fotograma más
	# fuerte, y un fogonazo dura muy pocos.
	if primero and foco > 0.0:
		var f := FocoLuz.seguir(_luz, foco, 3.0, Vector3.UP * clampf(tamano * 3.0, 3.0, 15.0), 2.0)
		if f:
			f._process(0.0)
	if k >= 1.0:
		queue_free()
