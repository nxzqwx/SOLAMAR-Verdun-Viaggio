extends Node3D

const CHAPEL := "res://scenes/alpine_chapel.tscn"
const TOWER := "res://scenes/alpine_cable_tower.tscn"
# Path centreline 4.5 m uphill of Chapel_Fade_Cue (Blender y 34.5), and the heading back up the path.
const CHAPEL_RETURN := Vector2(-4.45, -34.5)
const CHAPEL_RETURN_YAW := -144.4
# The path's heading through the cue, Godot (x, z) from Blender y 37 to 39.
const CHAPEL_HEADING := Vector2(-2.676, -2.0)

@onready var player: PlayerController = $Player
var wind_time := 0.0
var snow_layers: Array[GPUParticles3D] = []

var blizzard := false
var blowing_snow: ShaderMaterial
var crosswind: AudioStreamPlayer
var return_score: AudioStreamPlayer
var score_fade: Tween
var gust_noise := FastNoiseLite.new()
var wind_offset := 0.0

func _ready() -> void:
	var arrival := GameState.consume_pending_spawn_id()
	var yaw := 0.0
	if arrival in ["", "from_station_descent"]:
		player.global_position = $Trail.find_child("From_Station_Descent", true, false).global_position
		# Same-evening clock: 18:35 for an early descent, or later if the lounge came first.
		$TapeOverlay/CamcorderOSD.show_station_time("18:35")
	elif arrival == "from_tower":
		var spur := $Trail.get_node("Spur_End") as Node3D
		player.global_position = spur.global_position + Vector3(-.72, 1.4, 3.0)
		_snap_to_trail.call_deferred()
		yaw = deg_to_rad(165)
		$TapeOverlay/CamcorderOSD.show_station_time("18:35")
	elif arrival == "from_chapel":
		# Back out of the chapel fog: on the path 4.5 m above Chapel_Fade_Cue, facing uphill.
		var cue := $Trail.find_child("Chapel_Fade_Cue", true, false) as Node3D
		player.global_position = Vector3(CHAPEL_RETURN.x, cue.global_position.y + 1.4, CHAPEL_RETURN.y)
		_snap_to_trail.call_deferred()
		yaw = deg_to_rad(CHAPEL_RETURN_YAW)
		$TapeOverlay/CamcorderOSD.show_station_time("19:03")
	player.set_look_angles(yaw, deg_to_rad(-12))
	player.get_camera().fov = 58
	player.get_camera().far = 500
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.spot_attenuation = 1.09
		beam.rotation_degrees = Vector3(-9,-2,0)
		beam.spot_angle = 38
	$TapeOverlay/MinimalHUD.bind_player(player)
	_connect_return()
	if not GameState.has_flag("woke_in_dorm"):
		_connect_chapel()
	_connect_tower()
	_restore_materials()
	var beacon := preload("res://scripts/world/trail_beacon.gd").new()
	beacon.name = "TrailBeacon"
	beacon.position = Vector3(4.05,6.65,-25.)
	add_child(beacon)
	blizzard = GameState.has_flag("taken_tower_key") and not GameState.has_flag("beacon_restarted")
	if blizzard:
		player.footstep_volume_db = -23.0
		_start_blizzard()
		if arrival == "from_chapel":
			_start_return_score()
	else:
		_add_snow("Squall", 3600, Vector3(9,5,10), Vector2.ONE * .018, 8)
		_add_snow("Flurries", 5500, Vector3(16,8,18), Vector2.ONE * .013, 5)
		_add_snow("Powder", 140, Vector3(6,.25,6), Vector2.ONE * .022, 4)
	var loop := $Breeze.stream.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	$Breeze.stream = loop
	$Breeze.play()
	if GameState.has_flag("woke_in_dorm"):
		preload("res://scripts/world/refuge_dawn.gd").light($Environment,$DuskSky)
		var tracks := preload("res://scripts/world/passenger_tracks.gd")
		tracks.attach(self,tracks.Leg.TRAIL,GameState.saw_slide() or arrival == "from_tower")
		$Squall.amount = 8500
		$Flurries.amount = 10600
		var route := preload("res://scripts/world/morning_fork.gd").new()
		route.name = "MorningFork"
		add_child(route)
		route.start(arrival)

