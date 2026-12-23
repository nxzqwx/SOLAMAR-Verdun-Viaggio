extends Node3D

const MODEL := preload("res://assets/models/gondola_start.glb")
const SLOPE := 0.095
const HEIGHT := 4.12
var car := Node3D.new()
var travel := 0.0
var cars: Array[Node3D] = []
const SPACING := 15.0
var steel := StandardMaterial3D.new()

func _ready() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	var landscape := preload("res://scripts/world/alpine_backdrop.gd").new()
	add_child(landscape)
	landscape.adopt_scenery(model)
	landscape.rotation.y = .48
	landscape.position.y = -22
	var village := landscape.get_node("Alpine_Valley_Village") as MeshInstance3D
	for slot in village.mesh.get_surface_count():
		var material := village.get_active_material(slot) as BaseMaterial3D
		if material and material.emission_enabled:
			material.emission_energy_multiplier *= 4.0
	for part in ["Alpine_Cable_Runs", "Alpine_Pylon"]:
		landscape.get_node(part).hide()
	add_child(car)
	for part in model.find_children("*","MeshInstance3D",true,false):
		if part.name.begins_with("Gondola_") or part.name.ends_with("_Glass"):
			part.reparent(car)
	model.queue_free()
	steel.albedo_color = Color("#28313b")
	steel.metallic = 0.55
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("#afc3d6")
	_box(car,Vector3(0,2.274,0),Vector3(2.53,0.07,2.96),snow)
	_box(car,Vector3(0,2.345,0),Vector3(0.52,0.12,1.3),steel)
	for side in [-1,1]:
		_rod(car,Vector3(0,2.36,side*0.55),Vector3(0,3.25,0),0.065)
	_rod(car,Vector3(0,3.2,0),Vector3(0,HEIGHT,0),0.097)
	_box(car,Vector3(0,HEIGHT,0),Vector3(.23,.18,1.1),steel).rotation.x = atan(SLOPE)
	for offset in [-.41,-.22,.22,.41]:
		var center := Vector3(0,HEIGHT-offset*SLOPE,offset)
		_rod(car,center-Vector3.RIGHT*.145,center+Vector3.RIGHT*.145,.135)
	_rod(self,Vector3(0,HEIGHT+130*SLOPE,-130),Vector3(0,HEIGHT-90*SLOPE,90),.034)
	var lamp := OmniLight3D.new()
	car.add_child(lamp)
	lamp.position = Vector3(.56,1.78,-.31)
	lamp.light_color = Color(1,.57,.23)
	lamp.light_energy = 4.5
	lamp.omni_range = 3.7
	lamp.shadow_enabled = true
	_detail_car(snow)
	cars.append(car)
	for i in 2:
		var next := car.duplicate() as Node3D
		add_child(next)
		next.get_node("Number").text = str(19 - i)
		cars.append(next)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://shaders/station_dusk_sky.gdshader")
	sky.set_shader_parameter("storm",preload("res://assets/textures/station_apron/T_StormClouds.png"))
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.55,.65,.82)
	env.ambient_light_energy = .39
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 54
	env.fog_depth_end = 210
	env.fog_density = .86
	env.fog_light_color = Color(.19,.27,.39)
	env.fog_sky_affect = .06
	add_child(world)
	var moon := DirectionalLight3D.new()
	add_child(moon)
	moon.rotation = Vector3(-.72,.8,0)
	moon.light_color = Color(.6,.72,1)
	moon.light_energy = .55
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(8,4.9,8)
	camera.fov = 46
	camera.look_at(Vector3(-2,1.35,1.8))
	camera.make_current()
	_add_snow()

func _add_snow() -> void:
	var snow := GPUParticles3D.new()
	snow.position = Vector3(0,8,0)
	snow.amount = 840
	snow.lifetime = 11
	snow.preprocess = 11
	snow.visibility_aabb = AABB(Vector3(-16,-23,-17),Vector3(32,26,34))
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(11,1,12)
	drift.direction = Vector3(.35,-1,-.17)
	drift.spread = 12
	drift.initial_velocity_min = .94
	drift.initial_velocity_max = 1.36
	drift.gravity = Vector3(.02,-.05,0)
	drift.scale_min = .45
	snow.process_material = drift
	var quad := QuadMesh.new()
	quad.size = Vector2(.025,.037)
	var flake := StandardMaterial3D.new()
	flake.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake.albedo_color = Color(.81,.87,1,.48)
	flake.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	flake.distance_fade_min_distance = 1.5
	flake.distance_fade_max_distance = 4
	quad.material = flake
	snow.draw_pass_1 = quad
	add_child(snow)

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = steel
	part.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	part.position = (a+b)*.5
	parent.add_child(part)

func _detail_car(snow: Material) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#a13722")
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("#d6bd89")
	for side in [-1,1]:
		_box(car,Vector3(side*1.249,.43,0),Vector3(.025,.43,2.9),paint)
		_box(car,Vector3(side*1.251,.69,0),Vector3(.027,.047,2.91),trim)
		_box(car,Vector3(side*1.246,2.12,0),Vector3(.05,.13,2.94),paint)
		_box(car,Vector3(side*1.25,1.1,side*1.423),Vector3(.069,2.28,.074),steel)
		_box(car,Vector3(0,.43,side*1.466),Vector3(2.5,.43,.042),paint)
		_box(car,Vector3(0,.69,side*1.467),Vector3(2.5,.047,.045),trim)
		_box(car,Vector3(0,2.12,side*1.46),Vector3(2.51,.13,.048),paint)
	_box(car,Vector3(0,.011,0),Vector3(2.54,.18,2.99),steel)
	_box(car,Vector3(0,2.21,0),Vector3(2.59,.08,3.01),steel)
	_box(car,Vector3(0,2.286,0),Vector3(2.59,.075,3.01),snow)
	for x in [-1.12,1.12]:
		_box(car,Vector3(x,1.12,1.46),Vector3(.052,2.11,.066),steel)
		for y in [.81,1.85]:
			_rod(car,Vector3(x,y,1.45),Vector3(x,y,1.57),.026)
		_rod(car,Vector3(x,.81,1.57),Vector3(x,1.85,1.57),.023)
	_box(car,Vector3(0,1.39,1.469),Vector3(1.71,1,.054),steel)
	_box(car,Vector3(0,1.39,1.5),Vector3(1.61,.91,.018),paint)
	var plate := Label3D.new()
	plate.name = "Number"
	plate.text = "17"
	plate.font_size = 92
	plate.pixel_size = .008
	plate.modulate = Color("#f0deb5")
	plate.outline_size = 0
	plate.position = Vector3(0,1.39,1.518)
	car.add_child(plate)
	for i in 4:
		_box(car,Vector3(.83,.428+i*.055,1.495),Vector3(.34,.026,.032),steel)


func _process(delta: float) -> void:
	travel += delta
	for i in cars.size():
		var z := SPACING - fposmod(travel * .30 + SPACING + i * SPACING, cars.size() * SPACING)
		cars[i].position = Vector3(0,-SLOPE*z,z)


