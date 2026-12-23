extends Node3D
const CHANNELS := [Vector4(1,0,0,0), Vector4(0,1,0,0), Vector4(0,0,1,0),
	Vector4(0,0,0,1), Vector4(0.33333,0.33333,0.33333,0)]
@onready var player: PlayerController = $Player

func _ready() -> void:
	var spawn := GameState.consume_pending_spawn_id()
	var returning := spawn == "from_library"
	var waking := spawn == "wake" and GameState.can_sleep()
	if waking:
		GameState.set_flag("woke_in_dorm")
		GameState.set_flag("library_snow",false)
		$TapeOverlay/CamcorderOSD.show_station_time("05:58",24)
	$TapeOverlay/CamcorderOSD.show_station_time("19:03")
	var arrival := $Room.find_child("From_Lounge", true, false) as Node3D
	player.global_position = arrival.global_position
	player.set_look_angles(deg_to_rad(10.3), deg_to_rad(-10.53))
	if returning:
		player.position = Vector3(1.29,.03,-.86)
		player.set_look_angles(1.17,-.12)
		if GameState.has_flag("read_storm_ledger"):
			$TapeOverlay/CamcorderOSD.show_station_time("02:47",24)
	elif waking or spawn == "beside_bunk":
		player.position = Vector3(-.42,.03,-1.84)
		player.set_look_angles(-.43,-.1)
	player.get_camera().fov = 58.0
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.light_color = Color(.24,.23,.21)
		beam.spot_range = 5.5
		beam.light_specular = .06
		beam.rotation_degrees = Vector3(-4,2,0)
		player.get_node("Head/FlashlightMount").position.x += .048
		player.set_hand_fill(Color(1,.89,.73), .22)
	$ShelfBounce.look_at(Vector3(-1.85,1.02,-2.26))
	$Window.look_at(Vector3(.1,.45,-2.8))
	$Threshold.look_at(Vector3(-.25,.25,-1.3))
	_restore_surfaces()
	_exterior()
	if GameState.has_flag("beacon_restarted") and GameState.is_refuge_night():
		_start_beacon()
	_setup_dorm("beside_bunk" if waking else spawn)
	if waking:
		_wake_up()

func _exterior() -> void:
	var night := GameState.is_refuge_night()
	if night:
		$Window.light_energy = .17
		$SillBounce.light_energy = .15
		$World.environment = $World.environment.duplicate()
		$World.environment.ambient_light_energy = .30
		$Storm.material = $Storm.material.duplicate()
		$Storm.material.albedo = Color(.22,.31,.48)
		var flakes := $Snow.draw_pass_1.duplicate() as PrimitiveMesh
		flakes.material = flakes.material.duplicate()
		flakes.material.albedo_color = Color(.34,.44,.62)
		$Snow.draw_pass_1 = flakes
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color(.066,.098,.17) if night else Color(.28,.39,.51)
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = QuadMesh.new()
	backdrop.mesh.size = Vector2(90,90)
	backdrop.position = Vector3(0,2,-14)
	backdrop.material_override = sky
	add_child(backdrop)
	var fir := StandardMaterial3D.new()
	fir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fir.albedo_color = Color(.023,.037,.064) if night else Color(.18,.26,.34)
	for i in 7:
		var tree := MeshInstance3D.new()
		tree.mesh = load("res://assets/models/tower_Spruce_0%d.res" % (i%3))
		tree.material_override = fir
		tree.rotation.y = i*1.72
		tree.rotation.z = .12*sin(i*1.6)
		var bounds := tree.mesh.get_aabb()
		tree.scale *= (4.45+sin(i*3.6))/bounds.size.y
		tree.position = Vector3(-4.3+i*1.4,-1,-9-i%3) - tree.basis * Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		add_child(tree)

