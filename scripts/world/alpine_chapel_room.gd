extends Node3D
## Chapel (alpš8) room controller: surfaces, candle and moon lights, terrace snowfall, arrival from the trail,
## the caretaker's ledger, the tower key, the bell beat with the storm turning early, and the fog-line exit.

const CHANNELS := [Vector4(1,0,0,0), Vector4(0,1,0,0), Vector4(0,0,1,0),
	Vector4(0,0,0,1), Vector4(0.33333,0.33333,0.33333,0)]
# Blender Arrival camera on From_Trail, looking at the open doors; 63 degrees vertical as in the lounge.
const ARRIVAL_YAW := -2.75
const ARRIVAL_PITCH := 6.0
const VIEW_FOV := 63.0
# The porch starts at the tower's outer face (Blender y -2.7, Godot z 2.7).
const PORCH_Z := 2.7
const STEP_SNOW := "res://assets/audio/sfx_step_snow.wav"
const STEP_STONE := "res://assets/audio/sfx_chapel_step_stone.ogg"
const STEP_WOOD := "res://assets/audio/sfx_wood_soft.wav"
const TRAIL := "res://scenes/alpine_storm_path.tscn"
# Meshes whose own light sits inside them: they must not shadow it.
const NO_SHADOW := [&"Candles_altar_L", &"Candles_altar_R", &"Candles_stand", &"Lantern", &"Lancet_glass"]
const LEDGER_TITLE := "CARETAKER'S LEDGER"
const LEDGER_BODY := "JAN 22 — Relay on manual since the 20th. Beacon checked 21:00.\nJAN 23 — Beacon dark at 18:50. Storm early.\nTower key stays here with the book.\nIf you hear the bell, don't wait for me."
# Seconds after the ledger closes.
const BELL_AT := .42
const STORM_SECONDS := 7.0
const VOICE_DELAY := 1.65
# Headstock of the bell in the belfry (Blender 0, -1.7, 8.42).
const HEADSTOCK := Vector3(0, 8.42, 1.7)
const MOON_CALM := 26.0
const MOON_STORM := 8.0

@onready var player: PlayerController = $Player
var _flicker := FastNoiseLite.new()
var _flames: Array[OmniLight3D] = []
var _base_energy: Array[float] = []
var _snow: GPUParticles3D
var _dust: GPUParticles3D
var _wind_time := 0.0
## 0 before the bell, 1 once the storm has come early.
var storm := 0.0
var pane := ShaderMaterial.new()
var _bars: Array[ColorRect] = []
var _beat: Tween
var _storm_tween: Tween
var _bell_pivot: Node3D
var _rope: Node3D
var _narrator: AudioStreamPlayer
var key_pickup: Interactable
var ledger: Interactable

