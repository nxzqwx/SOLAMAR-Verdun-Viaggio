extends Node3D

const STATION_MODEL: PackedScene = preload("res://assets/models/station_apron.glb")
const LOBBY_SCENE := "res://scenes/alpine_ticket_lobby.tscn"
const LOWER_PATH_SCENE := "res://scenes/alpine_storm_path.tscn"
const ARRIVAL := Vector3(-3.40, 0.035, 7.52)
const ARRIVAL_LOOK := Vector3(0.76, 1.73, 0.0)
const CHANNELS := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0),
	Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.33333, 0.33333, 0.33333, 0)]
const STONE: Texture2D = preload("res://assets/textures/gondola_start/T_Alpine_Granite_BC.png")
const SNOW: Texture2D = preload("res://assets/textures/gondola_start/T_Alpine_Snow_BC.png")
const METAL: Texture2D = preload("res://assets/textures/gondola_start/T_Alpine_Pylon_BC.png")

@onready var _geometry: Node3D = $ApronGeometry
@onready var _collision: StaticBody3D = $ApronCollision
@onready var _player: PlayerController = get_node_or_null("Player")
@onready var _breeze: AudioStreamPlayer = $Breeze

var _quitting := false
var _previous_auto_accept_quit := true

var approach_only := false

func _ready() -> void:
	if approach_only:
		_build_apron()
		$EntranceLight.look_at(global_position + Vector3(-0.75, 0.3, -1.0))
		return
	var spawn_id := GameState.consume_pending_spawn_id()
	_player.position = Vector3(0.0, 0.08, 0.68) if spawn_id == "from_lobby" else ARRIVAL
	if spawn_id == "from_switchback":
		# Two cross sections uphill of the bend, facing the station trail.
		_player.position = Vector3(-6.19, -1.58, 2.17)
		_player.set_look_angles(-2.70, 0.12)
	elif spawn_id == "from_lobby":
		_player.set_look_angles(PI, 0.0)
	else:
		var sight := ARRIVAL_LOOK - (ARRIVAL + Vector3.UP * _player.head_height)
		_player.set_look_angles(atan2(-sight.x, -sight.z), atan2(sight.y, Vector2(sight.x, sight.z).length()))
	var camera := _player.get_node("Head/Camera3D") as Camera3D
	camera.far = 360.0
	camera.fov = 60.0
	var scenery_source := ($Mountainside.source_model as PackedScene).instantiate() as Node3D
	add_child(scenery_source)
	$Mountainside.adopt_scenery(scenery_source)
	var old_cable := $Mountainside.find_child("Alpine_Cable_Runs", true, false)
	if old_cable != null:
		old_cable.queue_free()
	$Mountainside.rotation.y = -0.478
	$Mountainside.position = Vector3(-3.4, 9.0, 7.52)
	var village := $Mountainside.find_child("Alpine_Valley_Village", true, false) as MeshInstance3D
	if village:
		for slot in village.mesh.get_surface_count():
			var material := village.get_active_material(slot) as BaseMaterial3D
			if not material:
				continue
			# The opening cabin isolates the village for a close-up. From the
			# apron at dawn it belongs behind the same mist as the forest.
			if GameState.has_flag("woke_in_dorm"):
				material.disable_fog = false
				if material.emission_enabled:
					material.emission_energy_multiplier *= .16
			elif material.emission_enabled:
				material.emission_energy_multiplier *= 1.65
	var pylon := $Mountainside.find_child("Alpine_Pylon", true, false) as Node3D
	if pylon:
		_cut_lift_valley()
		pylon.reparent(self, false)
		pylon.transform = Transform3D(Basis.IDENTITY, Vector3(3.035, 2.2, 24))
		_build_lift_span()
	for ridge in ["SM_Alpine_Exposed_Rock_and_Snow_Ledges", "SM_Alpine_Far_Snow_Peaks", "SM_Alpine_Middle_Peaks", "SM_Alpine_Left_Fore_Ridge"]:
		var old_ridge := $Mountainside.find_child(ridge, true, false) as Node3D
		if old_ridge:
			old_ridge.hide()
	var peaks := preload("res://scripts/world/station_peaks.gd").new()
	peaks.name = "StationPeaks"
	add_child(peaks)
	scenery_source.queue_free()
	_load_station_exterior()
	var snow_cover := preload("res://scripts/world/station_apron_snow.gd").new()
	snow_cover.name = "ApronSnowCover"
	add_child(snow_cover)
	$EntranceLight.position = Vector3(-0.025, 2.388, 0.41)
	$EntranceLight.light_energy = 8.9
	$EntranceLight.light_volumetric_fog_energy = 1.65
	$EntranceLight.spot_angle = 41.0
	$EntranceLight.spot_angle_attenuation = 1.48
	$EntranceLight.spot_attenuation = 0.93
	$EntranceLight.spot_range = 5.1
	$EntranceLight.look_at(Vector3(-0.16, 0.15, 1.10))
	_add_station_weather()
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		_player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
	if _has_gear() and spawn_id == "from_lobby" and not GameState.has_flag("woke_in_dorm"):
		GameState.set_flag("first_dark")
	if GameState.has_flag("woke_in_dorm"):
		preload("res://scripts/world/refuge_dawn.gd").light($Environment,$DuskSky)
		_valley_mist()
		var tracks := preload("res://scripts/world/passenger_tracks.gd")
		tracks.attach(self,tracks.Leg.STATION,spawn_id == "from_switchback" or GameState.saw_slide())
		if spawn_id == "from_lobby":
			_player.set_look_angles(2.78,-.34)
		$Spindrift.amount = 1400
		$TapeOverlay/CamcorderOSD.show_station_time("05:58",24)
	elif GameState.is_refuge_night() and spawn_id != "dawn":
		var night := $Environment.environment.duplicate() as Environment
		night.ambient_light_energy = .075
		night.background_energy_multiplier = .32
		night.fog_light_color = Color(.099,.139,.208)
		$Environment.environment = night
		$DuskSky.light_energy = .105
		var clock := "18:35" if spawn_id == "from_switchback" else "18:10"
		$TapeOverlay/CamcorderOSD.show_station_time(clock)
	elif spawn_id == "from_lobby":
		$TapeOverlay/CamcorderOSD.show_station_time("18:06")
	$TapeOverlay/MinimalHUD.bind_player(_player)
	var breeze := _breeze.stream.duplicate() as AudioStreamWAV
	breeze.loop_mode = AudioStreamWAV.LOOP_FORWARD
	breeze.loop_end = roundi(breeze.get_length() * breeze.mix_rate)
	_breeze.stream = breeze
	_breeze.play()
	_previous_auto_accept_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_quit_apron)

