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
@export_group("Blindaje")
@export_range(0.0, 1000.0, 1.0) var blindaje_proa: float = 20.0
@export_range(0.0, 1000.0, 1.0) var blindaje_costados: float = 15.0
@export_range(0.0, 1000.0, 1.0) var blindaje_popa: float = 10.0
@export_range(0.0, 1000.0, 1.0) var blindaje_arriba: float = 10.0
@export_range(0.0, 1000.0, 1.0) var blindaje_abajo: float = 10.0
@export_group("")
@export var anclajes: Array[Anclaje] = []
@export var firma: FirmaSensorial
@export_multiline var lore: String = ""


func buscar_anclaje(id_anclaje: String) -> Anclaje:
	for a in anclajes:
		if a.id == id_anclaje:
			return a
	return null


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
	return resultado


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
