extends MultiMeshInstance3D

const LAKE := preload("res://scripts/world/alpine_frozen_lake.gd")

# Scatter thickets on the west shoulder. Sample the finished mesh so every
# trunk and outcrop follows the existing slope and sits below the snow line.
func plant(terrain: MeshInstance3D) -> void:
	var triangles := terrain.mesh.get_faces()
	var patches: Array[Vector3] = []
	var weights := PackedFloat32Array()
	var area := 0.0
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		var center := (a + b + c) / 3.0
		if center.x < -105 or center.x > -54 or center.z < -88 or center.z > 3:
			continue
		var cross := (b - a).cross(c - a)
		if absf(cross.normalized().y) < 0.47:
			continue
		area += absf(cross.y) * 0.5
		weights.append(area)
		patches.append_array([a, b, c])
	if weights.is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 19990123
	var trees: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var shore_stones := 0
	for attempt in 1600:
		if trees.size() >= 134 and stones.size() >= 35:
			break
		var index := mini(weights.bsearch(rng.randf() * area), weights.size() - 1) * 3
		var u := rng.randf()
		var v := rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var a := patches[index]
		var p := a + (patches[index + 1] - a) * u + (patches[index + 2] - a) * v
		var shore_radius := LAKE.radius_at(Vector2(p.x, p.z))
		if shore_radius < 1.07:
			continue
		# Uneven patches leave some open snow between the groves.
		var grove := sin(p.x * 0.24 + cos(p.z * 0.13)) * cos(p.z * 0.20)
		var rot := Basis(Vector3.UP, rng.randf_range(0, TAU))
		if shore_radius < 1.24 and shore_stones < 9:
			if stones.any(func(stone): return stone.origin.distance_squared_to(p) < 9.0):
				continue
			var size := Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(0.6, 1.2), rng.randf_range(1.1, 2.5))
			stones.append(Transform3D(rot.scaled_local(size), p))
			shore_stones += 1
		elif shore_radius > 1.18 and grove > 0.05 and trees.size() < 134:
			if trees.any(func(tree): return tree.origin.distance_squared_to(p) < 5.2):
				continue
			var height := rng.randf_range(1.7, 5.1)
			trees.append(Transform3D(rot.scaled_local(Vector3(height * 0.84, height, height * 0.84)), p - Vector3.UP * 0.15))
		elif grove < -0.22 and stones.size() < 26:
			if stones.any(func(stone): return stone.origin.distance_squared_to(p) < 19.0):
				continue
			stones.append(Transform3D(rot.scaled_local(Vector3(rng.randf_range(1.6, 4.1), rng.randf_range(0.65, 1.75), rng.randf_range(0.85, 2.4))), p))
	transform = terrain.transform
	multimesh = _batch(_detail_mesh(false), trees)
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var outcrops := MultiMeshInstance3D.new()
	outcrops.name = "SchistOutcrops"
	outcrops.multimesh = _batch(_detail_mesh(true), stones)
	outcrops.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(outcrops)

func _batch(mesh: Mesh, poses: Array[Transform3D]) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
	return batch

func _detail_mesh(stone: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	surface.set_material(material)
	if stone:
		_taper(surface, -0.40, 0.25, 0.60, 0.48, 0.2, Color("#565c65"), Color("#5d646f"))
		_taper(surface, 0.25, 0.52, 0.48, 0.18, 0.2, Color("#89949e"), Color("#a3b2bb"))
		_taper(surface, 0.52, 0.58, 0.18, 0.0, 0.2, Color("#aebbc4"), Color("#bbc7ca"))
	else:
		_taper(surface, -0.04, 0.69, 0.035, 0.017, 0, Color("#4b4239"), Color("#39332e"))
		for i in 4:
			var base := 0.12 + i * 0.177
			var radius := 0.245 - i * 0.043
			var phase := i * 0.52
			_taper(surface, base, base + 0.155, radius, radius * 0.51, phase, Color("#343c41"), Color("#3d4c50"))
			_taper(surface, base + 0.155, base + 0.345, radius * 0.51, 0.0, phase, Color("#6a7c87"), Color("#86969e"))
	surface.generate_normals()
	return surface.commit()

func _taper(surface: SurfaceTool, low: float, high: float, wide: float, narrow: float, phase: float, base: Color, top: Color) -> void:
	for i in 6:
		var theta := TAU * i / 6.0 + phase
		var next := theta + TAU / 6.0
		var a := Vector3(cos(theta) * wide, low, sin(theta) * wide)
		var b := Vector3(cos(next) * wide, low, sin(next) * wide)
		var c := Vector3(cos(theta) * narrow, high, sin(theta) * narrow)
		var d := Vector3(cos(next) * narrow, high, sin(next) * narrow)
		surface.set_color(base.darkened(float(i % 3) * 0.065))
		surface.add_vertex(a)
		surface.add_vertex(b)
		surface.set_color(top)
		surface.add_vertex(c)
		if narrow > 0.0:
			surface.add_vertex(c)
			surface.set_color(base.darkened(float(i % 3) * 0.065))
			surface.add_vertex(b)
			surface.set_color(top)
			surface.add_vertex(d)