func _ready() -> void:
	GameState.consume_pending_spawn_id()
	$TapeOverlay/CamcorderOSD.show_station_time("19:03")
	var arrival := $Room.find_child("From_Trail", true, false) as Node3D
	player.global_position = arrival.global_position
	player.set_look_angles(deg_to_rad(ARRIVAL_YAW), deg_to_rad(ARRIVAL_PITCH))
	player.get_camera().fov = VIEW_FOV
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.light_color = Color(.35,.34,.31)
		beam.spot_range = 5.5
		player.set_hand_fill(Color(1,.89,.73), .41)
	$LancetMoon.look_at(Vector3(0.2, 0.3, -3.2))
	$DoorSpill.look_at(Vector3(-0.5, 0.0, 8.5))
	$Moon.look_at_from_position(Vector3.ZERO, Vector3(0.37, -0.78, -0.84))
	$Sanctuary.look_at(Vector3(0,2.91,-9.18))
	for old in ["Corpus","Cross","Spruce_0","Spruce_1"]:
		$Room.find_child(old, true, false).hide()
	_restore_surfaces()
	_window_dust()
	_hang_lamps()
	_dress_entrance()
	_dress_chancel()
	for light: OmniLight3D in [$Votives, $PorchLamp, $AisleLamp, $AltarLight, $CandelabraLight, $LanternLight]:
		_flames.append(light)
		_base_energy.append(light.light_energy)
	_flicker.frequency = 0.8
	_add_snow()
	$TapeOverlay/MinimalHUD.bind_player(player)
	var ray := player.get_node("Head/Camera3D/InteractRay") as RayCast3D
	ray.add_exception(player)
	ray.collide_with_bodies = true
	ray.collision_mask = 3
	_narrator = preload("res://scripts/world/alpine_narrator.gd").new()
	_narrator.name = "Narrator"
	add_child(_narrator)
	_narrator.call("soften_during_speech", $Wind)
	_setup_bell()
	_setup_lectern()
	_extend_slope()
	_setup_exit()
	for node: Node in [$Wind, $RoomTone, $LancetWind]:
		_loop(node)
	var candles := ($CandleHiss.stream as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	candles.loop = true
	$CandleHiss.stream = candles
	$CandleHiss.play()
	# Coming back after the bell: the key is gone and the storm has already turned.
	if GameState.has_flag("heard_chapel_bell"):
		_set_storm(1.0)
	_update_audio()

func _loop(node: Node) -> void:
	var wav := (node.get("stream") as AudioStreamWAV).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	node.set("stream", wav)
	node.call("play")

# ---- Lectern: ledger and tower key ----------------------------------------------------------------

func _hotspot(label: String, marker: String, size: Vector3, offset: Vector3) -> Interactable:
	var spot := Interactable.new()
	spot.name = label
	spot.collision_layer = 2
	spot.collision_mask = 0
	spot.sfx_path = ""
	add_child(spot)
	var aim := $Room.find_child(marker, true, false) as Node3D
	spot.global_position = aim.global_position + offset
	# The lectern desk slopes 0.38 rad toward the entrance.
	spot.rotation.x = 0.38
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	spot.add_child(hit)
	return spot

func _setup_lectern() -> void:
	# The whole page belongs to the key until it is collected.
	ledger = _hotspot("Ledger", "LedgerAim", Vector3(0.5, 0.05, 0.34), Vector3(0, 0.045, 0))
	ledger.is_note = true
	ledger.note_title = LEDGER_TITLE
	ledger.note_body = LEDGER_BODY
	ledger.set_story_flag = "read_chapel_ledger"
	ledger.sfx_path = "res://assets/audio/sfx_page_turn.wav"
	ledger.sfx_volume_db = -12.0
	ledger.activated.connect($TapeOverlay/MinimalHUD.set_note_handwriting)
	GameState.note_state_changed.connect(_ledger_state_changed)
	var key_mesh := $Room.find_child("Pickup_TowerKey", true, false) as Node3D
	if GameState.has_flag("taken_tower_key"):
		key_mesh.hide()
		_clear_key_shadow()
		return
	ledger.collision_layer = 0
	key_pickup = _hotspot("TowerKey", "LedgerAim", Vector3(.52, .11, .36), Vector3(0, .068, 0))
	key_pickup.sfx_path = "res://assets/audio/sfx_chapel_key.ogg"
	key_pickup.sfx_volume_db = -10.0
	key_pickup.set_story_flag = "taken_tower_key"
	key_pickup.activated.connect(_take_key.bind(key_mesh), CONNECT_ONE_SHOT)

func _clear_key_shadow() -> void:
	# The key's contact shadow is baked into the ledger's UV2 AO; without the key it would leave a dark
	# key-shaped print on the page, so the open book drops its baked occlusion once the key is gone.
	var book := $Room.find_child("Ledger", true, false) as MeshInstance3D
	for i in book.mesh.get_surface_count():
		var mat := book.get_surface_override_material(i) as ShaderMaterial
		if mat:
			var clean := mat.duplicate() as ShaderMaterial
			clean.set_shader_parameter("baked_occlusion", false)
			book.set_surface_override_material(i, clean)

func _take_key(key_mesh: Node3D) -> void:
	key_mesh.hide()
	_clear_key_shadow()
	key_pickup.queue_free()
	ledger.collision_layer = 2
	key_pickup = null

var _reading_ledger := false

func _ledger_state_changed(open: bool, title: String, _body: String) -> void:
	if open:
		_reading_ledger = title == LEDGER_TITLE
	elif _reading_ledger:
		_reading_ledger = false
		if not GameState.is_transitioning and not GameState.has_flag("heard_chapel_bell"):
			_bell_beat()

# ---- The bell beat ---------------------------------------------------------------------------------

func _setup_bell() -> void:
	_bell_pivot = Node3D.new()
	_bell_pivot.name = "BellPivot"
	add_child(_bell_pivot)
	_bell_pivot.global_position = HEADSTOCK
	($Room.find_child("Bell", true, false) as Node3D).reparent(_bell_pivot, true)
	_rope = $Room.find_child("Bell_rope", true, false) as Node3D

func _bell_beat() -> void:
	# Behind the player the rope lifts once on its own, the bell tolls a single time overhead,
	# the doors answer close and heavy, and the storm comes early. Nothing blocks the way out.
	if _beat != null and _beat.is_valid():
		_beat.kill()
	_beat = create_tween()
	_beat.tween_interval(BELL_AT)
	_beat.tween_callback(_toll)
	_beat.tween_property(_rope, "position:y", _rope.position.y + 0.22, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_beat.parallel().tween_property(_bell_pivot, "rotation:x", 0.32, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_beat.tween_callback($Door.play)
	_beat.tween_property(_rope, "position:y", _rope.position.y, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_beat.parallel().tween_property(_bell_pivot, "rotation:x", -0.18, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_beat.tween_property(_bell_pivot, "rotation:x", 0.08, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_beat.tween_property(_bell_pivot, "rotation:x", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look_to_porch()

func _letterbox(amount: float) -> void:
	_bars[0].anchor_bottom = amount
	_bars[1].anchor_top = 1.0 - amount

func _threshold_glow(amount: float) -> void:
	$ThresholdLight.light_energy = 14.0 * amount * amount
	$ThresholdMist.material.density = .31 * amount * amount

func _look_to_porch() -> void:
	player.controls_locked = true
	var camera := player.get_camera()
	var overlay := CanvasLayer.new()
	overlay.name = "Letterbox"
	overlay.layer = 8
	add_child(overlay)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(bar)
		bar.anchor_right = 1.0
		bar.anchor_bottom = i
		_bars.append(bar)
	_letterbox(0.0)
	$ThresholdLight.look_at(Vector3(-.25, .15, -3.2))
	$ThresholdLight.show()
	$ThresholdMist.show()
	var start := Vector2(player.rotation.y, player.get_node("Head").rotation.x)
	var direction := camera.global_position.direction_to(Vector3(0, 1.43, 1.4))
	var finish := Vector2(atan2(-direction.x, -direction.z), asin(direction.y))
	# Turn right across the aisle, never back around the lectern wall.
	finish.x = start.x - fposmod(start.x - finish.x, TAU)
	var shot := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shot.set_parallel()
	shot.tween_property($TapeOverlay/CamcorderOSD, "modulate:a", 0.0, .22)
	shot.tween_method(_letterbox, 0.0, .095, .55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_method(_threshold_glow, 0.0, 1.0, 2.1).set_delay(.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_method(_turn_to_porch.bind(start, finish), 0.0, 1.0, 1.93).set_delay(BELL_AT)
	shot.tween_property(camera, "fov", VIEW_FOV - 10.0, 3.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_narrator.call("cue", 9, VOICE_DELAY, true)
	await shot.finished
	if _narrator.playing:
		await _narrator.finished
	var settle := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	settle.tween_method(_threshold_glow, 1.0, 0.0, 1.45)
	settle.tween_property(camera, "fov", VIEW_FOV, 1.25)
	settle.tween_property($TapeOverlay/CamcorderOSD, "modulate:a", 1.0, .23).set_delay(1.2)
	settle.tween_method(_letterbox, .095, 0.0, .8).set_delay(.55)
	await settle.finished
	$ThresholdLight.hide()
	$ThresholdMist.hide()
	overlay.queue_free()
	_bars.clear()
	player.controls_locked = false

func _turn_to_porch(t: float, start: Vector2, finish: Vector2) -> void:
	var yaw := lerpf(start.x, finish.x, smoothstep(.045, 1.0, t))
	var pitch := lerpf(start.y, finish.y, smoothstep(0.0, .68, t))
	player.set_look_angles(yaw, pitch + .035 * sin(PI * t))

func _toll() -> void:
	GameState.set_flag("heard_chapel_bell")
	$Bell.play()
	# The storm turns from the toll onward.
	_storm_tween = create_tween()
	_storm_tween.tween_method(_set_storm, 0.0, 1.0, STORM_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _set_storm(value: float) -> void:
	storm = value
	_dust.amount_ratio = lerpf(1.0, .28, value)
	pane.set_shader_parameter("daylight", lerpf(1.0, .34, value))
	# The cold shaft thins as the cloud closes over the moon.
	$LancetMoon.light_energy = lerpf(MOON_CALM, MOON_STORM, value)
	$Moon.light_energy = lerpf(0.72, 0.44, value)
	$WindowBounce.light_energy = lerpf(0.68, 0.29, value)
	var motion := _snow.process_material as ParticleProcessMaterial
	motion.emission_box_extents.y = lerpf(.3, 5.7, value)
	motion.direction = Vector3(0.25, -1, 0.08).lerp(Vector3(1.0, -0.45, 0.3), value)
	motion.initial_velocity_min = lerpf(0.7, 2.6, value)
	motion.initial_velocity_max = lerpf(1.2, 4.2, value)
	motion.turbulence_noise_strength = lerpf(0.4, 1.4, value)

# ---- Leaving: the fog line returns to the trail --------------------------------------------------

func _setup_exit() -> void:
	var cue := $Room.find_child("Chapel_Exit_Cue", true, false) as Node3D
	var gate := Area3D.new()
	gate.name = "FogLineExit"
	gate.collision_layer = 0
	gate.collision_mask = 1
	add_child(gate)
	gate.global_position = cue.global_position + Vector3.UP
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(7.0, 3.2, 0.8)
	hit.shape = box
	gate.add_child(hit)
	gate.body_entered.connect(_on_exit_entered)

func _on_exit_entered(body: Node3D) -> void:
	if body == player and not GameState.is_transitioning:
		GameState.transition_to_scene(TRAIL, "from_chapel", 0.85, 0.8)

func _exit_tree() -> void:
	AudioManager.stop_sfx(player.footstep_sfx)

func _add_snow() -> void:
	# Light snowfall over the terrace only; it never reaches the porch.
	_snow = GPUParticles3D.new()
	_snow.name = "Snowfall"
	_snow.position = Vector3(0, 6.5, 9.2)
	_snow.amount = 7200
	_snow.amount_ratio = .34
	_snow.lifetime = 7.0
	_snow.preprocess = 7.0
	_snow.fixed_fps = 60
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_snow.visibility_aabb = AABB(Vector3(-10, -10, -9), Vector3(20, 14, 18))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(8, 0.3, 6.3)
	motion.direction = Vector3(0.25, -1, 0.08)
	motion.spread = 12
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = 0.7
	motion.initial_velocity_max = 1.2
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.4
	motion.turbulence_noise_scale = 3.0
	motion.scale_min = 0.6
	motion.scale_max = 1.4
	_snow.process_material = motion
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * .018
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/chapel_snowfall.gdshader")
	quad.material = mat
	_snow.draw_pass_1 = quad
	add_child(_snow)

func _process(delta: float) -> void:
	_wind_time += delta
	var t := Time.get_ticks_msec() / 1000.0
	# Slow, small candle fluctuations, each light on its own stretch of noise; draughts after the bell.
	for i in _flames.size():
		var sway := 0.05 + 0.07 * storm
		_flames[i].light_energy = _base_energy[i] * (1.0 + sway * _flicker.get_noise_2d(t * (2.0 + 2.0 * storm), i * 37.0))
	var gust := pow(maxf(0.0, sin(_wind_time * (0.55 + 0.5 * storm) + 0.6 * sin(_wind_time * 0.21))), 4)
	gust = maxf(gust, storm * 0.83)
	_snow.speed_scale = 0.9 + 0.6 * gust
	_snow.amount_ratio = lerpf(.34, 1.0, storm)
	_update_audio()

func _update_audio() -> void:
	# Wind outside, the quiet room tone past the porch; crossfaded by depth into the tower.
	var p := player.global_position
	var inside := clampf(inverse_lerp(PORCH_Z + 0.6, PORCH_Z - 2.2, p.z), 0.0, 1.0)
	$Wind.volume_db = linear_to_db(lerpf(1.0, 0.22 + 0.18 * storm, inside)) - 18.0 + 5.0 * storm
	$RoomTone.volume_db = linear_to_db(maxf(0.001, inside)) - 20.0
	# The lancet whistles once the storm is up.
	$LancetWind.volume_db = lerpf(-60.0, -20.0, storm)
	var deck := p.z < -1.3 and p.z > -6.0 and absf(p.x) > 0.7
	if p.z > PORCH_Z:
		player.footstep_sfx = STEP_SNOW
		player.footstep_volume_db = -26.0
	elif deck:
		player.footstep_sfx = STEP_WOOD
		player.footstep_volume_db = -29.0
	else:
		player.footstep_sfx = STEP_STONE
		player.footstep_volume_db = -12.0

func _restore_surfaces() -> void:
	var materials := {}
	for part: MeshInstance3D in $Room.find_children("*", "MeshInstance3D", true, false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if part.name in NO_SHADOW:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wet := part.name == &"SM_Chapel_Floor"
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if not source:
				continue
			if part.name == &"SM_Chapel_Terrace":
				var snow := ShaderMaterial.new()
				snow.shader = preload("res://shaders/chapel_terrace.gdshader")
				snow.set_shader_parameter("powder", preload("res://assets/textures/chapel/T_Snow_BC.png"))
				snow.set_shader_parameter("relief", preload("res://assets/textures/chapel/T_Snow_N.png"))
				snow.set_shader_parameter("occlusion", source.ao_texture)
				part.set_surface_override_material(i, snow)
				continue
			if part.name == &"Lancet_glass":
				pane.shader = preload("res://shaders/chapel_lancet.gdshader")
				pane.set_shader_parameter("frost", preload("res://assets/textures/chapel/T_Frost_BC.png"))
				pane.set_shader_parameter("grain", preload("res://assets/textures/chapel/T_Snow_BC.png"))
				part.set_surface_override_material(i, pane)
				continue
			if part.name == &"Lantern" and "flame" in source.resource_name:
				# The lantern's glass band: a low smoky glow around a small flame, not a white tube.
				var band := source.duplicate() as BaseMaterial3D
				band.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				band.albedo_color = Color(.55, .3, .12)
				band.emission_enabled = true
				band.emission = Color(1, .72, .36)
				band.emission_energy_multiplier = 3.2
				part.set_surface_override_material(i, band)
				continue
			if wet:
				part.set_surface_override_material(i, _surface(source, true))
				continue
			if not materials.has(source):
				materials[source] = _surface(source, false)
			part.set_surface_override_material(i, materials[source])

func _surface(source: BaseMaterial3D, wet: bool) -> Material:
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or not source.albedo_texture \
			or not source.normal_texture or not source.roughness_texture:
		# Prints, wax, flames, frosted glass and plain colours keep their own material.
		var own := source.duplicate() as BaseMaterial3D
		own.vertex_color_use_as_albedo = false
		own.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		own.ao_light_affect = 0.66
		if "Solid_paper" in source.resource_name:
			# Hymn cards and the INRI plate: old card, not white paper.
			own.albedo_color = source.albedo_color * Color(.68, .66, .62)
		if "Solid_wax" in source.resource_name:
			# Beeswax: a faint warm translucence, not a white glow.
			own.albedo_color = Color(.86, .8, .66)
			own.emission = Color(1, .62, .32)
			own.emission_energy_multiplier = 0.22
		if "flame" in source.resource_name:
			own.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			own.albedo_color = Color(1, .78, .45)
			own.emission_enabled = true
			own.emission = Color(1, .74, .36)
			own.emission_energy_multiplier = 5.0
		return own
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/station_surface.gdshader")
	mat.set_shader_parameter("albedo_map", source.albedo_texture)
	var tint := source.albedo_color
	if "Plaster_plaster" in source.resource_name and not source.resource_name.contains("_out"):
		tint *= Color(.81,.8,.76)
	mat.set_shader_parameter("albedo_tint", tint)
	mat.set_shader_parameter("roughness_map", source.roughness_texture)
	mat.set_shader_parameter("roughness_weights", CHANNELS[source.roughness_texture_channel])
	mat.set_shader_parameter("metallic_factor", source.metallic)
	mat.set_shader_parameter("normal_map", source.normal_texture)
	mat.set_shader_parameter("normal_depth", source.normal_scale * (0.35 if wet else 0.5))
	mat.set_shader_parameter("painted_wetness", wet)
	mat.set_shader_parameter("occlusion_map", source.ao_texture)
	mat.set_shader_parameter("baked_occlusion", source.ao_texture != null)
	return mat

# Reuse the chancel lamp, including its chain and restored glass material.
func _hang_lamps() -> void:
	var original := $Room.find_child("Lantern", true, false) as MeshInstance3D
	for light: OmniLight3D in [$AisleLamp, $PorchLamp]:
		var lamp := original.duplicate() as MeshInstance3D
		add_child(lamp)
		lamp.global_transform = original.global_transform
		lamp.global_position += light.position - Vector3(0, 2.87, -7)
	# Hang the original off the right side of the truss, clear of the altar sightline.
	original.position.x += 1.28
	$LanternLight.position.x = 1.28
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(.16,.14,.12)
	iron.metallic = .68
	_trim(Vector3(1.28,3.685,-7), Vector3(.016,.68,.016), iron)
	for i in 3:
		var arm := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = [Vector3(.095,.43,.06), Vector3(.045,.05,.62), Vector3(.036,.035,.48)][i]
		bar.material = iron
		arm.mesh = bar
		arm.position = [Vector3(0,3.13,2.73), Vector3(0,3.25,2.99), Vector3(0,3.105,2.93)][i]
		if i == 2:
			arm.rotation.x = -.62
		add_child(arm)

func _dress_entrance() -> void:
	var granite := StandardMaterial3D.new()
	granite.albedo_texture = preload("res://assets/textures/chapel/T_Granite_BC.png")
	granite.normal_enabled = true
	granite.normal_texture = preload("res://assets/textures/chapel/T_Granite_N.png")
	granite.normal_scale = .52
	granite.albedo_color = Color(.63,.59,.53)
	granite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	granite.uv1_triplanar = true
	granite.uv1_world_triplanar = true
	granite.uv1_scale = Vector3.ONE * 1.4
	_arch_stones(Vector3(0,1.6,2.7), .7, granite)
	_arch_stones(Vector3(0,1.7,0), .75, granite, -1.0)
	var bronze := granite.duplicate() as StandardMaterial3D
	bronze.albedo_color = Color(.28,.2,.13)
	bronze.metallic = .64
	_trim(Vector3(0,4.87,2.78), Vector3(.105,1.85,.13), bronze)
	_trim(Vector3(0,5.19,2.78), Vector3(1.02,.105,.12), bronze)

func _trim(at: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = material
	part.position = at
	add_child(part)

# Wedge-shaped voussoirs follow the existing arch, leaving the collision opening clear.
func _arch_stones(center: Vector3, radius: float, stone: Material, facing := 1.0) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var outer := radius + (.255 if i == 7 else .18)
		var points := PackedVector3Array()
		for depth: float in [-.025, .098 if i == 7 else .067]:
			for a: float in [PI*i/15.0+.006, PI*(i+1)/15.0-.006]:
				for r: float in [radius,outer]:
					points.append(Vector3(cos(a)*r,sin(a)*r,depth*facing))
		for face in [[4,6,7,5],[0,1,3,2],[0,4,5,1],[2,3,7,6],[1,5,7,3],[0,2,6,4]]:
			for j in [0,1,2,0,2,3]:
				surface.add_vertex(points[face[j if facing > 0 else 3-j]])
	surface.generate_normals()
	var arch := MeshInstance3D.new()
	arch.mesh = surface.commit()
	arch.material_override = stone
	arch.position = center
	add_child(arch)
	var h := center.y / 6.0
	for side in [-1,1]:
		for i in 6:
			var width := .22 if i in [0,5] else .18
			_trim(Vector3(side*(radius+width*.5), h*(i+.5), center.z+.03*facing),
				Vector3(width,h-.009,.09),stone)

func _dress_chancel() -> void:
	# Printed hymn slips on the existing board, beside the ledger.
	for i in 4:
		var number := Label3D.new()
		number.text = ["27", "108", "64", "312"][i]
		number.position = Vector3(-1.65, 1.95 - .15*i, -9.325)
		number.font_size = 48
		number.pixel_size = .0018
		number.outline_size = 0
		number.modulate = Color(.14,.08,.04)
		number.shaded = true
		add_child(number)
	# Pools of direct light at wax height leave darker stone between the clusters.
	for side in [-1,1]:
		var candle := OmniLight3D.new()
		candle.position = Vector3(.49*side, 1.64, -8.57)
		candle.light_color = Color(1,.63,.24)
		candle.light_energy = .42
		candle.light_specular = .17
		candle.omni_range = 1.45
		candle.omni_attenuation = .91
		add_child(candle)
		_flames.append(candle)
		_base_energy.append(candle.light_energy)

# Continue the exact last row of the Blender terrain beyond the transition.
# The extension is scenery only. The player's exit trigger stays on the original tread.
func _extend_slope() -> void:
	var terrace := $Room.find_child("SM_Chapel_Terrace", true, false) as MeshInstance3D
	var edge: Dictionary[int, Vector3] = {}
	for i in terrace.mesh.get_surface_count():
		var vertices: PackedVector3Array = terrace.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var p := terrace.global_transform * vertex
			if absf(p.z - 15.5) < .02:
				edge[roundi(p.x * 4)] = p
	var columns := edge.keys()
	columns.sort()
	assert(columns.size() > 2)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 33:
		var d := row * .5
		var fade := smoothstep(0, 3, d)
		for col in columns.size():
			var p: Vector3 = edge[columns[col]]
			var lane := p.x + 1.6 + 1.7 * sin(d * .38)
			var bank := smoothstep(1.0, 4.5, absf(lane))
			p.z += d
			p.y += -.15*d + fade * (bank * (1.2 + .56*sin(p.x*1.1 + d*.86)) + .07*cos(p.x*3.1-d))
			surface.set_uv(Vector2(p.x, p.z))
			surface.add_vertex(p)
			if col > 0 and row > 0:
				var a := row * columns.size() + col
				var b := a - columns.size()
				for index in [b-1,b,a,a,a-1,b-1]:
					surface.add_index(index)
	surface.generate_normals()
	surface.generate_tangents()
	var slope := MeshInstance3D.new()
	slope.name = "ExitSlope"
	slope.mesh = surface.commit()
	var snow := terrace.get_active_material(0).duplicate() as ShaderMaterial
	snow.set_shader_parameter("occlusion", null)
	slope.material_override = snow
	add_child(slope)

func _window_dust() -> void:
	# A narrow ribbon of drifting motes along the actual path of the lancet light.
	_dust = GPUParticles3D.new()
	_dust.name = "LancetDust"
	_dust.position = Vector3(-1.76, 1.14, -3.93)
	_dust.rotation.z = -.37
	_dust.rotation.y = -.35
	_dust.amount = 22
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.visibility_aabb = AABB(Vector3(-2,-1,-1),Vector3(4,2,2))
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(1.05,.34,.29)
	drift.direction = Vector3(.65,.12,.17)
	drift.spread = 65
	drift.gravity = Vector3.ZERO
	drift.initial_velocity_min = .009
	drift.initial_velocity_max = .028
	drift.scale_min = .46
	drift.scale_max = 1.15
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,.25,.68,1])
	fade.gradient.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color.WHITE,Color(1,1,1,0)])
	drift.color_ramp = fade
	_dust.process_material = drift
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE * .0075
	var glow := StandardMaterial3D.new()
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo = true
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	glow.albedo_color = Color(.83,.9,1,.48)
	glow.emission_enabled = true
	glow.emission = Color(.65,.77,1)
	glow.emission_energy_multiplier = .58
	mote.material = glow
	_dust.draw_pass_1 = mote
	add_child(_dust)

