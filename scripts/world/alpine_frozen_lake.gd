extends MeshInstance3D

const CENTER := Vector2(-81.0, 0.0)
const SIZE := Vector2(13.5, 23.0)
const ANGLE := -0.46
const ICE_LEVEL := -40.10

static func radius_at(point: Vector2) -> float:
	var offset := (point - CENTER).rotated(-ANGLE) / SIZE
	return offset.length() / _shore_scale(offset.angle())

static func _shore_scale(angle: float) -> float:
	var inlet := pow(maxf(0.0, cos(angle - 0.22)), 19.0)
	var near_cove := pow(maxf(0.0, cos(angle + 2.50)), 16.0)
	return 1.0 + 0.12 * sin(angle * 3.0 + 1.9) + 0.061 * cos(angle * 7.0) - 0.25 * inlet - 0.15 * near_cove

func sculpt(slope: MeshInstance3D) -> void:
	var basin := ArrayMesh.new()
	for i in slope.mesh.get_surface_count():
		var arrays := slope.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for v in vertices.size():
			var point := vertices[v]
			var radius := radius_at(Vector2(point.x, point.z))
			if radius >= 1.33:
				continue
			var edge := smoothstep(0.82, 1.04, radius)
			var bottom := lerpf(ICE_LEVEL - 1.2, ICE_LEVEL + 0.38, edge)
			var natural := smoothstep(1.05, 1.33, radius)
			point.y = lerpf(bottom, point.y, natural)
			vertices[v] = point
			normals[v] = Vector3.UP.lerp(normals[v], natural).normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		basin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		basin.surface_set_material(i, slope.get_active_material(i))
	slope.mesh = basin

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU * float(i) / 48.0
		var b := TAU * float(i + 1) / 48.0
		_vertex(surface, Vector2.ZERO)
		_vertex(surface, Vector2.from_angle(a) * _shore_scale(a) * 1.04)
		_vertex(surface, Vector2.from_angle(b) * _shore_scale(b) * 1.04)
	surface.generate_normals()
	mesh = surface.commit()
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://shaders/alpine_lake_ice.gdshader")
	material_override = ice
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _vertex(surface: SurfaceTool, offset: Vector2) -> void:
	var p := CENTER + (offset * SIZE).rotated(ANGLE)
	surface.set_uv(offset)
	surface.add_vertex(Vector3(p.x, ICE_LEVEL, p.y))
