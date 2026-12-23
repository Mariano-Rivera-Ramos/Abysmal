## El cuerpo de una nave: tonelaje, modelo, blindaje, anclajes y firma base.
@tool
class_name CascoDef
extends Resource

@export var nombre: String = "Casco"
@export var tonelaje: Tipos.Tonelaje = Tipos.Tonelaje.LIGERA
## Rol o subclase provisional (explorador, artillería, emboscada...).
@export var subclase: String = ""
@export var modelo: PackedScene
@export_group("Movimiento")
@export_range(1.0, 100000.0, 1.0) var masa_toneladas: float = 200.0
@export_range(0.1, 100.0, 0.1) var velocidad_max: float = 10.0
@export_range(1.0, 360.0, 1.0) var giro_grados_s: float = 30.0
## Segundos para pasar de parado a la velocidad máxima (frenar es un poco más rápido).
@export_range(0.1, 60.0, 0.1) var segundos_a_velocidad_max: float = 4.0
@export_group("Blindaje")
## Porcentaje del daño al casco que quita cada zona (biblia: naves.md#blindaje).
@export_range(0.0, 90.0, 1.0, "suffix:%") var blindaje_proa: float = 50.0
@export_range(0.0, 90.0, 1.0, "suffix:%") var blindaje_costados: float = 20.0
@export_range(0.0, 90.0, 1.0, "suffix:%") var blindaje_popa: float = 10.0
## La torre.
@export_range(0.0, 90.0, 1.0, "suffix:%") var blindaje_arriba: float = 10.0
## El vientre.
@export_range(0.0, 90.0, 1.0, "suffix:%") var blindaje_abajo: float = 5.0
@export_group("Sonar")
## Hasta dónde revela su ping (biblia: 1.000 m; 1.300 con el sonar reforzado).
@export_range(100.0, 5000.0, 10.0, "suffix:m") var alcance_ping: float = 1000.0
@export_group("")
@export var anclajes: Array[Anclaje] = []
@export var firma: FirmaSensorial
@export_group("Astillero")
## Potencia del núcleo. Es el presupuesto de energía del diseño; de ella sale la
## vida del casco (un tercio, si no se fija en `vida_fija`).
@export_range(1.0, 100000.0, 1.0) var potencia_nucleo: float = 100.0
## Vida del casco de esta nave. 0 = un tercio de la potencia del núcleo.
@export_range(0.0, 100000.0, 1.0) var vida_fija: float = 0.0
## Huecos de utilidad trasera que el modelo aún no marca con anclaje (biblia: Forja).
@export_range(0, 6) var huecos_utilidad_trasera: int = 0
@export_group("")
@export_multiline var lore: String = ""


func buscar_anclaje(id_anclaje: String) -> Anclaje:
	for a in anclajes:
		if a.id == id_anclaje:
			return a
	return null


## Vida del casco, sin módulos.
func vida() -> float:
	return vida_fija if vida_fija > 0.0 else potencia_nucleo / 3.0


## Blindaje (en %) de una zona de impacto. Sin zona conocida, el de los costados.
func blindaje_de_zona(zona: String) -> float:
	match zona:
		"proa":
			return blindaje_proa
		"popa":
			return blindaje_popa
		"torre":
			return blindaje_arriba
		"vientre":
			return blindaje_abajo
	return blindaje_costados


## Lee los anclajes de una escena importada (nodos del grupo "anclajes").
static func leer_anclajes_de_escena(raiz: Node) -> Array[Anclaje]:
	var resultado: Array[Anclaje] = []
	for nodo in _todos_los_nodos(raiz):
		if not nodo.has_meta(Tipos.META_ANCLAJE):
			continue
		var a := Anclaje.new()
		a.id = nodo.name
		a.tipo = nodo.get_meta(Tipos.META_ANCLAJE)
		if nodo is Node3D:
			var t: Transform3D = _transform_relativo(nodo, raiz)
			a.posicion = t.origin
			a.rotacion = t.basis.get_euler()
		resultado.append(a)
	var zonas := leer_zonas_de_escena(raiz)
	for a in resultado:
		match a.tipo:
			Tipos.TipoAnclaje.NUCLEO:
				a.zona = "ciudadela" if not zonas.is_empty() else ""
			Tipos.TipoAnclaje.ESCUDO:
				a.zona = ""  # envuelve toda la nave (sin uso: las naves no llevan escudo)
			_:
				a.zona = zona_de_punto(zonas, a.posicion)
	return resultado


## Cajas de las zonas de impacto (zona_ en Blender), en el espacio del modelo:
## nombre de zona -> Array de AABB (una zona puede tener varias cajas).
static func leer_zonas_de_escena(raiz: Node) -> Dictionary:
	var zonas := {}
	for nodo in _todos_los_nodos(raiz):
		if nodo is MeshInstance3D and nodo.has_meta(Tipos.META_ZONA):
			var t := _transform_relativo(nodo, raiz)
			var nombre: String = nodo.get_meta(Tipos.META_ZONA)
			if not zonas.has(nombre):
				zonas[nombre] = []
			zonas[nombre].append(t * (nodo as MeshInstance3D).get_aabb())
	return zonas


## La zona que contiene el punto; si ninguna, la más cercana. Los costados
## ganan donde se solapan con la proa o la popa (su franja exterior). La
## ciudadela no tiene caja: el anclaje del núcleo se marca aparte. `sin` es una
## zona que no cuenta.
static func zona_de_punto(zonas: Dictionary, punto: Vector3, sin := "") -> String:
	if zonas.is_empty():
		return ""
	var mejor := ""
	var mejor_d := INF
	var dentro: Array[String] = []
	for nombre in zonas:
		if nombre == sin:
			continue
		for caja: AABB in zonas[nombre]:
			if caja.has_point(punto):
				dentro.append(nombre)
			var d := punto.distance_to(punto.clamp(caja.position, caja.end))
			if d < mejor_d:
				mejor_d = d
				mejor = nombre
	for lado in ["babor", "estribor"]:
		if lado in dentro:
			return lado
	return dentro[0] if not dentro.is_empty() else mejor


## Llena `anclajes` a partir de `modelo`. Conserva arcos y tamaños ya editados.
func actualizar_anclajes_desde_modelo() -> void:
	if modelo == null:
		return
	var instancia := modelo.instantiate()
	var nuevos := leer_anclajes_de_escena(instancia)
	for n in nuevos:
		var viejo := buscar_anclaje(n.id)
		if viejo != null:
			n.arco_grados = viejo.arco_grados
			n.tamano_maximo = viejo.tamano_maximo
	anclajes = nuevos
	instancia.free()
	emit_changed()


static func _todos_los_nodos(raiz: Node) -> Array[Node]:
	var lista: Array[Node] = [raiz]
	for hijo in raiz.get_children():
		lista.append_array(_todos_los_nodos(hijo))
	return lista


static func _transform_relativo(nodo: Node3D, raiz: Node) -> Transform3D:
	var t := nodo.transform
	var padre := nodo.get_parent()
	while padre != null and padre != raiz:
		if padre is Node3D:
			t = (padre as Node3D).transform * t
		padre = padre.get_parent()
	return t


## Caja (en el mundo) de las mallas de una nave que cumplen `vale`.
static func caja_de_mallas(raiz: Node, vale: Callable) -> AABB:
	var caja := AABB()
	var primera := true
	for nodo in _todos_los_nodos(raiz):
		if nodo is MeshInstance3D and vale.call(nodo):
			var c: AABB = nodo.global_transform * nodo.get_aabb()
			caja = c if primera else caja.merge(c)
			primera = false
	return caja