func _unhandled_input(event: InputEvent) -> void:
	if approach_only:
		return
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE and event.is_action_pressed("cancel_ui"):
		get_viewport().set_input_as_handled()
		_quit_apron()

func _quit_apron() -> void:
	if _quitting:
		return
	_quitting = true
	_stop_apron_sound()
	var tree := get_tree()
	await tree.create_timer(0.10).timeout
	tree.quit()

func _stop_apron_sound() -> void:
	_breeze.stop()
	AudioManager.stop_sfx("res://assets/audio/sfx_metal_door.wav")
	AudioManager.stop_sfx(_player.footstep_sfx)

func _exit_tree() -> void:
	if approach_only:
		return
	get_tree().auto_accept_quit = _previous_auto_accept_quit
	_stop_apron_sound()

func _physics_process(_delta: float) -> void:
	if not approach_only and _player.global_position.y < -11.0:
		_player.global_position = ARRIVAL
		_player.velocity = Vector3.ZERO

func _load_station_exterior() -> void:
	var model := STATION_MODEL.instantiate() as Node3D
	model.name = "StationExterior"
	_geometry.add_child(model)
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		if mesh.name == &"Cable_Guide" or mesh.name == &"Descent_Treads" or mesh.name == &"Boot_Trail":
			mesh.hide()
			continue
		for slot in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(slot) as BaseMaterial3D
			if source == null:
				continue
			if source.albedo_texture == null or source.normal_texture == null or source.roughness_texture == null:
				if source.ao_enabled:
					var scalar := source.duplicate() as BaseMaterial3D
					scalar.ao_light_affect = 0.66
					scalar.vertex_color_use_as_albedo = false
					if "Station_glass" in source.resource_name:
						scalar.emission_enabled = true
						scalar.emission = Color(0.50, 0.57, 0.31)
						scalar.emission_energy_multiplier = 0.27
					mesh.set_surface_override_material(slot, scalar)
				continue
			var surface := ShaderMaterial.new()
			surface.shader = preload("res://shaders/station_surface.gdshader")
			surface.set_shader_parameter("albedo_map", source.albedo_texture)
			surface.set_shader_parameter("normal_map", source.normal_texture)
			surface.set_shader_parameter("roughness_map", source.roughness_texture)
			surface.set_shader_parameter("albedo_tint", source.albedo_color)
			surface.set_shader_parameter("normal_depth", source.normal_scale)
			surface.set_shader_parameter("metallic_factor", source.metallic)
			surface.set_shader_parameter("roughness_weights", CHANNELS[source.roughness_texture_channel])
			surface.set_shader_parameter("painted_wetness", String(mesh.name).begins_with("SM_Apron_CliffDeck")
				or String(mesh.name).begins_with("SM_Switchback_Windpack")
				or String(mesh.name).begins_with("SM_Entrance_Threshold"))
			if source.ao_texture != null:
				surface.set_shader_parameter("occlusion_map", source.ao_texture)
				surface.set_shader_parameter("baked_occlusion", true)
			if mesh.name == &"SM_Switchback_Windpack":
				surface.set_shader_parameter("albedo_map", preload("res://assets/textures/station_apron/T_Trodden_BC.png"))
				surface.set_shader_parameter("normal_map", preload("res://assets/textures/station_apron/T_Trodden_N.png"))
				surface.set_shader_parameter("normal_depth", 0.48)
				surface.set_shader_parameter("trail", true)
			mesh.set_surface_override_material(slot, surface)
	var trail := preload("res://scripts/world/station_lower_trail.gd").new()
	trail.name = "LowerTrail"
	_geometry.add_child(trail)
	trail.build(model.find_child("SM_Switchback_Windpack", true, false) as MeshInstance3D, $Mountainside.get_node("WestSlopeDetails"))
	_door_interaction()
	_hit_box("ClosedEntrance", Vector3(0, 1.05, -0.21), Vector3(1.16, 2.1, 0.10))
	var marker := model.find_child("Downhill_Fade_Cue", true, false) as Node3D
	if marker != null:
		var entry := Area3D.new()
		entry.name = "DownhillTransition"
		entry.collision_layer = 0
		entry.collision_mask = 1
		add_child(entry)
		entry.global_position = marker.global_position + Vector3(0, 0.65, 0)
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		# Cover both snow shoulders at the bend without moving the trigger uphill.
		shape.size = Vector3(4.8, 3.2, 1.85)
		hit.shape = shape
		entry.add_child(hit)
		entry.body_entered.connect(_on_downhill_entered)
		if not _can_descend() or not ResourceLoader.exists(LOWER_PATH_SCENE):
			_hit_box("LowerTrailBoundary", marker.position + Vector3(0.25, 0.1, -1.65),
				Vector3(4.8, 3.2, 0.16))

