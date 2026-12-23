extends Node3D

const X_MIN := -2.69
const X_MAX := 5.94
const Z_MIN := 0.19
const Z_MAX := 5.49
const COLUMNS := 64
const ROWS := 46

func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(ROWS + 1):
		var z := lerpf(Z_MIN, Z_MAX, float(row) / ROWS)
		for column in range(COLUMNS + 1):
			var x := lerpf(X_MIN, X_MAX, float(column) / COLUMNS)
			var depth := _depth(x, z)
			var h := 0.045
			surface.set_normal(Vector3(_depth(x - h, z) - _depth(x + h, z), 2.0 * h,
				_depth(x, z - h) - _depth(x, z + h)).normalized())
			surface.set_uv(Vector2(x, z) * 0.85)
			surface.set_color(Color(_worn(x, z), clampf(depth / 0.36, 0.0, 1.0), 0.0))
			surface.add_vertex(Vector3(x, depth, z))
	for row in ROWS:
		for column in COLUMNS:
			var v := row * (COLUMNS + 1) + column
			for index in [v, v + 1, v + COLUMNS + 1, v + 1, v + COLUMNS + 2, v + COLUMNS + 1]:
				surface.add_index(index)
	surface.generate_tangents()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/station_snow_cover.gdshader")
	finish.set_shader_parameter("snow_color", preload("res://assets/textures/station_apron/T_Trodden_BC.png"))
	finish.set_shader_parameter("snow_normal", preload("res://assets/textures/station_apron/T_Trodden_N.png"))
	finish.set_shader_parameter("snow_depth", preload("res://assets/textures/station_apron/T_Trodden_Height.png"))
	finish.set_shader_parameter("concrete_color", preload("res://assets/textures/station_apron/T_Concrete_BC.png"))
	_add_walkable_snow("WindPackedApron", surface.commit(), finish)
	_add_walkable_snow("ArrivalSnowBank", _make_arrival_bank(), finish)

func _add_walkable_snow(label: String, mesh: ArrayMesh, finish: ShaderMaterial) -> void:
	var cover := MeshInstance3D.new()
	cover.name = label
	cover.mesh = mesh
	cover.material_override = finish
	add_child(cover)
	cover.create_trimesh_collision()

func _make_arrival_bank() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT := 20
	for row in range(COUNT + 1):
		var distance := float(row) / COUNT
		for column in range(COUNT + 1):
			var across := float(column) / COUNT
			var left := lerpf(-3.85, -4.64, distance)
			var right := lerpf(-0.49, -1.81, distance)
			var x := lerpf(left, right, across)
			var z := lerpf(6.31, 8.53 - 0.25 * sin(across * PI), distance)
			var shoulder := 1.0 - smoothstep(0.0, 0.21, minf(across, 1.0 - across))
			var y := 0.045 - 0.13 * distance - 0.46 * shoulder
			y -= 0.53 * smoothstep(0.78, 1.0, distance)
			y += 0.023 * sin(x * 6.7 + z * 3.2) * sin(distance * PI)
			surface.set_uv(Vector2(x, z) * 0.85)
			surface.set_color(Color(0.16, 0.48, 0.0))
			surface.add_vertex(Vector3(x, y, z))
	for row in COUNT:
		for column in COUNT:
			var v := row * (COUNT + 1) + column
			for index in [v, v + 1, v + COUNT + 1, v + 1, v + COUNT + 2, v + COUNT + 1]:
				surface.add_index(index)
	surface.generate_normals()
	surface.generate_tangents()
	return surface.commit()

func _worn(x: float, z: float) -> float:
	var center := -0.07 + 0.37 * sin(z * 0.46)
	var width := 0.72 + z * 0.13
	var edge := absf(x - center) / width + 0.12 * sin(x * 8.0 + z * 5.0)
	return (1.0 - smoothstep(0.24, 1.32, edge)) * (1.0 - 0.61 * smoothstep(0.65, 4.2, z))

func _depth(x: float, z: float) -> float:
	var margin := minf(minf(x - X_MIN, X_MAX - x), minf(z - Z_MIN, Z_MAX - z))
	var blend := smoothstep(0.0, 0.58, margin)
	var rail_drift := 0.29 * _bank(x, z, Vector2(-1.89, 3.14), Vector2(0.73, 1.36))
	var office_drift := 0.24 * _bank(x, z, Vector2(1.62, 1.94), Vector2(0.77, 1.04))
	var foreground := 0.19 * _bank(x, z, Vector2(-1.17, 4.63), Vector2(1.25, 0.68))
	var lee_drift := 0.20 * _bank(x, z, Vector2(4.62, 3.45), Vector2(1.02, 1.47))
	var ripples := 0.022 * sin(z * 5.4 + x * 2.2 + sin(z * 2.3))
	ripples += 0.014 * sin(x * 6.7 - z * 2.9 + cos(x * 3.4))
	ripples += 0.009 * sin(x * 11.6 + z * 9.7)
	var loose := 0.074 + rail_drift + office_drift + foreground + lee_drift + ripples
	return lerpf(-0.025, lerpf(loose, 0.013 + ripples * 0.17, _worn(x, z)), blend)

func _bank(x: float, z: float, center: Vector2, width: Vector2) -> float:
	var offset := (Vector2(x, z) - center) / width
	return exp(-offset.length_squared())
