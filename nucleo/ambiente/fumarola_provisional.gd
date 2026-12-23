## Marcador hasta que exista la pieza de bioma «fumarola»: un cono de roca con la
## boca encendida y su luz, o solo el cono si está apagada.
class_name FumarolaProvisional
extends RefCounted


static func crear(pos: Vector3, viva := true) -> Node3D:
	var n := Node3D.new()
	n.name = "FumarolaProvisional"
	n.position = pos
	var cono := MeshInstance3D.new()
	cono.name = "Cono"
	var m := CylinderMesh.new()
	m.top_radius = 6.0
	m.bottom_radius = 28.0
	m.height = 40.0
	cono.mesh = m
	cono.position.y = 20.0
	cono.material_override = MapaAbismo.MATERIAL_ROCA
	n.add_child(cono)
	if not viva:
		return n
	var boca := MeshInstance3D.new()
	boca.name = "Boca"
	var esfera := SphereMesh.new()
	esfera.radius = 5.0
	esfera.height = 6.0
	boca.mesh = esfera
	boca.position.y = 40.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.6, 1.6, 0.5)
	boca.material_override = mat
	n.add_child(boca)
	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.position.y = 45.0
	luz.light_color = Color(0.45, 1.0, 0.4)
	luz.light_energy = 6.0
	luz.omni_range = 220.0
	luz.light_volumetric_fog_energy = 2.0
	n.add_child(luz)
	return n