func _has_gear() -> bool:
	return GameState.has_flag("taken_station_key") and GameState.has_flag("taken_flashlight")

func _can_descend() -> bool:
	return _has_gear() and GameState.has_flag("read_storm_notice")

func _on_downhill_entered(body: Node3D) -> void:
	if body != _player or GameState.is_transitioning:
		return
	if not _can_descend():
		GameState.request_whisper("I should check the station notice." if _has_gear() else "I still need supplies from the ticket office.")
	elif ResourceLoader.exists(LOWER_PATH_SCENE):
		GameState.transition_to_scene(LOWER_PATH_SCENE, "from_station_descent", 0.85, 0.8)

func _valley_mist() -> void:
	var bank := FogVolume.new()
	bank.name = "ValleyMist"
	bank.position = Vector3(-12,-30,-90)
	bank.size = Vector3(165,43,78)
	var mist := FogMaterial.new()
	mist.density = .048
	mist.albedo = Color(.54,.51,.63)
	mist.emission = Color(.055,.042,.071)
	mist.edge_fade = .75
	bank.material = mist
	add_child(bank)

func _add_station_weather() -> void:
	var lamp_fill := SpotLight3D.new()
	lamp_fill.name = "LampWallWash"
	lamp_fill.position = Vector3(-0.055, 2.19, 0.92)
	lamp_fill.light_color = Color(1.0, 0.62, 0.30)
	lamp_fill.light_energy = 3.5
	lamp_fill.light_volumetric_fog_energy = 0.0
	lamp_fill.spot_range = 3.2
	lamp_fill.spot_angle = 47.0
	lamp_fill.spot_angle_attenuation = 1.32
	lamp_fill.shadow_enabled = true
	add_child(lamp_fill)
	lamp_fill.look_at(Vector3(-0.15, 1.48, 0.02))

	var lamp_spindrift := FogVolume.new()
	lamp_spindrift.name = "LampSpindrift"
	lamp_spindrift.size = Vector3(2.35, 2.4, 2.44)
	lamp_spindrift.position = Vector3(-0.09, 1.20, 0.79)
	var scattering := ShaderMaterial.new()
	scattering.shader = preload("res://shaders/station_lamp_scatter.gdshader")
	lamp_spindrift.material = scattering
	add_child(lamp_spindrift)

	var weather := FogVolume.new()
	weather.name = "ValleyMist"
	weather.position = Vector3(0, -21, 0)
	weather.size = Vector3(240, 120, 240)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://shaders/station_spindrift.gdshader")
	
	weather.material = mist
	add_child(weather)

	var probe := ReflectionProbe.new()
	probe.name = "ApronReflections"
	probe.position = Vector3(1, 1.25, 1)
	probe.size = Vector3(18, 8, 17)
	probe.origin_offset = Vector3(0, 0.35, 1)
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.42
	add_child(probe)

	var snow := GPUParticles3D.new()
	snow.name = "Spindrift"
	snow.position = Vector3(-0.75, 4.8, 2.7)
	snow.amount = 310
	snow.lifetime = 5.5
	snow.preprocess = 5.5
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	snow.visibility_aabb = AABB(Vector3(-16, -12, -15), Vector3(33, 17, 26))
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(8, 0.8, 8)
	drift.direction = Vector3(0.57, -1.0, -0.24)
	drift.spread = 14.0
	drift.initial_velocity_min = 0.65
	drift.initial_velocity_max = 1.22
	drift.gravity = Vector3(0.12, -0.09, 0.05)
	drift.scale_min = 0.34
	drift.scale_max = 1.0
	snow.process_material = drift
	var flake := QuadMesh.new()
	flake.size = Vector2(0.018, 0.027)
	var flake_surface := StandardMaterial3D.new()
	flake_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_surface.proximity_fade_enabled = true
	flake_surface.proximity_fade_distance = 0.045
	flake_surface.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	flake_surface.distance_fade_min_distance = 0.55
	flake_surface.distance_fade_max_distance = 1.65
	flake_surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_surface.albedo_color = Color(0.79, 0.85, 0.94, 0.52)
	flake.material = flake_surface
	snow.draw_pass_1 = flake
	add_child(snow)

