extends Node3D

# Upper edge of the final Blender cross section, in station coordinates.
# The extension is scenery beyond DownhillTransition and has no collision.
const JOIN := [
	Vector3(-5.976,-4.550,-5.940), Vector3(-5.799,-4.084,-5.804),
	Vector3(-5.479,-3.746,-5.558), Vector3(-5.112,-3.776,-5.276),
	Vector3(-4.761,-3.858,-5.007), Vector3(-4.295,-3.899,-4.649),
	Vector3(-3.814,-3.878,-4.280), Vector3(-3.439,-3.771,-3.992),
	Vector3(-3.077,-3.693,-3.714), Vector3(-2.624,-3.505,-3.366),
	Vector3(-2.028,-3.428,-2.909)]
const PROFILE := [-12.0,-5.2,-2.35,-1.48,-1.23,-0.95,-0.58,0.0,0.48,0.85,1.14,1.5,2.1,3.8,7.0,12.0]
const HEIGHT := [-13.0,-2.55,-0.21,0.11,0.16,0.08,0.02,0.0,0.02,0.09,0.2,0.39,0.38,0.82,1.55,3.8]
const ROWS := 46

func build(upper: MeshInstance3D, grove: MultiMeshInstance3D) -> void:
	var snow := SurfaceTool.new()
	snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := PROFILE.size()
	var trees := grove.multimesh.mesh
	var rocks := (grove.get_node("SchistOutcrops") as MultiMeshInstance3D).multimesh.mesh
	for row in range(ROWS + 1):
		var d := row * 0.78
		var bend := smoothstep(10.0, 23.0, d)
		var center := -4.295 + 0.63 * sin(d * 0.41) - 0.24 * d + 12.0 * bend
		var level := -3.899 - 0.19 * d - 0.12 * sin(d * 0.52) - 14.0 * smoothstep(22, 35, d)
		for col in width:
			var offset: float = PROFILE[col]
			var edge := smoothstep(0.55, 2.8, absf(offset))
			var join: Vector3 = JOIN[clampi(col - 2, 0, 10)]
			if col < 2 or col > 12:
				join += Vector3(offset - clampf(offset,-1.85,2.1), HEIGHT[col] - 1.0, 0)
			var swell := sin(d * 1.12 + offset) * 0.38 + cos(d * 0.66 - offset) * 0.26
			var height: float = HEIGHT[col] + swell * (0.036 + edge)
			if offset > 0:
				height += edge * 0.59 * exp(-pow((d - 9.0) / 3.4, 2))
			var point := Vector3(center + offset * (1.0 + 0.075 * sin(d)), level + height, -4.65 - d)
			point = (join + Vector3(0, -0.19 * d, -d)).lerp(point, smoothstep(0, 5.2, d))
			if row == 0:
				point.z += 0.018
				point.y -= 0.005
			snow.set_color(Color(0.16 * (1.0 - edge), 0, 0))
			snow.set_uv(Vector2(point.x, point.z) * 0.37)
			snow.add_vertex(point)
			if row > 3 and row < 31:
				if col == 14 and row % 3 == 0:
					_place(rocks, point, Vector3(2.1, 0.87 + 0.43 * sin(d), 1.65), d)
				if (col == 2 and row in [14, 21, 22, 25]) or (col == 13 and row in [9, 12, 16, 18, 23, 27]):
					_place(trees, point, Vector3.ONE * (2.15 + 0.79 * sin(d * 1.8)), d)
				if col == 2 and row in [12, 14, 18, 19, 25]:
					_place(rocks, point, Vector3(0.82, 0.81, 1.23), d)
	for row in ROWS:
		for col in width - 1:
			var a := row * width + col
			for i in [a, a + width, a + 1, a + 1, a + width, a + width + 1]:
				snow.add_index(i)
	snow.generate_normals()
	snow.generate_tangents()
	var surface := upper.get_active_material(0).duplicate() as ShaderMaterial
	surface.set_shader_parameter("baked_occlusion", false)
	snow.set_material(surface)
	_place(snow.commit(), Vector3.ZERO, Vector3.ONE, 0.0)

func _place(mesh: Mesh, point: Vector3, size: Vector3, angle: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = Transform3D(Basis(Vector3.UP, angle).scaled_local(size), point)
	add_child(part)



