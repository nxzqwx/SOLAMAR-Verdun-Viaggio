extends Node3D

const SEGMENTS := 180
const ROWS := 30

func _ready() -> void:
	_build_range(245.0, 16.0, 312, 0.46)
	_build_range(198.0, -6.0, 87, 0.24)

func _build_range(radius: float, summit: float, seed_value: int, haze: float) -> void:
	var relief := FastNoiseLite.new()
	relief.seed = seed_value
	relief.frequency = 0.017
	relief.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	relief.fractal_octaves = 5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(ROWS + 1):
		var slope := float(row) / ROWS
		for column in range(SEGMENTS + 1):
			var angle := lerpf(-1.32, 0.91, float(column) / SEGMENTS)
			var axis := Vector2(sin(angle), -cos(angle))
			var point := axis * radius
			var crag := relief.get_noise_2dv(point)
			var shoulder := relief.get_noise_2dv(point * 0.46)
			var edge := smoothstep(0.46, 1.1, absf(angle + 0.2))
			var high := summit + 10.0 * crag + 19.0 * shoulder - 82.0 * edge
			var run := radius - slope * 78.0
			var ridge := relief.get_noise_2dv(axis * (radius - slope * 64.0) * 1.8)
			var height := lerpf(high, -85.0, slope) + 14.0 * sin(slope * PI) * ridge
			surface.set_color(Color(ridge * 0.5 + 0.5, lerpf(haze, 1.0, edge), slope))
			surface.set_uv(Vector2(angle * 10.0, slope * 5.0))
			surface.add_vertex(Vector3(axis.x * run, height, axis.y * run))
	for row in ROWS:
		for column in SEGMENTS:
			var a := row * (SEGMENTS + 1) + column
			for index in [a, a + 1, a + SEGMENTS + 1, a + 1, a + SEGMENTS + 2, a + SEGMENTS + 1]:
				surface.add_index(index)
	surface.generate_normals()
	var peaks := MeshInstance3D.new()
	peaks.mesh = surface.commit()
	peaks.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	peaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/station_peaks.gdshader")
	material.set_shader_parameter("rock", preload("res://assets/textures/station_apron/T_Granite_BC.png"))
	peaks.material_override = material
	add_child(peaks)