func _build_apron() -> void:
	var snow := _material(Color(0.61, 0.70, 0.80), SNOW, 2.8)
	var stone := _material(Color(0.56, 0.54, 0.52), STONE, 2.3)
	var concrete := _material(Color(0.47, 0.51, 0.55), STONE, 2.8)
	var steel := _material(Color(0.34, 0.38, 0.41), METAL, 1.65)
	var door := _material(Color(0.42, 0.37, 0.31), METAL, 1.0)
	var recess := _material(Color(0.077, 0.089, 0.099))
	var frost := _material(Color(0.40, 0.49, 0.45), SNOW, 1.4)
	frost.emission_enabled = true
	frost.emission = Color(0.38, 0.42, 0.31)
	frost.emission_energy_multiplier = 0.30

	_box("SnowApron", Vector3(0.2, -0.14, 1.0), Vector3(9.4, 0.28, 11.6), snow)
	_hit_box("ApronFloor", Vector3(0.2, -0.14, 1.0), Vector3(9.4, 0.28, 11.6))
	_box("ExposedFoundation", Vector3(-0.05, -1.40, 0.95), Vector3(8.9, 2.35, 11.3), stone)
	for x in [-3.6, 3.6]:
		for z in [-2.8, 4.9]:
			_box("CliffPier", Vector3(x, -19.0, z), Vector3(1.35, 36.0, 1.65), stone)
		for y in [-4, -10, -16]:
			var brace := _box("PierBrace", Vector3(x, y, 1.05), Vector3(0.54, 0.60, 9.65), steel)
			brace.rotation.x = 0.65
	_box("MasonryBlock", Vector3(-1.88, 1.36, -3.50), Vector3(3.92, 2.72, 3.40), stone)
	_box("WindowAnnex", Vector3(1.99, 1.36, -3.85), Vector3(3.85, 2.72, 3.60), concrete)
	_hit_box("StationFront", Vector3(0, 1.36, -2.105), Vector3(7.86, 2.72, 0.46))
	_hit_box("StationLeft", Vector3(-3.90, 1.36, -3.60), Vector3(0.22, 2.72, 3.0))
	_hit_box("StationRight", Vector3(3.90, 1.36, -3.60), Vector3(0.22, 2.72, 3.0))
	_box("ConcreteCornice", Vector3(0.04, 2.84, -3.69), Vector3(8.24, 0.40, 3.98), concrete)
	_box("RoofSnow", Vector3(0.04, 3.077, -3.69), Vector3(8.19, 0.11, 3.91), snow)
	_box("DriveHousing", Vector3(1.88, 3.82, -4.11), Vector3(2.36, 1.41, 1.52), concrete)
	_box("DriveShelter", Vector3(1.88, 4.58, -4.08), Vector3(2.72, 0.19, 2.16), steel)
	_box("DriveShelterSnow", Vector3(1.88, 4.70, -4.08), Vector3(2.73, 0.075, 2.17), snow)

	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.55
	wheel.bottom_radius = 0.55
	wheel.height = 0.16
	wheel.radial_segments = 10
	var pulley := MeshInstance3D.new()
	pulley.name = "DrivePulley"
	pulley.mesh = wheel
	pulley.material_override = steel
	pulley.position = Vector3(2.65, 3.90, -3.30)
	pulley.rotation.x = PI * 0.5
	_geometry.add_child(pulley)
	_box("PulleyHub", Vector3(2.65, 3.90, -3.202), Vector3(0.37, 0.37, 0.14), recess)

	_box("EntranceRecess", Vector3(-0.78, 1.07, -1.782), Vector3(1.47, 2.19, 0.083), recess)
	_box("EntranceDoor", Vector3(-0.78, 1.035, -1.716), Vector3(1.22, 2.07, 0.085), door)
	for x in [-1.46, -0.10]:
		_box("DoorJamb", Vector3(x, 1.065, -1.67), Vector3(0.12, 2.16, 0.14), concrete)
	_box("DoorLintel", Vector3(-0.78, 2.16, -1.67), Vector3(1.49, 0.14, 0.14), concrete)
	_box("DoorHandle", Vector3(-0.31, 0.96, -1.642), Vector3(0.18, 0.045, 0.072), steel)
	var diffuser := _material(Color(1.0, 0.78, 0.48))
	diffuser.emission_enabled = true
	diffuser.emission = Color(1.0, 0.66, 0.34)
	diffuser.emission_energy_multiplier = 2.8
	_box("LampHood", Vector3(-0.78, 2.53, -1.67), Vector3(0.34, 0.17, 0.25), steel)
	_box("LampDiffuser", Vector3(-0.78, 2.433, -1.651), Vector3(0.24, 0.035, 0.16), diffuser)

	for x in [1.32, 2.62]:
		_box("WindowFrame", Vector3(x, 1.44, -2.017), Vector3(1.25, 1.135, 0.10), recess)
		_box("FrostedStationWindow", Vector3(x, 1.44, -1.954), Vector3(1.07, 0.94, 0.042), frost)
		_box("WindowMullion", Vector3(x, 1.44, -1.924), Vector3(0.055, 0.98, 0.048), steel)

	_railing(-4.18, -4.56, 6.28, steel, snow)
	_railing(4.62, -4.56, 6.28, steel, snow)
	for z in [3.2, 6.1, 9.0, 11.9]:
		for x in [-2.0, 2.0]:
			_box("RafterPost", Vector3(x, 0.75, z), Vector3(0.16, 5.3, 0.16), steel)
			_hit_box("PostBoundary", Vector3(x, 1.5, z), Vector3(0.16, 3.0, 0.16))
		_box("Crossbeam", Vector3(0, 3.42, z), Vector3(4.5, 0.24, 0.18), steel)
		_box("StripLight", Vector3(0, 3.27, z), Vector3(1.75, 0.045, 0.08), diffuser)

