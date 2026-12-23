extends Node3D

func _ready() -> void:
	var plaster := _material(Color("#a29c8f"))
	var stone := _material(Color("#57565e"))
	var slate := _material(Color("#3a4351"))
	var snow := _material(Color("#97a8b5"))
	var trim := _material(Color("#242a34"))
	var amber := _material(Color("#e1a261"), 1.15)

	_box("Footing", Vector3(0, -0.5, 0), Vector3(2.42, 1.3, 3.45), stone)
	_box("Nave", Vector3(0, 0.87, 0), Vector3(2.28, 1.75, 3.25), plaster)
	_box("RoofInset", Vector3(0, 1.85, 0), Vector3(1.46, 0.39, 3.20), plaster)
	for side in [-1.0, 1.0]:
		var tilt: float = -side * 0.46
		var roof := _box("SlateRoof", Vector3(side * 0.61, 2.02, 0), Vector3(1.43, 0.14, 3.55), slate)
		roof.rotation.z = tilt
		var snowline := _box("RoofSnow", Vector3(side * 0.66, 2.094, -0.16), Vector3(1.29, 0.07, 3.08), snow)
		snowline.rotation.z = tilt
		for z in [-0.85, 0.28]:
			_box("SideWindowRecess", Vector3(side * 1.149, 1.12, z), Vector3(0.034, 0.55, 0.24), trim)
			_box("SideWindow", Vector3(side * 1.169, 1.12, z), Vector3(0.015, 0.41, 0.14), amber)

	var steeple := Vector3(0, 0, 1.46)
	_box("BellTower", steeple + Vector3.UP * 1.62, Vector3(0.87, 3.24, 0.84), plaster)
	_box("Cornice", steeple + Vector3.UP * 3.22, Vector3(1.04, 0.16, 1.04), stone)
	_box("Entry", steeple + Vector3(0, 0.43, 0.435), Vector3(0.43, 0.85, 0.045), trim)
	_box("BelfryOpening", steeple + Vector3(0, 2.83, 0.435), Vector3(0.38, 0.50, 0.045), trim)
	_box("BelfryGlow", steeple + Vector3(0, 2.75, 0.461), Vector3(0.20, 0.24, 0.014), amber)
	var spire := CylinderMesh.new()
	spire.radial_segments = 4
	spire.top_radius = 0.03
	spire.bottom_radius = 0.71
	spire.height = 1.52
	var roof_node := MeshInstance3D.new()
	roof_node.name = "SteepleRoof"
	roof_node.mesh = spire
	roof_node.material_override = slate
	roof_node.position = steeple + Vector3.UP * 4.02
	roof_node.rotation.y = PI / 4.0
	add_child(roof_node)
	_box("CrossPost", steeple + Vector3.UP * 4.93, Vector3(0.071, 0.42, 0.071), stone)
	_box("CrossBar", steeple + Vector3.UP * 4.99, Vector3(0.31, 0.066, 0.066), stone)

func _box(label: String, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = material
	part.position = center
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(part)
	return part

func _material(color: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material
