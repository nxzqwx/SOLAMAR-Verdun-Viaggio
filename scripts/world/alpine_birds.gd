extends Node3D

# Alpine choughs. Each bird has a shoulder and a wrist so its outer wing can
# trail the downstroke and tuck slightly on the recovery.
const FORMATION := [
	Vector3(0, 0.1, 0), Vector3(-2.2, 0.8, 1.8),
	Vector3(1.0, -0.5, 3.1), Vector3(-4.4, -0.5, 3.6),
	Vector3(-1.6, 0.15, 5.2), Vector3(-4.0, 1.15, 6.7),
]

var _birds: Array[Node3D] = []
var _time := 0.0

func _ready() -> void:
	var feathers := _material(Color("#303741"))
	var flight_feathers := _material(Color("#242b34"))
	var bill := _material(Color("#aa8c46"))
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var inner := _fan(Vector3(0.13, 0.017, 0.016), [
		Vector3(0.0, 0, -0.102), Vector3(0.13, 0.01, -0.133),
		Vector3(0.32, 0.026, -0.096), Vector3(0.32, 0.006, 0.085),
		Vector3(0.19, 0.0, 0.151), Vector3(0.0, 0, 0.12),
	])
	var outer := _fan(Vector3(0.12, 0.009, 0.038), [
		Vector3(0.0, 0.026, -0.096), Vector3(0.17, 0.007, -0.050),
		Vector3(0.32, -0.012, 0.045), Vector3(0.39, -0.020, 0.097),
		Vector3(0.35, -0.019, 0.105), Vector3(0.36, -0.022, 0.131),
		Vector3(0.29, -0.013, 0.137), Vector3(0.29, -0.016, 0.157),
		Vector3(0.18, 0.0, 0.152), Vector3(0.0, 0.006, 0.085),
	])
	var tail := _fan(Vector3(0, 0.004, 0.21), [
		Vector3(-0.035, 0.02, 0.118), Vector3(0.035, 0.02, 0.118),
		Vector3(0.081, -0.008, 0.29), Vector3(0.039, -0.004, 0.314),
		Vector3(-0.039, -0.004, 0.314), Vector3(-0.081, -0.008, 0.29),
	])

	for i in FORMATION.size():
		var bird := Node3D.new()
		bird.name = "Bird%d" % (i + 1)
		add_child(bird)
		_shape(bird, sphere, feathers, Vector3(0, 0, 0.004), Vector3(0.147, 0.162, 0.365))
		_shape(bird, sphere, feathers, Vector3(0, 0.042, -0.155), Vector3(0.089, 0.093, 0.115))
		_shape(bird, sphere, bill, Vector3(0, 0.032, -0.222), Vector3(0.034, 0.028, 0.066))
		_shape(bird, tail, flight_feathers)
		for side in [-1, 1]:
			var shoulder := Node3D.new()
			shoulder.name = "LeftWing" if side < 0 else "RightWing"
			shoulder.position = Vector3(side * 0.04, 0.03, -0.026)
			bird.add_child(shoulder)
			var wing := Node3D.new()
			wing.scale.x = float(side)
			shoulder.add_child(wing)
			_shape(wing, inner, feathers)
			var wrist := Node3D.new()
			wrist.position = Vector3(0.32, 0, 0)
			wing.add_child(wrist)
			_shape(wrist, outer, flight_feathers)
		_birds.append(bird)
	_process(0.0)

func _process(delta: float) -> void:
	_time += delta
	for i in _birds.size():
		var bird := _birds[i]
		var t := _time - 0.55 - 0.11 * i
		var sway := sin(t * 0.70 + i * 0.83)
		bird.position = Vector3(
			-10.4 - 0.73 * t - 0.081 * t * t + 0.50 * sway,
			0.75 - 0.23 * t + 0.24 * sin(t * 1.05 + i * 0.53),
			8.6 - 4.65 * t
		) + FORMATION[i]
		var heading := Vector3(-0.73 - 0.162 * t + 0.35 * cos(t * 0.70 + i * 0.83), -0.22, -4.65)
		var size := 0.77 + 0.056 * (i % 4)
		bird.basis = Basis.looking_at(heading).scaled(Vector3.ONE * size)
		bird.rotate_object_local(Vector3.FORWARD, 0.11 + 0.075 * sway)

		var cycle := _time * (12.7 + 0.39 * i) + i * 1.71
		var flapping := smoothstep(-0.10, 0.45, sin(_time * 1.40 + i * 0.76))
		var stroke := sin(cycle) + 0.18 * sin(2.0 * cycle)
		var lift := 0.065 + 0.48 * stroke * flapping
		for side in [-1, 1]:
			var shoulder: Node3D = bird.get_node("LeftWing" if side < 0 else "RightWing")
			shoulder.rotation.z = side * lift
			var wrist := shoulder.get_child(0).get_child(1) as Node3D
			wrist.rotation.z = (0.25 * sin(cycle - 1.1) - 0.065) * flapping
			wrist.rotation.y = -0.035 - 0.23 * maxf(0.0, -sin(cycle)) * flapping

func _material(color: Color) -> StandardMaterial3D:
	var feathers := StandardMaterial3D.new()
	feathers.albedo_color = color
	feathers.roughness = 0.86
	feathers.cull_mode = BaseMaterial3D.CULL_DISABLED
	return feathers

func _shape(parent: Node3D, mesh: Mesh, feathers: Material, at := Vector3.ZERO, size := Vector3.ONE) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = feathers
	part.position = at
	part.scale = size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)

func _fan(center: Vector3, outline: Array[Vector3]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		surface.add_vertex(center)
		surface.add_vertex(outline[i])
		surface.add_vertex(outline[(i + 1) % outline.size()])
	surface.generate_normals()
	return surface.commit()
