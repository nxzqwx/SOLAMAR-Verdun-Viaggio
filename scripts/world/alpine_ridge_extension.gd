extends MeshInstance3D

const SNOW := preload("res://assets/textures/gondola_start/T_Alpine_Snow_BC.png")

func build(slope: MeshInstance3D) -> void:
	var slope_faces := slope.mesh.get_faces()
	var rows: Array[PackedVector3Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	var west_edge := _read_edge(slope_faces, Vector3.AXIS_X, -108.0)
	var seam := PackedFloat32Array()
	for span in 86:
		seam.append(west_edge.get(-220 + 3 * span, -43.0))
	for depth in 11:
		var row := PackedVector3Array()
		for span in seam.size():
			var z := -220.0 + 3.0 * span
			var x := -108.0 - depth * 14.0
			var height := -29.0
			if depth == 0:
				height = seam[span]
			else:
				var crest := 36.0 * exp(-pow((depth - 5.2) / 3.2, 2))
				var folds := 0.82 + 0.23 * sin(z * 0.052 + depth * 0.43) + 0.11 * cos(z * 0.111)
				var hill := -51.0 + crest * folds + 1.15 * sin(z * 0.21 + depth * 1.84)
				height = lerpf(seam[span], hill, smoothstep(0.0, 3.0, depth))
				x += 1.85 * sin(z * 0.17 + depth * 0.73)
				if span < seam.size() - 1:
					z += rng.randf_range(-0.49, 0.49)
			row.append(Vector3(x, height, z))
		rows.append(row)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for depth in rows.size() - 1:
		for span in rows[depth].size() - 1:
			var a := rows[depth][span]
			var b := rows[depth + 1][span]
			var c := rows[depth][span + 1]
			var d := rows[depth + 1][span + 1]
			_face(surface, a, c, b, rng)
			_face(surface, c, d, b, rng)
	surface.generate_normals()
	mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_texture = SNOW
	material.albedo_color = Color("#8194a7")
	material.emission_enabled = true
	material.emission = Color("#1b2a3a")
	material.emission_energy_multiplier = 0.35
	material.vertex_color_use_as_albedo = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.roughness = 1.0
	material_override = material
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_extend_south_shore(slope_faces, material, rng)

func _extend_south_shore(slope_faces: PackedVector3Array, material: Material, rng: RandomNumberGenerator) -> void:
	var ridge_faces := mesh.get_faces()
	var south_edge := _read_edge(slope_faces, Vector3.AXIS_Z, 35.0)
	var rows: Array[PackedVector3Array] = []
	var seam := PackedFloat32Array()
	for column in 121:
		var x := -249 + column * 3
		if south_edge.has(x):
			seam.append(south_edge[x])
		else:
			seam.append(_slope_height(ridge_faces, float(x), 34.99))
	for depth in 17:
		var row := PackedVector3Array()
		for column in seam.size():
			var x := -249.0 + column * 3.0
			var z := 35.0 + depth * 10.0
			var height := seam[column]
			if depth > 0:
				var shoulder := -43.0 + 5.2 * sin(x * 0.047 + depth * 0.38)
				shoulder += 4.1 * cos(x * 0.082 - depth * 0.67)
				height = lerpf(height, shoulder, smoothstep(0.0, 5.0, depth))
				x += rng.randf_range(-0.8, 0.8)
				z += rng.randf_range(-1.5, 1.5)
			row.append(Vector3(x, height, z))
		rows.append(row)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for depth in rows.size() - 1:
		for column in seam.size() - 1:
			var a := rows[depth][column]
			var b := rows[depth][column + 1]
			var c := rows[depth + 1][column]
			var d := rows[depth + 1][column + 1]
			_face(surface, a, b, c, rng)
			_face(surface, b, d, c, rng)
	surface.generate_normals()
	var shoulder_mesh := MeshInstance3D.new()
	shoulder_mesh.name = "SouthSnowShoulder"
	shoulder_mesh.mesh = surface.commit()
	var snow := material.duplicate() as StandardMaterial3D
	snow.albedo_color = Color("#a3b4c9")
	snow.emission = Color("#425062")
	snow.emission_energy_multiplier = 0.40
	shoulder_mesh.material_override = snow
	shoulder_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(shoulder_mesh)

func _read_edge(faces: PackedVector3Array, axis: int, boundary: float) -> Dictionary:
	var edge := {}
	var along := Vector3.AXIS_Z if axis == Vector3.AXIS_X else Vector3.AXIS_X
	for vertex in faces:
		if is_equal_approx(vertex[axis], boundary):
			edge[roundi(vertex[along])] = vertex.y
	return edge

func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rng: RandomNumberGenerator) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var tone := lerpf(0.77, 1.0, smoothstep(0.62, 0.93, normal.y)) * rng.randf_range(0.94, 1.0)
	for p in [a, b, c]:
		surface.set_color(Color(tone, tone, tone))
		surface.set_uv(Vector2(p.x, p.z) * 0.052)
		surface.add_vertex(p)

func _slope_height(faces: PackedVector3Array, x: float, z: float) -> float:
	var origin := Vector3(x, 80, z)
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, Vector3.DOWN, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			return hit.y
	return -49.0
