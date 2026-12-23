extends Node3D

@export var snow := false
var visual_study := false
var snow_shell: Node3D
var snow_rig: Node3D
var reading := false
var warm_materials: Array[ShaderMaterial] = []
var tick: AudioStreamPlayer3D
var switch_sound: AudioStreamPlayer3D
var air: AudioStreamPlayer3D
@onready var player: PlayerController = $Player

func _enter_tree() -> void:
	# Strip the unused shell before children register physics or render resources.
	snow = snow or GameState.has_flag("library_snow")
	if snow:
		$Room/Warm.free()
		$WarmRig.free()
	else:
		snow_shell = $Room/Snow
		snow_rig = $SnowRig
		snow_shell.owner = null
		snow_rig.owner = null
		$Room.remove_child(snow_shell)
		remove_child(snow_rig)

func _ready() -> void:
	_restore_surfaces()
	GameState.consume_pending_spawn_id()
	$RetroOverlay/CamcorderOSD.show_station_time("19:03")
	$Reflection.update_mode = ReflectionProbe.UPDATE_ONCE
	for offset in [-.32,.32]:
		var spill := $Spill2900K.duplicate() as OmniLight3D
		spill.position.z += offset
		add_child(spill)
	player.position = $Room/Shared/From_Dorm.global_position
	var aim := Vector3(-0.32,1.14,-1.90) - Vector3(.98,1.56,-1.35)
	player.set_look_angles(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
	player.get_camera().fov = 68
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var beam := $Player/Head/FlashlightMount/FlashlightSpot as SpotLight3D
		# 4300 K tungsten, attenuated for close reading.
		beam.light_color = Color(.24,.213,.178)
		beam.spot_range = 5.5
		beam.light_specular = .06
		beam.rotation_degrees = Vector3(-4,2,0)
		$Player/Head/FlashlightMount.position.x += .048
		player.set_hand_fill(Color(.78,.89,1) if snow else Color(1,.89,.73),.22)
	if snow:
		_apply_snow()
	if visual_study:
		return
	_setup_interactions()
	_setup_audio()
	GameState.save_dorm_checkpoint("library")

func _restore_surfaces(branch: Node = $Room) -> void:
	var warm := $Room.get_node_or_null("Warm")
	var cache := {}
	for part: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if part.name == &"PendantShade":
			# Keep the bright point source from clipping its own reflector.
			part.layers = 4
		var wet := part.name in [&"SM_Library_Threshold",&"SM_Library_FloorBay_04"]
		for i in part.mesh.get_surface_count():
			var src := part.mesh.surface_get_material(i) as BaseMaterial3D
			var key := [src,wet,part.name == &"PendantShade"]
			if not cache.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://shaders/library_surface.gdshader")
				mat.set_shader_parameter("tint",src.albedo_color)
				mat.set_shader_parameter("albedo_map",src.albedo_texture)
				mat.set_shader_parameter("normal_map",src.normal_texture)
				mat.set_shader_parameter("relief",.35 if wet else src.normal_scale)
				mat.set_shader_parameter("roughness_map",src.roughness_texture)
				mat.set_shader_parameter("roughness",src.roughness)
				mat.set_shader_parameter("metal",src.metallic)
				mat.set_shader_parameter("occlusion_map",src.ao_texture)
				mat.set_shader_parameter("damp",wet)
				mat.set_shader_parameter("bulb",src.resource_name.ends_with("_bulb"))
				if part.name == &"PendantShade" and not src.emission_enabled:
					mat.set_shader_parameter("reflector",true)
				if warm and warm.is_ancestor_of(part):
					warm_materials.append(mat)
				cache[key] = mat
			part.set_surface_override_material(i,cache[key])



func _target(label: String, marker: Node3D, size: Vector3) -> Interactable:
	var target := Interactable.new()
	target.name = label
	target.collision_layer = 2
	target.collision_mask = 0
	target.position = marker.global_position
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	target.add_child(hit)
	add_child(target)
	return target

func _setup_interactions() -> void:
	$RetroOverlay/MinimalHUD.bind_player(player)
	var ray := $Player/Head/Camera3D/InteractRay as RayCast3D
	ray.add_exception(player)
	# The rectangular movement proxy extends above the sloped bookmark.
	ray.add_exception($Room/Shared.find_child("Lectern*",true,false))
	ray.collide_with_bodies = true
	ray.collision_mask = 3
	var door := _target("DormDoor",$Room/Shared/DormExit,Vector3(.1,2.0,1.02))
	door.position += Vector3(-.09,0,.345) # Centre on the leaf, ahead of the snow collision.
	door.sfx_path = "res://assets/audio/sfx_flap_click.wav"
	door.sfx_volume_db = -20
	door.target_scene_path = "res://scenes/alpine_dorm.tscn"
	door.target_spawn_id = "from_library"
	var book := _target("Register",$Room/Shared/LedgerAim,Vector3(.66,.16,.58))
	book.rotation_degrees = Vector3(21,7,0)
	book.sfx_path = "res://assets/audio/sfx_page_turn.wav"
	book.sfx_volume_db = -15
	book.is_note = true
	book.note_title = "Winter register · 1987"
	book.note_body = "The beacon marks the avalanche line.\nThe passenger cable ends here.\nThe last man down must use the service car.\nLeave his key on the counter."
	book.activated.connect(func():
		reading = true
		player.velocity = Vector3.ZERO
	)
	GameState.note_state_changed.connect(_note_changed)

func _note_changed(open: bool, _title: String, _body: String) -> void:
	if open or not reading:
		return
	reading = false
	if GameState.has_flag("read_storm_ledger") or snow or GameState.is_transitioning:
		return
	tick.stop()
	$WarmRig/Clock.stop()
	GameState.is_transitioning = true
	# Keep the camcorder display above the tracking fault. Copy the CRT result
	# explicitly because the tape shader also samples the screen.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	var fault := ColorRect.new()
	fault.name = "Tracking"
	fault.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tape := ShaderMaterial.new()
	tape.shader = preload("res://shaders/library_tracking.gdshader")
	fault.material = tape
	$RetroOverlay.add_child(copy)
	$RetroOverlay.add_child(fault)
	$RetroOverlay.move_child(copy,1)
	$RetroOverlay.move_child(fault,2)
	fault.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	air.volume_db = -36.
	air.play()
	var change := create_tween()
	change.tween_interval(.19)
	change.tween_callback(switch_sound.play)
	change.tween_property($WarmRig/Pendant2700K,"light_energy",.12,.23)
	change.parallel().tween_method(_freeze,0.,1.,1.14)
	change.parallel().tween_method(func(value: float): tape.set_shader_parameter("progress",value),0.,.54,1.14)
	change.parallel().tween_property(air,"volume_db",-5.,1.14)
	change.tween_callback(_reveal)
	change.tween_method(func(value: float): tape.set_shader_parameter("progress",value),.54,1.,.98)
	change.parallel().tween_property(air,"volume_db",-17.,.98)
	change.tween_callback(copy.queue_free)
	change.tween_callback(fault.queue_free)
	change.tween_callback(func(): GameState.is_transitioning = false)

func _freeze(amount: float) -> void:
	for mat in warm_materials:
		mat.set_shader_parameter("freeze",amount)

func _reveal() -> void:
	# Leave the controller, book, door, and interaction areas in the tree.
	warm_materials.clear()
	$Room/Warm.free()
	$WarmRig.free()
	$Room.add_child(snow_shell)
	add_child(snow_rig)
	_restore_surfaces(snow_shell)
	snow_shell = null
	snow_rig = null
	snow = true
	GameState.set_flag("read_storm_ledger")
	GameState.set_flag("library_snow")
	AudioManager.stop_sfx(player.footstep_sfx)
	_apply_snow()
	var probe := $Reflection.duplicate() as ReflectionProbe
	$Reflection.free()
	add_child(probe)
	GameState.save_dorm_checkpoint("library")

func _apply_snow() -> void:
	var env := $World.environment.duplicate() as Environment
	env.ambient_light_energy = .44
	$World.environment = env
	$RetroOverlay/CamcorderOSD.show_station_time("01:44",24)
	player.set_hand_fill(Color(.78,.89,1),.22)
	player.footstep_sfx = "res://assets/audio/sfx_step_snow.wav"
	player.footstep_volume_db = -21.

func _spot(label: String, point: Vector3, clip: AudioStream, db: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.stream = clip
	source.position = point
	source.volume_db = db
	source.max_distance = 6.
	add_child(source)
	return source

func _setup_audio() -> void:
	var bed := AudioStreamPlayer.new()
	bed.name = "RoomTone"
	var tone := preload("res://assets/audio/amb_room_library.wav").duplicate() as AudioStreamWAV
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = roundi(tone.get_length()*tone.mix_rate)
	bed.stream = tone
	bed.volume_db = -10.
	add_child(bed)
	bed.play()
	air = _spot("MuffledAir",$Room/Shared/DormExit.global_position,preload("res://assets/audio/amb_dorm_glass.ogg").duplicate(),-17.)
	air.stream.loop = true
	if snow:
		air.play()
		return
	var click := preload("res://assets/audio/sfx_flap_click.wav")
	switch_sound = _spot("Switch",$WarmRig/Pendant2700K.position,click,-15.)
	switch_sound.pitch_scale = .81
	tick = _spot("Tick",Vector3(-1.345,.97,-1.408),click,-25.)
	var clock := Timer.new()
	clock.name = "Clock"
	clock.wait_time = 1.
	$WarmRig.add_child(clock)
	clock.timeout.connect(func():
		tick.pitch_scale = 1.33 if tick.pitch_scale < 1.3 else 1.21
		tick.play()
	)
	clock.start()

func _exit_tree() -> void:
	if snow_shell:
		snow_shell.free()
		snow_rig.free()
	if is_instance_valid(player):
		AudioManager.stop_sfx(player.footstep_sfx)