func _connect_return() -> void:
	var cue := $Trail.find_child("Return_To_Apron", true, false) as Node3D
	var gate := Area3D.new()
	gate.name = "UphillTransition"
	gate.collision_layer = 0
	gate.collision_mask = 1
	add_child(gate)
	gate.global_position = cue.global_position + Vector3.UP
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.5, 3.2, 0.5)
	hit.shape = box
	gate.add_child(hit)
	gate.body_entered.connect(_on_uphill_entered)

func _snap_to_trail() -> void:
	# Both return points use the actual tread height once the collider joins physics.
	await get_tree().physics_frame
	var top := Vector3(player.global_position.x, 20, player.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 60)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		player.global_position = hit.position + Vector3.UP * 0.03
		player.velocity = Vector3.ZERO

func _connect_tower() -> void:
	var gate := Area3D.new()
	gate.name = "TowerTransition"
	gate.collision_layer = 0
	add_child(gate)
	gate.global_position = $Trail.get_node("Spur_End").global_position + Vector3(.13, 1, -.55)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 3.5, .5)
	hit.shape = box
	gate.add_child(hit)
	gate.body_entered.connect(func(body: Node3D):
		if body == player and not GameState.is_transitioning:
			_fade_return_score()
			GameState.transition_to_scene(TOWER, "from_trail", .85, .8)
	)

func _connect_chapel() -> void:
	# The chapel exists now: the downhill cue fades to the terrace.
	var cue := $Trail.find_child("Chapel_Fade_Cue", true, false) as Node3D
	var gate := Area3D.new()
	gate.name = "ChapelTransition"
	gate.collision_layer = 0
	gate.collision_mask = 1
	add_child(gate)
	gate.global_position = cue.global_position + Vector3.UP
	gate.rotation.y = atan2(CHAPEL_HEADING.x, CHAPEL_HEADING.y)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.5, 3.2, 0.6)
	hit.shape = box
	gate.add_child(hit)
	gate.body_entered.connect(_on_chapel_entered)

func _start_return_score() -> void:
	# The Long Way Back. Replay the last 16 bars without restarting the quiet intro.
	var music := preload("res://assets/audio/ost_alpine_return.ogg").duplicate() as AudioStreamOggVorbis
	music.loop = true
	music.loop_offset = 28.8
	return_score = AudioStreamPlayer.new()
	return_score.name = "ReturnScore"
	return_score.stream = music
	return_score.volume_db = -23.0
	add_child(return_score)
	return_score.play()
	score_fade = create_tween()
	score_fade.tween_property(return_score, "volume_db", -13.5, 1.65)
	score_fade.tween_property(return_score, "volume_db", -10.0, 15.0)

