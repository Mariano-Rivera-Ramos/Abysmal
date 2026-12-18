## Crea un modelo provisional del Vigía en res://modelos/ siguiendo la
## convención de nombres de Blender, para probar el importador.
## Uso: godot --headless --path . -s res://herramientas/generar_modelo_provisional.gd
extends SceneTree


func _init() -> void:
	var raiz := Node3D.new()
	raiz.name = "VigiaProvisional"
	_malla(raiz, "casco", _esfera(2.0, 1.2), Vector3.ZERO, Color(0.12, 0.13, 0.15))
	_malla(raiz, "pertiga", _cilindro(0.12, 4.0), Vector3(0, 0.4, -3.6), Color(0.55, 0.35, 0.15), Vector3(90, 0, 0))
	_malla(raiz, "gema_faro", _esfera(0.45, 0.45), Vector3(0, 0.4, -5.6), Color(0.6, 0.3, 0.9))
	var torreta := _malla(raiz, "mov_torreta_01", _cilindro(0.5, 0.5), Vector3(0, 1.3, 0.3), Color(0.3, 0.2, 0.1))
	_malla(torreta, "gema_torreta_01", _esfera(0.18, 0.18), Vector3(0, 0.35, 0), Color(0.6, 0.3, 0.9))
	_vacio(raiz, "anc_sensor_01", Vector3(0, 0.4, -5.6))
	_vacio(raiz, "anc_motor_01", Vector3(0, 0, 2.1))
	_vacio(raiz, "anc_torreta_01", Vector3(0, 1.3, 0.3))
	_poner_dueno(raiz, raiz)

	var doc := GLTFDocument.new()
	var estado := GLTFState.new()
	var err := doc.append_from_scene(raiz, estado)
	if err == OK:
		err = doc.write_to_filesystem(estado, "res://modelos/vigia_provisional.glb")
	print("Modelo provisional generado." if err == OK else "Error al generar el modelo: %d" % err)
	raiz.free()
	quit(0 if err == OK else 1)


func _esfera(radio: float, alto: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radio
	m.height = alto * 2.0
	return m


func _cilindro(radio: float, alto: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radio
	m.bottom_radius = radio
	m.height = alto
	return m


func _malla(padre: Node, nombre: String, malla: Mesh, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.7
	mat.roughness = 0.5
	malla.surface_set_material(0, mat)
	var n := MeshInstance3D.new()
	n.name = nombre
	n.mesh = malla
	n.position = pos
	n.rotation_degrees = rot
	padre.add_child(n)
	return n


func _vacio(padre: Node, nombre: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = nombre
	n.position = pos
	padre.add_child(n)


func _poner_dueno(nodo: Node, dueno: Node) -> void:
	for hijo in nodo.get_children():
		hijo.owner = dueno
		_poner_dueno(hijo, dueno)
