extends Node3D
## Lounge (alp1) room controller: surfaces, hearth fire, arrival view, kitchen door, beacon-controlled dorm gate,
## and the radio. Tune the needle to the pencil tick and hold it there to receive the relay broadcast.

const CHANNELS := [Vector4(1,0,0,0), Vector4(0,1,0,0), Vector4(0,0,1,0),
	Vector4(0,0,0,1), Vector4(0.33333,0.33333,0.33333,0)]
# Blender Entry camera: eye (-0.12,0.48,1.56), aim (2.21,4.84,1.068), 63 degrees vertical.
const ENTRY_YAW := -28.1
const ENTRY_PITCH := -5.7
const ENTRY_FOV := 63.0
const FIRE_BASE := Vector3(0.94, 0.25, -5.37)

# Radio. The scale insert spans Godot x 4.018..4.198; tuning position t runs 0..1 across it.
const SCALE_LEFT := 4.018
const SCALE_SPAN := 0.18
const T_MIN := 0.07
const T_MAX := 0.93
const T_START := 0.27
const BAND_CENTRE := 0.58  # the worn pencil tick, just right of centre
const BAND := 0.035
const LOCK_SECONDS := 0.6
const KEY_RATE := 0.22  # t per second on keys or stick
const MOUSE_RATE := 0.0011  # t per pixel of horizontal mouse motion
const DIAL_EYE := Vector3(4.108, 1.20, -4.98)
const DIAL_TARGET := Vector3(4.108, 1.139, -5.34)
const DIAL_FOV := 30.0
const BROADCAST := ["Refuge station, come in.", "The tower beacon's dark.",
	"Relay's on manual.", "Someone has to go up there."]
const BROADCAST_VOICE := "res://assets/audio/voice_lounge_broadcast.mp3"
const LINE_SECONDS := 2.4
# Line starts in voice_lounge_broadcast.mp3 (7.76 s), from its pauses.
const VOICE_CUES := [0.1, 2.2, 4.1, 5.75]
const STATIC_PATH := "res://assets/audio/sfx_lounge_radio_static.ogg"
const CARRIER_PATH := "res://assets/audio/amb_lounge_radio_carrier.ogg"
const KITCHEN := "res://scenes/alpine_kitchen.tscn"

@onready var player: PlayerController = $Player
@onready var fire_light: OmniLight3D = $FireLight
var _fire_energy := 0.0
var _flicker := FastNoiseLite.new()

var tuning := false
var broadcasting := false
var tuning_t := T_START
var _moved := false
var _hold := 0.0
var _needle: Node3D
var _needle_rest := Vector3.ZERO
var _knob: Node3D
var _knob_rest := Vector3.ZERO
var _dial: BaseMaterial3D
var _saved_camera := Transform3D.IDENTITY
var _saved_fov := ENTRY_FOV
var _camera_tween: Tween
var _broadcast_tween: Tween

func _ready() -> void:
	var returning := GameState.consume_pending_spawn_id() == "from_dorm"
	$TapeOverlay/CamcorderOSD.show_station_time("19:00")
	var arrival := $Room.find_child("From_Kitchen", true, false) as Node3D
	player.global_position = arrival.global_position
	player.set_look_angles(deg_to_rad(ENTRY_YAW), deg_to_rad(ENTRY_PITCH))
	if returning:
		player.global_position = Vector3(4.72,.03,-3.9)
		player.set_look_angles(1.75,-.13)
	player.get_camera().fov = ENTRY_FOV
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.light_color = Color(.35,.34,.31)
		beam.spot_range = 5.5
		player.set_hand_fill(Color(1,.89,.73), .41)
	$DormLight.look_at(Vector3(6.3, 0.6, -4.0))
	$HearthWash.look_at(Vector3(2.1, 0.75, -2.9))
	_restore_surfaces()
	_build_fire()
	_fire_energy = fire_light.light_energy
	_flicker.frequency = 0.9
	$TapeOverlay/MinimalHUD.bind_player(player)
	# Solid proxies stop the interaction ray, as in the kitchen.
	var ray := player.get_node("Head/Camera3D/InteractRay") as RayCast3D
	ray.add_exception(player)
	ray.collide_with_bodies = true
	ray.collision_mask = 3
	_setup_radio()
	_start_loop($Hum, true)
	_start_loop($Hearth, false)
	if GameState.has_flag("beacon_restarted"):
		_after_repair()