func _fade_return_score() -> void:
	if return_score:
		score_fade.kill()
		score_fade = create_tween()
		score_fade.tween_property(return_score, "volume_db", -60.0, .8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _on_chapel_entered(body: Node3D) -> void:
	if body == player and not GameState.is_transitioning:
		_fade_return_score()
		GameState.transition_to_scene(CHAPEL, "from_trail", 0.85, 0.8)

func _on_uphill_entered(body: Node3D) -> void:
	if body == player and not GameState.is_transitioning:
		_fade_return_score()
		GameState.transition_to_scene("res://scenes/alpine_station_apron.tscn", "from_switchback", 0.85, 0.8)

func _exit_tree() -> void:
	$Breeze.stop()
	$Gust.stop()
	if crosswind:
		crosswind.stop()
	if return_score:
		return_score.stop()
	AudioManager.stop_sfx(player.footstep_sfx)

func _restore_materials() -> void:
	var sources := {}
	var meshes := $Trail.find_children("*", "MeshInstance3D", true, false)
	for node: MeshInstance3D in meshes:
		node.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		for i in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(i)
			sources[source.resource_name] = source
	var overrides := {}
	for node: MeshInstance3D in meshes:
		for i in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(i) as StandardMaterial3D
			if not overrides.has(source):
				overrides[source] = _surface(source, sources)
			node.set_surface_override_material(i, overrides[source])

func _surface(source: StandardMaterial3D, sources: Dictionary) -> Material:
	var key := source.resource_name
	var mat := ShaderMaterial.new()
	if key in ["Path_Slope_snow", "Path_Slope_frost"]:
		mat.shader = preload("res://shaders/switchback_snow.gdshader")
		for slot: String in ["powder", "track"]:
			var maps: StandardMaterial3D = sources["Path_Slope_frost" if slot == "powder" else "Path_Slope_snow"]
			mat.set_shader_parameter(slot, maps.albedo_texture)
			mat.set_shader_parameter(slot + "_n", maps.normal_texture)
			mat.set_shader_parameter(slot + "_r", maps.roughness_texture)
		mat.set_shader_parameter("baked", source.ao_texture)
		return mat
	if not source.albedo_texture:
		var solid := source.duplicate() as StandardMaterial3D
		solid.ao_light_affect = .67
		if key in ["Path_Detail_warm", "Path_Detail_honey"]:
			solid.emission_energy_multiplier = 1.4 if key.ends_with("warm") else .74
		return solid
	if key == "Path_Detail_red":
		mat.shader = preload("res://shaders/switchback_lens.gdshader")
	else:
		mat.shader = preload("res://shaders/station_surface.gdshader")
		if key.ends_with("_wood"):
			mat.set_shader_parameter("albedo_tint", Color(.76,.74,.72))
		mat.set_shader_parameter("normal_depth", source.normal_scale)
		mat.set_shader_parameter("roughness_weights", Vector4(0,1,0,0))
		mat.set_shader_parameter("metallic_factor", source.metallic)
		mat.set_shader_parameter("baked_occlusion", true)
	mat.set_shader_parameter("albedo_map", source.albedo_texture)
	mat.set_shader_parameter("normal_map", source.normal_texture)
	mat.set_shader_parameter("roughness_map", source.roughness_texture)
	mat.set_shader_parameter("occlusion_map", source.ao_texture)
	return mat

func _add_snow(label: String, count: int, box: Vector3, size: Vector2, speed: float) -> void:
	var powder := label == "Powder"
	var layer := GPUParticles3D.new()
	layer.name = label
	layer.local_coords = false
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visibility_aabb = AABB(-box * 2, box * 4)
	layer.amount = count
	layer.lifetime = box.x / speed
	layer.preprocess = layer.lifetime
	layer.fixed_fps = 60
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = box
	motion.direction = Vector3(1,.04 if powder else -.23, .05)
	motion.spread = 12 if blizzard else 4
	if blizzard:
		motion.direction = Vector3(1, .045 if powder else -.14, .12)
		motion.turbulence_enabled = true
		motion.turbulence_noise_strength = .32
		motion.turbulence_noise_scale = 4.5
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = speed * .7
	motion.initial_velocity_max = speed * 1.25
	motion.scale_min = .4
	motion.scale_max = 1.35
	motion.angle_min = 0
	motion.angle_max = 0
	layer.process_material = motion
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/switchback_spindrift.gdshader")
	mat.set_shader_parameter("powder", powder)
	mat.set_shader_parameter("blizzard", blizzard)
	quad.material = mat
	layer.draw_pass_1 = quad
	add_child(layer)
	snow_layers.append(layer)
	_place_layer(layer)

func _place_layer(layer: GPUParticles3D) -> void:
	if layer.name == "Powder" and not blizzard:
		layer.position = Vector3(-4, -.35, -6)
		return
	var motion := layer.process_material as ParticleProcessMaterial
	layer.global_position = player.global_position + Vector3(-motion.emission_box_extents.x * .5, .15 if layer.name == "Powder" else 2.4, 0)

func _process(delta: float) -> void:
	wind_time += delta
	var exposure := 1.0 - smoothstep(-5, 4, player.position.x)
	var gust := pow(maxf(0, sin(wind_time * .77 + .5 * sin(wind_time * .36))), 4)
	if blizzard:
		var front := gust_noise.get_noise_1d(wind_time)
		gust = .73 + .27 * smoothstep(-.65, .65, front)
		wind_offset += delta * (1.2 + gust * 1.4)
		$SnowBank.global_position = player.global_position + Vector3.UP
		blowing_snow.set_shader_parameter("tread_height", player.global_position.y)
		blowing_snow.set_shader_parameter("wind_offset", wind_offset)
		blowing_snow.set_shader_parameter("gust", gust)
		var env := $Environment.environment as Environment
		env.fog_depth_end = lerpf(34, 13, gust)
		env.fog_light_color = Color(.17,.21,.27).lerp(Color(.38,.45,.54), gust)
	for layer in snow_layers:
		_place_layer(layer)
		layer.speed_scale = (.88 + .53 * gust) if blizzard else .8 + .5 * gust
		layer.draw_pass_1.material.set_shader_parameter("strength", gust)
	$Breeze.volume_db = -21 + exposure * 6 + (3.0 + 4.0 * gust if blizzard else 0.0)
	if blizzard:
		$Gust.volume_db = -10.0 + exposure * 2.0 + gust * 4.0
		crosswind.volume_db = $Gust.volume_db - 1.5
	elif gust > .28 and not $Gust.playing and $Gust/Interval.is_stopped():
		$Gust.volume_db = -17 + exposure * 8
		$Gust.pitch_scale = randf_range(.9,1.1)
		$Gust.play()
		$Gust/Interval.start()

func _start_blizzard() -> void:
	gust_noise.frequency = .16
	gust_noise.fractal_octaves = 2
	var env := $Environment.environment.duplicate() as Environment
	$Environment.environment = env
	env.fog_depth_begin = 2.5
	env.fog_density = .98
	env.fog_sky_affect = .85
	env.volumetric_fog_length = 36.0
	env.volumetric_fog_temporal_reprojection_amount = .72
	var veil := FogVolume.new()
	veil.name = "SnowBank"
	veil.size = Vector3(32, 24, 32)
	blowing_snow = ShaderMaterial.new()
	blowing_snow.shader = preload("res://shaders/switchback_squall.gdshader")
	var noise := FastNoiseLite.new()
	noise.frequency = .012
	noise.fractal_octaves = 2
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.noise = noise
	blowing_snow.set_shader_parameter("clouds", texture)
	veil.material = blowing_snow
	add_child(veil)
	# Overlap the soft tails of the 4.5 s gust so the wind never drops out.
	var rush := $Gust.stream.duplicate() as AudioStreamWAV
	rush.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rush.loop_end = roundi(rush.get_length() * rush.mix_rate)
	crosswind = AudioStreamPlayer.new()
	crosswind.name = "Crosswind"
	add_child(crosswind)
	for wind: AudioStreamPlayer in [$Gust, crosswind]:
		wind.stream = rush
		wind.pitch_scale = .94
		wind.volume_db = -8.0
		wind.play(0.0 if wind == $Gust else rush.get_length() * .5)
	_add_snow("Squall", 15100, Vector3(8,4,9), Vector2.ONE * .018, 8)
	_add_snow("Flurries", 20500, Vector3(11,6,12), Vector2.ONE * .012, 6)
	_add_snow("Powder", 1600, Vector3(7,.45,7), Vector2.ONE * .021, 6)