func _door_interaction() -> void:
	var latch := Interactable.new()
	latch.name = "StationEntrance"
	latch.position = Vector3(0, 1.15, 0.04)
	latch.collision_layer = 2
	latch.collision_mask = 0
	latch.monitoring = false
	latch.prompt_label = "STATION DOOR"
	if ResourceLoader.exists(LOBBY_SCENE):
		latch.target_scene_path = LOBBY_SCENE
		latch.target_spawn_id = "from_apron"
	else:
		latch.whisper_text = "The latch is cold to the touch."
	latch.sfx_path = "res://assets/audio/sfx_metal_door.wav"
	latch.sfx_volume_db = -20.0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.08, 1.74, 0.25)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	latch.add_child(hit)
	add_child(latch)

func _railing(x: float, z_begin: float, z_end: float, steel: Material, snow: Material) -> void:
	var midpoint := (z_begin + z_end) * 0.5
	var length := z_end - z_begin
	_box("Guardrail", Vector3(x, 1.02, midpoint), Vector3(0.09, 0.085, length), steel)
	_box("GuardrailSnow", Vector3(x, 1.075, midpoint), Vector3(0.10, 0.04, length), snow)
	_box("GuardrailToe", Vector3(x, 0.18, midpoint), Vector3(0.07, 0.065, length), steel)
	for index in 17:
		_box("RailingPost", Vector3(x, 0.52, lerpf(z_begin, z_end, index / 16.0)), Vector3(0.045, 1.04, 0.045), steel)
	_hit_box("GuardrailBoundary", Vector3(x, 1.1, midpoint), Vector3(0.13, 2.20, length))