func _start_loop(node: Node, wav: bool) -> void:
	if wav:
		var hum := node.stream.duplicate() as AudioStreamWAV
		hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
		hum.loop_end = roundi(hum.get_length() * hum.mix_rate)
		node.stream = hum
	else:
		var ogg := node.stream.duplicate() as AudioStreamOggVorbis
		ogg.loop = true
		node.stream = ogg
	node.play()

# ---- Radio ---------------------------------------------------------------------------------------

func _setup_radio() -> void:
	_needle = $Room.find_child("Tuning_needle", true, false) as Node3D
	_knob = $Room.find_child("Tuning_knob", true, false) as Node3D
	_needle_rest = _needle.position
	_knob_rest = _knob.rotation
	for part: MeshInstance3D in [$Room.find_child("Valve_radio", true, false)]:
		for i in part.mesh.get_surface_count():
			var mat := part.get_surface_override_material(i)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).emission_enabled:
				_dial = mat
	# A worn graphite pencil tick on the dial glass marks the relay frequency.
	var tick := MeshInstance3D.new()
	tick.name = "PencilTick"
	var bar := BoxMesh.new()
	bar.size = Vector3(0.0018, 0.024, 0.0006)
	var graphite := StandardMaterial3D.new()
	graphite.albedo_color = Color(0.36, 0.17, 0.12)
	graphite.roughness = 0.9
	bar.material = graphite
	tick.mesh = bar
	tick.position = Vector3(SCALE_LEFT + BAND_CENTRE * SCALE_SPAN, 1.162, -5.3416)
	tick.rotation.z = 0.12
	tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tick)
	# Only the tuning position persists; arriving never replays the broadcast.
	tuning_t = float(GameState.flags.get("lounge_radio_tuning", T_START))
	_place_needle()
	$Radio.activated.connect(_begin_tuning)
	for slot: Array in [[$RadioStatic, STATIC_PATH], [$RadioCarrier, CARRIER_PATH]]:
		if ResourceLoader.exists(slot[1]):
			var stream := (load(slot[1]) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
			stream.loop = true
			slot[0].stream = stream

func _place_needle() -> void:
	# The needle mesh pivots at its lower corner; its centre sat at t = T_START when built.
	_needle.position.x = _needle_rest.x + (tuning_t - T_START) * SCALE_SPAN
	_knob.rotation.z = _knob_rest.z - (tuning_t - T_START) * TAU * 1.4

func clarity() -> float:
	return 1.0 - smoothstep(BAND, BAND * 4.0, absf(tuning_t - BAND_CENTRE))

func _begin_tuning() -> void:
	if tuning or GameState.is_transitioning or GameState.has_flag("beacon_restarted"):
		return
	tuning = true
	_moved = false
	_hold = 0.0
	player.controls_locked = true
	var camera := player.get_camera()
	_saved_camera = camera.transform
	_saved_fov = camera.fov
	var view := Transform3D(Basis.looking_at(DIAL_TARGET - DIAL_EYE), DIAL_EYE)
	_kill(_camera_tween)
	_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_property(camera, "global_transform", view, 0.45)
	_camera_tween.parallel().tween_property(camera, "fov", DIAL_FOV, 0.45)
	for node: AudioStreamPlayer3D in [$RadioStatic, $RadioCarrier]:
		if node.stream:
			node.play()
	AudioManager.play_sfx("res://assets/audio/sfx_flap_click.wav", -16.0, 0.8, 0.86)

func _end_tuning(ease_back: bool) -> void:
	if not tuning:
		return
	tuning = false
	_stop_broadcast()
	GameState.flags["lounge_radio_tuning"] = tuning_t
	var camera := player.get_camera()
	_kill(_camera_tween)
	if ease_back:
		_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_property(camera, "transform", _saved_camera, 0.4)
		_camera_tween.parallel().tween_property(camera, "fov", _saved_fov, 0.4)
		_camera_tween.tween_callback(func() -> void: player.controls_locked = false)
	else:
		# Cancel restores the player's view at once.
		camera.transform = _saved_camera
		camera.fov = _saved_fov
		player.controls_locked = false
	$RadioStatic.stop()
	$RadioCarrier.stop()
	_feedback(0.0)

func _unhandled_input(event: InputEvent) -> void:
	if not tuning:
		return
	if event.is_action_pressed("cancel_ui"):
		_end_tuning(false)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and not broadcasting:
		_turn((event as InputEventMouseMotion).relative.x * MOUSE_RATE)
		get_viewport().set_input_as_handled()

func _turn(amount: float) -> void:
	if is_zero_approx(amount):
		return
	var before := tuning_t
	tuning_t = clampf(tuning_t + amount, T_MIN, T_MAX)
	if not is_equal_approx(before, tuning_t):
		_moved = true
		_place_needle()

func _tune_step(delta: float) -> void:
	if broadcasting:
		return
	var axis := Input.get_axis("move_left", "move_right") + Input.get_axis("look_left", "look_right")
	_turn(clampf(axis, -1.0, 1.0) * KEY_RATE * delta)
	var c := clarity()
	_feedback(c)
	# Only a deliberate turn into the band locks; resting there on entry never replays it.
	if _moved and absf(tuning_t - BAND_CENTRE) < BAND:
		_hold += delta
		if _hold >= LOCK_SECONDS:
			_lock()
	else:
		_hold = 0.0

func _feedback(c: float) -> void:
	# Steady lamp and dial brightening work with the sound muted.
	$Tuner.light_energy = lerpf(0.18, 0.31, c) if tuning else 0.18
	if _dial:
		_dial.emission_energy_multiplier = lerpf(1.25, 1.5, c) if tuning else 1.25
	$RadioStatic.volume_db = lerpf(-16.0, -42.0, c)
	$RadioCarrier.volume_db = lerpf(-44.0, -22.0, c)

func _lock() -> void:
	broadcasting = true
	tuning_t = BAND_CENTRE
	_place_needle()
	_feedback(1.0)
	$RadioStatic.volume_db = -46.0
	# Each subtitle starts with its spoken line; without the voice, lines run at LINE_SECONDS each.
	var cues: Array = []
	for i in BROADCAST.size():
		cues.append(i * LINE_SECONDS)
	var end := LINE_SECONDS * BROADCAST.size()
	if ResourceLoader.exists(BROADCAST_VOICE):
		$RadioVoice.stream = load(BROADCAST_VOICE)
		$RadioVoice.play()
		cues = VOICE_CUES
		end = $RadioVoice.stream.get_length() + 0.4
	_kill(_broadcast_tween)
	_broadcast_tween = create_tween()
	var clock := 0.0
	for i in BROADCAST.size():
		var next: float = cues[i + 1] if i + 1 < cues.size() else end
		_broadcast_tween.tween_interval(cues[i] - clock)
		_broadcast_tween.tween_callback(GameState.request_whisper.bind(BROADCAST[i], next - cues[i] - 0.05))
		clock = cues[i]
	_broadcast_tween.tween_interval(end - clock)
	_broadcast_tween.tween_callback(_broadcast_finished)

func _broadcast_finished() -> void:
	broadcasting = false
	GameState.set_flag("heard_beacon_broadcast")
	_end_tuning(true)

func _stop_broadcast() -> void:
	# A cancelled broadcast sets nothing and can be tuned in again.
	_kill(_broadcast_tween)
	if broadcasting:
		GameState.request_whisper("", 0.05)
	broadcasting = false
	$RadioVoice.stop()

func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()

func _process(delta: float) -> void:
	# Slow, small fluctuations: about +-7% on the hearth light.
	var t := Time.get_ticks_msec() / 1000.0
	fire_light.light_energy = _fire_energy * (1.0 + 0.07 * _flicker.get_noise_1d(t * 2.2))
	if tuning:
		_tune_step(delta)
	elif gate and not GameState.is_transitioning:
		_check_gate()

func _exit_tree() -> void:
	AudioManager.stop_sfx(player.footstep_sfx)
	if tuning:
		GameState.flags["lounge_radio_tuning"] = tuning_t

func _build_fire() -> void:
	($Room.find_child("Flame_study", true, false) as Node3D).hide()
	var embers := $Room.find_child("Ember_bed", true, false) as MeshInstance3D
	var ember_mat := ShaderMaterial.new()
	ember_mat.shader = preload("res://shaders/hearth_embers.gdshader")
	ember_mat.set_shader_parameter("glow_strength", 0.8)
	embers.material_override = ember_mat
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Several smaller tongues over the crossed logs, each with its own speed so they never pulse together.
	var tongues := [
		[Vector3(-0.20, 0.0, 0.04), Vector2(0.34, 0.50), 0.3, 1.7],
		[Vector3(-0.06, 0.0, -0.03), Vector2(0.42, 0.70), 1.4, 2.1],
		[Vector3(0.08, 0.0, 0.05), Vector2(0.38, 0.62), 2.3, 1.9],
		[Vector3(0.21, 0.0, -0.02), Vector2(0.30, 0.46), 0.9, 2.4],
		[Vector3(0.0, 0.0, 0.10), Vector2(0.50, 0.40), 0.0, 1.5],
	]
	for i in tongues.size():
		var spec: Array = tongues[i]
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://shaders/layered_fire.gdshader")
		flame.set_shader_parameter("speed", spec[3])
		flame.set_shader_parameter("intensity", 1.0)
		var quad := QuadMesh.new()
		quad.size = spec[1]
		for k in 2:
			var sheet := MeshInstance3D.new()
			sheet.name = "Flame_%d_%d" % [i, k]
			sheet.mesh = quad
			sheet.material_override = flame
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			sheet.position = FIRE_BASE + spec[0] + Vector3(0, (spec[1] as Vector2).y * 0.5 + 0.02, 0)
			sheet.rotation.y = spec[2] + k * PI / 2.0
			$Fire.add_child(sheet)

func _restore_surfaces() -> void:
	var materials := {}
	for part: MeshInstance3D in $Room.find_children("*","MeshInstance3D",true,false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		var floorboards := part.name == &"SM_Lounge_Floor"
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if not source:
				continue
			if floorboards:
				part.set_surface_override_material(i, _surface(source, true))
				continue
			if not materials.has(source):
				materials[source] = _surface(source, false)
			part.set_surface_override_material(i, materials[source])

func _surface(source: BaseMaterial3D, wet: bool) -> Material:
	if "Scale_" in source.resource_name:
		# The tuning scale glows a small steady amber through its own print.
		var dial := source.duplicate() as BaseMaterial3D
		dial.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		dial.emission_enabled = true
		dial.emission = Color(1, .62, .26)
		dial.emission_texture = source.albedo_texture
		dial.emission_energy_multiplier = 1.25
		dial.ao_light_affect = 0.66
		return dial
	if not source.albedo_texture or not source.normal_texture or not source.roughness_texture:
		var solid := source.duplicate() as BaseMaterial3D
		solid.vertex_color_use_as_albedo = false
		solid.ao_light_affect = 0.66
		return solid
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/station_surface.gdshader")
	mat.set_shader_parameter("albedo_map", source.albedo_texture)
	mat.set_shader_parameter("albedo_tint", source.albedo_color)
	mat.set_shader_parameter("roughness_map", source.roughness_texture)
	mat.set_shader_parameter("roughness_weights", CHANNELS[source.roughness_texture_channel])
	mat.set_shader_parameter("metallic_factor", source.metallic)
	mat.set_shader_parameter("normal_map", source.normal_texture)
	# Relief at half strength: full-strength stone read lumpy and the boards rippled in Godot.
	mat.set_shader_parameter("normal_depth", source.normal_scale * (0.35 if wet else 0.5))
	mat.set_shader_parameter("painted_wetness", wet)
	mat.set_shader_parameter("occlusion_map", source.ao_texture)
	mat.set_shader_parameter("baked_occlusion", source.ao_texture != null)
	return mat


const DORM := "res://scenes/alpine_dorm.tscn"
var gate: Node3D
var swinging := false
var hinge_sound: AudioStreamPlayer3D

func _after_repair() -> void:
	gate = $Room.find_child("SM_Lounge_DormGate",true,false)
	var opened := GameState.has_flag("dorm_gate_open")
	# Leave the full 1.49 m swept arc free of the preview bunk.
	var recess := $Room.find_child("SM_Lounge_DormReturn",true,false) as Node3D
	recess.global_position.x = 5.35 + (recess.global_position.x-5.35)*1.78
	recess.scale.x *= 1.78
	for item in ["Bunk_return","Blanket_0","Blanket_1"]:
		var part := $Room.find_child(item,true,false) as Node3D
		part.global_position.x += 1.38
	gate.rotation.y = deg_to_rad(90 if opened else 24)
	$DormGate.whisper_text = ""
	$DormGate.sfx_path = ""
	$DormGate.activated.connect(_open_gate)
	$DormGate.position.y = .76
	$DormGate/Hit.shape = $DormGate/Hit.shape.duplicate()
	$DormGate/Hit.shape.size.y = 1.48
	$Radio.collision_layer = 0
	$RadioStatic.position = $Radio.position
	_fire_energy *= .44
	fire_light.light_energy = _fire_energy
	$HearthWash.light_energy *= .42
	$Hearth.volume_db -= 6.
	for flame in $Fire.get_children():
		flame.scale.y = .55
		flame.position.y = FIRE_BASE.y + (flame.position.y-FIRE_BASE.y)*.55
	$DormLight.position = Vector3(5.53,1.14,-3.51)
	$DormLight.look_at(Vector3(4.38,.04,-3.45))
	$DormLight.light_energy = 13.
	$DormLight.light_color = Color(.46,.71,1.)
	$DormLight.spot_attenuation = .56
	$DormLight.spot_angle = 29.
	$DormLight.light_size = .08
	$DormLight.light_specular = .08
	$DormFill.position = Vector3(6.45,1.53,-3.92)
	$DormFill.light_energy = 1.8
	hinge_sound = AudioStreamPlayer3D.new()
	hinge_sound.name = "Hinge"
	add_child(hinge_sound)
	hinge_sound.global_position = gate.global_position + Vector3.UP*.61
	hinge_sound.unit_size = 3.2
	hinge_sound.max_distance = 11.
	if opened:
		_clear_gate()
	$RadioStatic.stream = preload("res://assets/audio/sfx_dorm_radio.ogg")
	$RadioStatic.volume_db = -15.
	$RadioStatic.unit_size = 1.75
	if GameState.has_flag("woke_in_dorm"):
		$DormLight.light_energy = 4.
		$DormLight.light_color = Color(.81,.87,1.)
		$RadioStatic.stop()
	else:
		_radio_burst()
	GameState.save_dorm_checkpoint("lounge")
	if not GameState.has_flag("heard_dorm_hinge"):
		get_tree().create_timer(1.48,false).timeout.connect(_first_creak)

func _radio_burst() -> void:
	if not tuning:
		$RadioStatic.play()
	get_tree().create_timer(randf_range(9.,19.),false).timeout.connect(_radio_burst)

func _first_creak() -> void:
	if GameState.has_flag("heard_dorm_hinge"):
		return
	GameState.set_flag("heard_dorm_hinge")
	hinge_sound.stream = preload("res://assets/audio/sfx_metal_creak.wav")
	hinge_sound.volume_db = -13.
	hinge_sound.play()
	GameState.save_dorm_checkpoint("lounge")

func _notice_gate() -> void:
	if not GameState.has_flag("heard_dorm_gate"):
		GameState.refuge_line("heard_dorm_gate",11,"I thought that was locked…",3.1)
		GameState.save_dorm_checkpoint("lounge")

func _check_gate() -> void:
	var pos := player.global_position
	if not GameState.has_flag("heard_dorm_gate"):
		var camera := player.get_camera()
		var delta: Vector3 = $DormGate.global_position - camera.global_position
		if delta.length() < 2.35 or -camera.global_basis.z.dot(delta.normalized()) > .965:
			_notice_gate()
	if GameState.has_flag("dorm_gate_open") and pos.x > 5.34 and absf(pos.z+3.9)<.76:
		create_tween().tween_property($Hearth,"volume_db",-42.,.55)
		GameState.transition_to_scene(DORM,"from_lounge",.58,.8)

func _open_gate() -> void:
	if swinging or GameState.has_flag("dorm_gate_open") or GameState.is_transitioning:
		return
	swinging = true
	_notice_gate()
	_first_creak()
	hinge_sound.stream = preload("res://assets/audio/sfx_metal_door.wav")
	hinge_sound.volume_db = -15.
	hinge_sound.play()
	var swing := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(gate,"rotation:y",PI/2,.84)
	await swing.finished
	GameState.set_flag("dorm_gate_open")
	swinging = false
	_clear_gate()
	GameState.save_dorm_checkpoint("lounge")

func _clear_gate() -> void:
	$DormGate.collision_layer = 0
	var seal := $Room.find_child("DormSeal*",true,false) as StaticBody3D
	# Keep a backstop beyond the trigger while the fade covers the partial bunk.
	seal.position.x += .44






