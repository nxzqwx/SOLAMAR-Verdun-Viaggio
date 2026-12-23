extends Node3D

const KITCHEN := "res://scenes/alpine_kitchen.tscn"

var office_items: Array[Interactable] = []
var window_target: Interactable
var staff_door: Interactable
var narrator := preload("res://scripts/world/alpine_narrator.gd").new()
var score_fade: Tween

func _ready() -> void:
	var arrival := GameState.consume_pending_spawn_id()
	$TapeOverlay/CamcorderOSD.show_station_time("18:05")
	_start_lobby_audio()
	add_child(narrator)
	narrator.soften_during_speech($LobbyScore)
	narrator.soften_during_speech($Hum)
	if arrival != "from_kitchen":
		narrator.cue(6, 5.5)
	var player := $Player as PlayerController
	player.set_look_angles(atan2(-2.81,-1.88),-0.075)
	if arrival == "from_kitchen":
		player.position = Vector3(-.47,.02,-2.36)
		player.set_look_angles(PI,0)
	var camera := player.get_node("Head/Camera3D") as Camera3D
	camera.fov = 72.0
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/lobby_glass.gdshader")
	pane.set_shader_parameter("night",GameState.is_refuge_night())
	pane.set_shader_parameter("whiteout",GameState.saw_slide())
	if GameState.is_refuge_night():
		$WindowLight.light_energy = .29
		$ValleyLight.light_energy = .17
		$World.environment = $World.environment.duplicate()
		$World.environment.ambient_light_energy = .19
	pane.set_shader_parameter("ridge", preload("res://assets/textures/ticket_lobby/T_Ridge.png"))
	pane.set_shader_parameter("frost", preload("res://assets/textures/ticket_lobby/T_Frost_BC.png"))
	var materials := {}
	for part: MeshInstance3D in $Lobby.find_children("*","MeshInstance3D",true,false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as BaseMaterial3D
			if not source:
				continue
			if source.resource_name.contains("Frost"):
				part.set_surface_override_material(i,pane)
				continue
			if not materials.has(source):
				var mat := source.duplicate() as BaseMaterial3D
				mat.vertex_color_use_as_albedo = false
				mat.ao_light_affect = 0.65
				if part.name == &"Filament_bulb":
					mat.emission_energy_multiplier = 1.6
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				if mat.normal_enabled:
					mat.normal_scale = .28
				materials[source] = mat
			part.set_surface_override_material(i,materials[source])
	var draft := preload("res://scripts/world/lobby_draft.gd").new()
	draft.name = "WindowDraft"
	add_child(draft)
	draft.setup(self, pane)
	var kitchen := _target("KITCHEN DOOR", Vector3(-.47,1.02,-2.98), Vector3(.94,2.04,.16))
	kitchen.name = "KitchenDoor"
	kitchen.sfx_path = "res://assets/audio/sfx_flap_click.wav"
	kitchen.sfx_volume_db = -12
	kitchen.activated.connect(_try_kitchen)
	if not GameState.has_flag("ticket_punched"):
		staff_door = _target("STAFF DOOR", Vector3(4.2,1.03,.18), Vector3(.14,2.06,.86))
		staff_door.sfx_path = kitchen.sfx_path
		staff_door.sfx_volume_db = -15
		staff_door.whisper_text = "Locked."
	if not GameState.has_flag("lobby_window_closed"):
		window_target = _target("CLOSE WINDOW", Vector3(2.87,1.5,.63), Vector3(.62,1,.24))
		window_target.name = "CloseWindow"
		window_target.sfx_path = ""
		window_target.activated.connect(draft.close_window.bind(player,window_target), CONNECT_ONE_SHOT)
	_add_hatch_glass()
	$WindowLight.look_at(Vector3(2.6,1.1,-2.45))
	$ValleyLight.look_at(Vector3(1,1,-1.4))
	$DeskLight.look_at(Vector3(5.23,.85,-.69))
	var dust := GPUParticles3D.new()
	dust.position = Vector3(3,1.15,-1)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	dust.amount = 95
	dust.lifetime = 9
	dust.preprocess = 9
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(1.2,.9,1.3)
	drift.gravity = Vector3(.003,.004,0)
	drift.initial_velocity_min = .01
	drift.initial_velocity_max = .04
	dust.process_material = drift
	var mote := SphereMesh.new()
	mote.radius = .002
	mote.height = .004
	mote.radial_segments = 6
	mote.rings = 3
	dust.draw_pass_1 = mote
	add_child(dust)
	var press := preload("res://scripts/world/lobby_ticket_press.gd").new()
	press.name = "TicketValidation"
	add_child(press)
	$TapeOverlay/MinimalHUD.bind_player(player)
	player.note_close_sfx = "res://assets/audio/sfx_page_turn.wav"
	player.footstep_sfx = "res://assets/audio/sfx_wood_soft.wav"
	player.footstep_volume_db = -29
	var note := _target("READ NOTICE",Vector3(3.51,1.60,.67),Vector3(.34,.46,.12))
	note.is_note = true
	note.note_title = "STATION NOTICE"
	note.note_body = "STORM CLOSES 23:00\nLAST RIDE DOWN 22:40\nTOWER RELAY MANUAL ONLY"
	note.set_story_flag = "read_storm_notice"
	note.sfx_path = "res://assets/audio/sfx_page_turn.wav"
	_pickup($Lobby/Pickup_StationKey,"taken_station_key","TAKE STATION KEY",Vector3(.18,.24,.18))
	_pickup($Lobby/Pickup_RefugeFlashlight,"taken_flashlight","TAKE FLASHLIGHT",Vector3(.2,.2,.34))
	if GameState.has_flag("taken_flashlight"):
		player.equip_station_flashlight($Lobby/Pickup_RefugeFlashlight)
	if GameState.has_flag("woke_in_dorm") and not GameState.has_flag("taken_service_key"):
		var key := _target("TAKE SERVICE KEY",Vector3(3.88,1.055,-1.47),Vector3(.23,.15,.34))
		key.name = "ServiceKey"
		key.add_child(preload("res://scripts/world/service_key.gd").new())

func _start_lobby_audio() -> void:
	var hum := $Hum.stream.duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = roundi(hum.get_length() * hum.mix_rate)
	$Hum.stream = hum
	$Hum.play()
	var score := AudioManager.ALPINE_OPENING_SCORE
	var music := AudioStreamPlayer.new()
	music.name = "LobbyScore"
	var track := load(score).duplicate() as AudioStreamOggVorbis
	track.loop = true
	music.stream = track
	music.volume_db = -48
	add_child(music)
	music.play()
	score_fade = create_tween()
	score_fade.tween_property(music,"volume_db",-15.0,1.8)
	$Exit.activated.connect(_fade_score, CONNECT_ONE_SHOT)

func _fade_score() -> void:
	score_fade.kill()
	score_fade = create_tween()
	score_fade.tween_property($LobbyScore,"volume_db",-55.0,.48)

func _try_kitchen() -> void:
	if GameState.has_flag("kitchen_unlocked"):
		if ResourceLoader.exists(KITCHEN):
			_fade_score()
			GameState.transition_to_scene(KITCHEN,"from_lobby")
		else:
			GameState.request_whisper("The lock is open. The door sticks in its frame.")
		return
	if GameState.has_flag("taken_station_key"):
		GameState.set_flag("kitchen_unlocked")
		AudioManager.play_sfx("res://assets/audio/sfx_metal_creak.wav",-22,1.12,1.12)
		GameState.request_whisper("The station key turns in the lock.")
		return
	GameState.request_whisper("Locked.")
	var leaf := $Lobby/Kitchen_Leaf as Node3D
	var rattle := create_tween()
	rattle.tween_property(leaf,"rotation:y",-.012,.07)
	rattle.tween_property(leaf,"rotation:y",0.0,.09)
	rattle.tween_property(leaf,"rotation:y",-.006,.06)
	rattle.tween_property(leaf,"rotation:y",0.0,.08)

func _target(label: String, center: Vector3, size: Vector3) -> Interactable:
	var area := Interactable.new()
	area.prompt_label = label
	area.position = center
	area.collision_layer = 2
	area.collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	area.add_child(hit)
	add_child(area)
	return area

func _pickup(prop: MeshInstance3D, flag: String, label: String, size: Vector3) -> void:
	prop.visible = not GameState.has_flag(flag)
	if not prop.visible:
		return
	var item := _target(label,prop.to_global(prop.get_aabb().get_center()),size)
	item.collision_layer = 0
	item.sfx_path = "res://assets/audio/sfx_flap_click.wav"
	item.sfx_volume_db = -10
	item.set_story_flag = flag
	office_items.append(item)
	item.activated.connect(func():
		prop.hide()
		office_items.erase(item)
		item.collision_layer = 0
		item.queue_free()
		if flag == "taken_flashlight":
			$Player.equip_station_flashlight(prop)
			narrator.cue(7, 5.0)
			if not GameState.flashlight_on:
				GameState.toggle_flashlight()
		else:
			GameState.request_whisper("Station key collected.")
	, CONNECT_ONE_SHOT)

func _physics_process(_delta: float) -> void:
	# The interaction ray ignores walls. Require entry through the staff door.
	var inside: bool = GameState.has_flag("ticket_punched") and $Player.position.x > 4.2
	if is_instance_valid(staff_door):
		if GameState.has_flag("ticket_punched"):
			staff_door.queue_free()
			staff_door = null
		else:
			# Only the gate side of the open doorway can reach the handle.
			staff_door.collision_layer = 2 if $Player.position.z > -.4 and not $Player.controls_locked else 0
	if is_instance_valid(window_target):
		window_target.collision_layer = 2 if not inside and not $Player.controls_locked else 0
	for item in office_items:
		item.collision_layer = 2 if inside else 0


func _add_hatch_glass() -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(.52,.58,.63,.24)
	glass.roughness = .33
	glass.metallic = .04
	glass.metallic_specular = .19
	glass.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Frost_BC.png")
	for z in [-1.824,-1.206]:
		var panel := MeshInstance3D.new()
		var pane := QuadMesh.new()
		pane.size = Vector2(.555,.925)
		panel.mesh = pane
		panel.rotation.y = -PI/2
		panel.position = Vector3(4.185,1.495,z)
		panel.material_override = glass
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)