func _material(color: Color, texture: Texture2D = null, repeat: float = 1.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.albedo_texture = texture
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	surface.uv1_scale = Vector3(repeat, repeat, repeat)
	surface.roughness = 0.88
	return surface

func _box(label: String, center: Vector3, extent: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = surface
	node.position = center
	_geometry.add_child(node)
	return node

func _hit_box(label: String, center: Vector3, extent: Vector3) -> void:
	if approach_only:
		return
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extent
	node.name = label
	node.shape = shape
	node.position = center
	_collision.add_child(node)


func _build_lift_span() -> void:
	var steel := _material(Color(0.27, 0.29, 0.32), METAL)
	var marker := OmniLight3D.new()
	marker.name = "LiftServiceLight"
	marker.position = Vector3(3.035, 4.68, 23.55)
	marker.omni_range = 4.2
	marker.light_color = Color(1.0, 0.66, 0.33)
	marker.light_energy = 2.8
	marker.light_volumetric_fog_energy = 3.0
	_geometry.add_child(marker)
	var rope := _material(Color(0.054, 0.061, 0.073))
	_box("LiftCrosshead", Vector3(3.035, 5.16, 24), Vector3(3.14, 0.28, 0.46), steel)
	for x in [2.07, 4.0]:
		_box("RollerBed", Vector3(x, 5.37, 24), Vector3(0.29, 0.16, 1.52), steel)
		for z in [23.48, 24.0, 24.52]:
			_lift_rod(Vector3(x - 0.19, 5.51, z), Vector3(x + 0.19, 5.51, z), 0.2, steel)
		var prev := Vector3(x, 4.71, -0.44)
		for i in range(1, 13):
			var t := i / 12.0
			var point := Vector3(x, 4.71 + t - 0.86 * t * (1.0 - t), lerpf(-0.44, 24, t))
			_lift_rod(prev, point, 0.029, rope)
			prev = point
		_lift_rod(prev, Vector3(x, -19, 175), 0.029, rope)

func _lift_rod(a: Vector3, b: Vector3, radius: float, surface: Material) -> void:
	var rod := CylinderMesh.new()
	rod.radial_segments = 10
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = a.distance_to(b) + 0.012
	var part := MeshInstance3D.new()
	part.mesh = rod
	part.material_override = surface
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, a.direction_to(b))
	_geometry.add_child(part)


# Open a descending corridor beneath the lift in the station copy of the slope.
func _cut_lift_valley() -> void:
	for node in $Mountainside.get_children():
		var part := node as MeshInstance3D
		if not part or (part.name != &"SM_Alpine_Slope" and not part.name.begins_with("SM_Spruce_")):
			continue
		var terrain := ArrayMesh.new()
		var world := part.global_transform
		var local := world.affine_inverse()
		for slot in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(slot)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in points.size():
				var p := world * points[i]
				var width := 1.0 - smoothstep(5.0, 25.0, absf(p.x - 3.0))
				var fall := smoothstep(8.5, 28.0, p.z)
				if width * fall > 0.0:
					p.y -= width * fall * (11.5 + maxf(p.z - 25.0, 0.0) * 0.53)
					points[i] = local * p
			arrays[Mesh.ARRAY_VERTEX] = points
			terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			terrain.surface_set_material(slot, part.get_active_material(slot))
		part.mesh = terrain



