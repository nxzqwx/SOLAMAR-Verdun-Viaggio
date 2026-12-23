extends Node3D
var running := false
var phase := 0.0
var rotating := true
var lenses: Array[StandardMaterial3D] = []
var layers: Array[GPUParticles3D] = []

func _start_weather() -> void:
	var low := FogVolume.new()
	low.name = "ValleyWhiteout"
	low.size = Vector3(130,26,130)
	low.position = Vector3(0,-14,0)
	var field := ShaderMaterial.new()
	field.shader = preload("res://shaders/tower_valley.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = .014
	var clouds := NoiseTexture2D.new()
	clouds.seamless = true
	clouds.noise = noise
	field.set_shader_parameter("cloud_map",clouds)
	($Optics.material as ShaderMaterial).set_shader_parameter("drift",clouds)
	low.material = field
	add_child(low)
	_snow(14300,Vector3(9,6,10),.024, .35, 8)
	_snow(21000,Vector3(15,9,16),.035, .40, 11)
	_snow(850,Vector3(5,3,5),.045, .28, 13)
	_snow(27500,Vector3(19,3,18),.076,.64,16,true)
	var wind := $Wind.stream.duplicate() as AudioStreamWAV
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = roundi(wind.mix_rate*wind.get_length())
	$Wind.stream = wind
	$Wind.play()
	set_beacon(false)

func _snow(count: int, extents: Vector3, size: float, opacity: float, speed: float, valley := false) -> void:
	var flakes := GPUParticles3D.new()
	flakes.amount = count
	flakes.lifetime = extents.x / speed
	flakes.preprocess = flakes.lifetime
	flakes.fixed_fps = 60
	flakes.visibility_aabb = AABB(-extents*2,extents*4)
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = extents
	motion.direction = Vector3(.96,-.43,.16)
	motion.spread = 11
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = speed*.68
	motion.initial_velocity_max = speed*1.25
	motion.scale_min = .32
	motion.scale_max = 1.16
	flakes.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*size
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tower_snow.gdshader")
	material.set_shader_parameter("opacity",opacity)
	material.set_shader_parameter("blur",speed*.19)
	material.set_shader_parameter("far_limit",29. if valley else 16.)
	quad.material = material
	flakes.draw_pass_1 = quad
	add_child(flakes)
	if valley:
		flakes.position = Vector3(-13,-5.7,-6)
	else:
		layers.append(flakes)

func set_beacon(on: bool) -> void:
	running = on
	phase = 0.0
	$Optics.visible = on
	$Sweep.light_energy = 42 if on else 0
	$RedSpill.light_energy = 3.4 if on else 0
	for mat in lenses:
		mat.emission_energy_multiplier = (12.0 if "core" in mat.resource_name else 2.4) if on else 0.0

func _process(delta: float) -> void:
	if running and rotating:
		phase += delta*.83
	var direction := Vector3(-1,-.53,.06).rotated(Vector3.UP,phase)
	($Optics.material as ShaderMaterial).set_shader_parameter("axis",direction.normalized())
	$Sweep.look_at($Sweep.position + direction)
	for layer in layers:
		var extents := (layer.process_material as ParticleProcessMaterial).emission_box_extents
		layer.position = $Player.position + Vector3(-.5*extents.x,1.55+.21*extents.x,-.08*extents.x)