func _restore_surfaces() -> void:
	var materials := {}
	for part: MeshInstance3D in $Room.find_children("*","MeshInstance3D",true,false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if part.name in [&"StormLamp",&"SM_Dorm_Panes"]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if not materials.has(source):
				materials[source] = _surface(source, source.resource_name.ends_with("_wet"))
			part.set_surface_override_material(i, materials[source])

func _surface(source: BaseMaterial3D, wet: bool) -> Material:
	if "Frost" in source.resource_name:
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://shaders/dorm_frost.gdshader")
		glass.set_shader_parameter("relief",source.roughness_texture)
		glass.set_shader_parameter("frost",source.albedo_texture)
		glass.set_shader_parameter("night",GameState.is_refuge_night())
		beacon_surfaces.append(glass)
		return glass
	if "bulb" in source.resource_name:
		var bulb := StandardMaterial3D.new()
		bulb.emission_enabled = true
		bulb.emission = Color(1,.84,.59)
		bulb.emission_energy_multiplier = 4
		return bulb
	if not source.albedo_texture or not source.normal_texture or not source.roughness_texture:
		var solid := source.duplicate() as BaseMaterial3D
		solid.vertex_color_use_as_albedo = false
		solid.ao_light_affect = 0.66
		return solid
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/dorm_melt.gdshader") if wet else preload("res://shaders/station_surface.gdshader")
	mat.set_shader_parameter("albedo_map", source.albedo_texture)
	mat.set_shader_parameter("albedo_tint",source.albedo_color * (1.45 if wet else 1.0))
	mat.set_shader_parameter("roughness_map", source.roughness_texture)
	mat.set_shader_parameter("roughness_weights", CHANNELS[source.roughness_texture_channel])
	mat.set_shader_parameter("metallic_factor", source.metallic)
	mat.set_shader_parameter("normal_map", source.normal_texture)

	mat.set_shader_parameter("occlusion_map", source.ao_texture)
	if wet:
		mat.set_shader_parameter("night",GameState.is_refuge_night())
		beacon_surfaces.append(mat)
	else:
		mat.set_shader_parameter("normal_depth",source.normal_scale * .5)
		mat.set_shader_parameter("baked_occlusion",source.ao_texture != null)
	return mat







const LOUNGE := "res://scenes/alpine_lounge.tscn"
var buckle: AudioStreamPlayer3D
var strap: Node3D
var latch: AudioStreamPlayer3D

func _setup_dorm(spawn: String) -> void:
	$TapeOverlay/MinimalHUD.bind_player(player)
	var ray := player.get_node("Head/Camera3D/InteractRay") as RayCast3D
	ray.add_exception(player)
	ray.collide_with_bodies = true
	ray.collision_mask = 3
	$Room.find_child("SM_Dorm_Gate",true,false).rotation.y = PI/2
	var door := Interactable.new()
	door.name = "LibraryDoor"
	door.collision_layer = 2
	door.collision_mask = 0
	door.position = Vector3(1.95,1.04,-.86)
	door.sfx_path = "res://assets/audio/sfx_flap_click.wav"
	door.sfx_volume_db = -20.
	door.whisper_text = "It won't budge."
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(.08,2.,.98)
	door.add_child(hit)
	add_child(door)
	var bed := AudioStreamPlayer.new()
	bed.name = "RoomTone"
	var air := preload("res://assets/audio/amb_bedroom_night.wav").duplicate() as AudioStreamWAV
	air.loop_mode = AudioStreamWAV.LOOP_FORWARD
	air.loop_end = roundi(air.get_length()*air.mix_rate)
	bed.stream = air
	bed.volume_db = -10.
	add_child(bed)
	bed.play()
	var wind := _sound("WindowWind",Vector3(.18,1.7,-5.91),preload("res://assets/audio/amb_dorm_glass.ogg"),-32.)
	wind.stream = wind.stream.duplicate()
	wind.stream.loop = true
	wind.unit_size = 2.8
	wind.play()
	create_tween().tween_property(wind,"volume_db",-18. if GameState.has_flag("woke_in_dorm") else -5.,1.7)
	strap = $Room.find_child("Strap_01",true,false)
	buckle = _sound("Buckle",strap.global_position,preload("res://assets/audio/sfx_flap_click.wav"),-28.)
	_schedule_tick()
	latch = _sound("Latch",Vector3(1.95,1.05,-.52),preload("res://assets/audio/sfx_flap_click.wav"),-18.)
	if GameState.has_flag("beacon_restarted"):
		if not GameState.has_flag("library_latch_released"):
			get_tree().create_timer(1.12,false).timeout.connect(_release_latch)
		else:
			$Room.find_child("LibraryLatch",true,false).position.y -= .025
			_unlock_library()
		if GameState.can_sleep():
			_offer_sleep()
		GameState.save_dorm_checkpoint("dorm",spawn)

func _unlock_library() -> void:
	$LibraryDoor.whisper_text = ""
	$LibraryDoor.target_scene_path = "res://scenes/alpine_library.tscn"
	$LibraryDoor.target_spawn_id = "from_dorm"

func _sound(label: String, point: Vector3, clip: AudioStream, db: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.stream = clip
	source.position = point
	source.volume_db = db
	source.max_distance = 8.
	add_child(source)
	return source

func _release_latch() -> void:
	GameState.set_flag("library_latch_released")
	_unlock_library()
	var bolt := $Room.find_child("LibraryLatch",true,false) as Node3D
	create_tween().tween_property(bolt,"position:y",bolt.position.y-.025,.12)
	latch.play()
	GameState.save_dorm_checkpoint("dorm")

func _schedule_tick() -> void:
	get_tree().create_timer(randf_range(11.,24.),false).timeout.connect(_tick)

func _tick() -> void:
	var rest := strap.rotation.x
	var movement := create_tween().set_trans(Tween.TRANS_SINE)
	movement.tween_property(strap,"rotation:x",rest+.085,.27)
	movement.tween_property(strap,"rotation:x",rest,.18)
	buckle.pitch_scale = randf_range(.92,1.08)
	movement.tween_callback(buckle.play)
	movement.tween_property(strap,"rotation:x",rest+.022,.12)
	movement.tween_property(strap,"rotation:x",rest,.18)
	_schedule_tick()

func _physics_process(_delta: float) -> void:
	if not GameState.is_transitioning and player.position.z > -.24 and absf(player.position.x)<.76:
		GameState.transition_to_scene(LOUNGE,"from_dorm")


func _exit_tree() -> void:
	AudioManager.stop_sfx(player.footstep_sfx)


# One slow pass every rotation. The glass, floor and shaft share a single clock.
const ROTATION_SECONDS := 7.6
var beacon_time := -2.35
var beacon_surfaces: Array[ShaderMaterial] = []
var beacon: SpotLight3D

func _start_beacon() -> void:
	beacon = SpotLight3D.new()
	beacon.name = "BeaconSweep"
	beacon.position = Vector3(.18,2.1,-5.76)
	beacon.light_color = Color(1,.105,.055)
	beacon.light_size = .18
	beacon.light_indirect_energy = 0.
	beacon.light_volumetric_fog_energy = 3.2
	beacon.light_specular = .45
	beacon.shadow_enabled = true
	beacon.shadow_blur = 1.6
	beacon.spot_angle = 33.
	beacon.spot_angle_attenuation = .85
	beacon.spot_range = 6.1
	beacon.spot_attenuation = .54
	add_child(beacon)
	var mist := FogVolume.new()
	mist.name = "SillHaze"
	mist.size = Vector3(3.35,2.65,3.8)
	mist.position = Vector3(.18,1.3,-4.43)
	var fog := FogMaterial.new()
	fog.density = .045
	fog.edge_fade = .75
	mist.material = fog
	add_child(mist)
	_update_beacon(0.)

func _process(delta: float) -> void:
	if beacon:
		_update_beacon(delta)

func _update_beacon(delta: float) -> void:
	beacon_time = wrapf(beacon_time+delta,-ROTATION_SECONDS*.5,ROTATION_SECONDS*.5)
	var strength := 1.0-smoothstep(.18,1.38,absf(beacon_time))
	beacon.visible = strength > .001
	beacon.light_energy = strength * 4.8
	beacon.look_at(Vector3(.18+beacon_time*2.35,.48,-2.62))
	for surface in beacon_surfaces:
		surface.set_shader_parameter("beacon_time",beacon_time)

func _offer_sleep() -> void:
	var bunk := Interactable.new()
	bunk.name = "LowerBunk01"
	bunk.prompt_label = "SLEEP"
	bunk.collision_layer = 2
	bunk.collision_mask = 0
	bunk.sfx_path = ""
	var marker := $Room.find_child("SleepAim",true,false) as Node3D
	bunk.position = marker.global_position + Vector3(.21,.02,-.20)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.52,.56,1.72)
	hit.shape = box
	bunk.add_child(hit)
	add_child(bunk)
	# Both mattresses share one tall movement proxy. Only the lower quilt is usable.
	var ray := player.get_node("Head/Camera3D/InteractRay") as RayCast3D
	ray.add_exception($Room.find_child("Bunk01*",true,false))
	bunk.activated.connect(_sleep,CONNECT_ONE_SHOT)

const BARS := .105

func _letterbox(amount: float) -> void:
	$TapeOverlay/Top.anchor_bottom = amount
	$TapeOverlay/Bottom.anchor_top = 1.0-amount
	$TapeOverlay/CamcorderOSD.modulate.a = 1.-smoothstep(.0,.055,amount)

func _sleep() -> void:
	if not GameState.can_sleep() or GameState.is_transitioning:
		return
	player.velocity = Vector3.ZERO
	var camera := player.get_camera()
	var mount := player.get_node_or_null("Head/FlashlightMount") as Node3D
	if mount:
		mount.hide()
	var quilt := $Room.find_child("Throw_01",true,false) as Node3D
	var creak := _sound("BedCreak",$LowerBunk01.position,preload("res://assets/audio/sfx_wood_soft.wav"),-19.)
	creak.pitch_scale = .87
	creak.unit_size = .85
	creak.max_db = -25.
	# Drift toward the pillow from the player's actual view, staying outside the ladder.
	var eye := Vector3(-.72,1.01,-1.89)
	var end := Transform3D(Basis.IDENTITY,eye).looking_at(Vector3(-1.48,.57,-1.54))
	end.basis = end.basis.rotated(end.basis.z,.064)
	var settle := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	settle.tween_method(_letterbox,0.,BARS,.56)
	settle.tween_property(camera,"global_transform",end,2.52)
	settle.tween_property(camera,"fov",51.,2.55)
	settle.tween_callback(creak.play).set_delay(1.05)
	settle.tween_property(quilt,"position:y",quilt.position.y+.008,.45).set_delay(1.05)
	settle.tween_property(quilt,"position:y",quilt.position.y,.54).set_delay(1.5).from(quilt.position.y+.008)
	settle.tween_property($WindowWind,"volume_db",-38.,1.83).set_delay(1.1)
	settle.tween_property($RoomTone,"volume_db",-28.,1.45).set_delay(1.48)
	GameState.transition_to_scene(scene_file_path,"wake",1.82,1.65,1.16,.94)

func _wake_up() -> void:
	# Keep the collision capsule in the clear aisle. Slide out from under the
	# upper rail before raising the camera back to standing height.
	player.controls_locked = true
	_letterbox(BARS)
	var mount := player.get_node_or_null("Head/FlashlightMount") as Node3D
	if mount:
		mount.hide()
	var watch := $Room.find_child("WatchAim",true,false) as Node3D
	var sound := _sound("WatchTick",watch.global_position,preload("res://assets/audio/sfx_flap_click.wav"),-28.)
	sound.pitch_scale = 1.64
	sound.unit_size = 3.
	sound.max_db = -23.
	var camera := player.get_camera()
	camera.fov = 52.
	camera.global_position = Vector3(-1.48,.77,-1.56)
	camera.rotation = Vector3(0.,-.56,-.075)
	camera.reset_physics_interpolation()
	var wake := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wake.tween_interval(.42)
	for i in 3:
		wake.tween_callback(sound.play)
		wake.tween_interval(1.)
	wake.tween_property(camera,"global_position",Vector3(-.72,.95,-1.81),1.24)
	wake.parallel().tween_property(camera,"rotation",Vector3.ZERO,1.24)
	wake.parallel().tween_property(camera,"fov",58.,2.4)
	wake.parallel().tween_property(camera,"position",Vector3.ZERO,1.16).set_delay(1.24)
	wake.parallel().tween_method(_letterbox,BARS,0.,.86).set_delay(1.54)
	await wake.finished
	if mount:
		mount.show()
	player.controls_locked = false

