extends Node3D

const CABIN_SURFACE: Shader = preload("res://shaders/gondola_surface.gdshader")
const PAGE_TURN := "res://assets/audio/sfx_page_turn.wav"
const STATION_SCENE := "res://scenes/alpine_station_apron.tscn"
const CABIN_FLOOR_Y := 0.024
const PYLON_DISTANCE := 25.0
const RIDE_DISTANCE := 39.0
const CHANNEL_WEIGHTS := [
	Vector4(1.0, 0.0, 0.0, 0.0),
	Vector4(0.0, 1.0, 0.0, 0.0),
	Vector4(0.0, 0.0, 1.0, 0.0),
	Vector4(0.0, 0.0, 0.0, 1.0),
	Vector4(0.2126, 0.7152, 0.0722, 0.0),
]

@export_range(1.0, 180.0, 0.1) var ride_duration_seconds := 60.0

var _cues := preload("res://scripts/world/gondola_cues.gd").new()
var _quitting := false
var _previous_auto_accept_quit := true
var _elapsed := 0.0
var _arriving := false
var _player: PlayerController
var _viewmodel: Node3D
var _viewmodel_scale := Vector3.ONE
var _ridge_mist: FogMaterial
var _drifting_snow: ShaderMaterial

@onready var _gondola: Node3D = $Gondola
@onready var _hud: MinimalHUD = $TapeOverlay/MinimalHUD
@onready var _cabin_bed: AudioStreamPlayer = $CabinSound/RoomTone
@onready var _roof_creak: AudioStreamPlayer3D = $CabinSound/RoofCreak
@onready var _spot_timer: Timer = $CabinSound/SparseCreakTimer

func _ready() -> void:
	var opening_camera := _gondola.find_child("CAM_Gondola_Opening_4x3", true, false) as Camera3D
	if opening_camera == null:
		push_error("The gondola asset is missing its opening camera.")
		return
	$SkyThroughValleyWindow.look_at(Vector3(0.35, 1.06, -0.65))
	_prepare_surfaces()
	$Mountainside.adopt_scenery(_gondola)
	_add_ridge_mist()
	_add_valley_squall()

	for mount in [$SkyThroughValleyWindow, $CabinLamp, $CabinReflections, $CabinSound]:
		mount.reparent(_gondola)
	var flock := preload("res://scripts/world/alpine_birds.gd").new()
	flock.name = "AlpineFlock"
	$Mountainside.add_child(flock)
	_add_exterior_snow()
	_mount_player(opening_camera)
	add_child(_cues)
	_cues.ready_to_leave.connect(_arrive_at_station)
	_cues.setup(_player, _viewmodel, _sample_cable(RIDE_DISTANCE))
	var glass_snow := preload("res://scripts/world/gondola_window_snow.gd").new()
	glass_snow.name = "WindowSnow"
	_gondola.add_child(glass_snow)
	glass_snow.setup(_gondola)
	_start_cabin_sound()
	AudioManager.start_alpine_score(true)
	_previous_auto_accept_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_quit_opening)

func _mount_player(opening_camera: Camera3D) -> void:
	var starting_pose := _gondola.to_local(opening_camera.global_position)
	var starting_basis := _gondola.global_basis.inverse() * opening_camera.global_basis
	var starting_angles := starting_basis.get_euler()
	var player := PlayerController.new()
	player.name = "CabinPlayer"
	player.position = Vector3(starting_pose.x, CABIN_FLOOR_Y, starting_pose.z)
	player.rotation.y = starting_angles.y
	player.head_height = starting_pose.y - CABIN_FLOOR_Y
	player.body_radius = 0.20
	player.body_height = 1.60
	player.walk_speed = 1.05
	player.sprint_speed = player.walk_speed
	player.jump_velocity = 0.0
	player.platform_floor_layers = 0
	player.flashlight_available = false
	player.footsteps_enabled = false
	player.consume_cancel = true
	player.note_close_sfx = PAGE_TURN
	player.note_close_volume_db = -16.0

	var head := Node3D.new()
	head.name = "Head"
	head.position.y = player.head_height
	head.rotation.x = starting_angles.x
	player.add_child(head)
	opening_camera.get_parent().remove_child(opening_camera)
	opening_camera.name = "Camera3D"
	var look_basis := player.basis * head.basis
	opening_camera.transform = Transform3D(look_basis.inverse() * starting_basis, Vector3.ZERO)
	head.add_child(opening_camera)
	player.held_interactable = _make_ticket_interactable()
	_gondola.add_child(player)
	_player = player
	_viewmodel = _gondola.find_child("Gondola_Viewmodel", true, false) as Node3D
	if _viewmodel != null:
		_viewmodel.reparent(opening_camera)
		_viewmodel_scale = _viewmodel.scale
	_hud.bind_player(player)

func _physics_process(delta: float) -> void:
	if _player == null or _quitting or _arriving:
		return
	_elapsed += delta
	var progress := clampf(_elapsed / ride_duration_seconds, 0.0, 1.0)
	_gondola.position = _sample_cable(RIDE_DISTANCE * smoothstep(0.0, 1.0, progress))
	var haze := smoothstep(0.04, 0.75, progress)
	$DuskEnvironment.environment.fog_depth_begin = lerpf(101.0, 89.0, haze)
	_ridge_mist.density = lerpf(0.024, 0.041, haze)
	_drifting_snow.set_shader_parameter("density", lerpf(0.054, 0.074, haze))
	_retract_ticket_near_walls(delta)
	_cues.advance(delta, -_gondola.position.z, PYLON_DISTANCE, RIDE_DISTANCE)
	$DuskEnvironment.environment.background_energy_multiplier = lerpf(0.85, 0.64, haze)

func _add_ridge_mist() -> void:
	# A continuous layer over the west ridge leaves the lake and village in front.
	_ridge_mist = FogMaterial.new()
	_ridge_mist.density = 0.024
	_ridge_mist.edge_fade = 0.55
	_ridge_mist.albedo = Color(0.52, 0.63, 0.75)
	_ridge_mist.emission = Color(0.065, 0.097, 0.141)
	var veil := FogVolume.new()
	veil.name = "WestRidgeMist"
	veil.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	veil.position = Vector3(-153, -30, -52)
	veil.size = Vector3(122, 49, 268)
	veil.material = _ridge_mist
	$Mountainside.add_child(veil)

func _add_valley_squall() -> void:
	_drifting_snow = ShaderMaterial.new()
	_drifting_snow.shader = preload("res://shaders/alpine_drifting_snow.gdshader")
	_drifting_snow.set_shader_parameter("density", 0.054)
	var drift := FogVolume.new()
	drift.name = "ValleySnowSquall"
	drift.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	drift.position = Vector3(-129, -35, 76)
	drift.size = Vector3(246, 60, 137)
	drift.material = _drifting_snow
	$Mountainside.add_child(drift)

func _sample_cable(distance: float) -> Vector3:
	# Leave room between the cabin roof and the pylon's underside hardware.
	var pylon_clearance := 0.32 * (1.0 - smoothstep(2.0, 5.0, absf(distance - PYLON_DISTANCE)))
	if distance <= PYLON_DISTANCE:
		var along_span := (distance + 3.0) / (PYLON_DISTANCE + 3.0)
		var cable_height := lerpf(3.84, 2.96, along_span) - 4.4 * along_span * (1.0 - along_span)
		var departure_fraction := 3.0 / (PYLON_DISTANCE + 3.0)
		var opening_height := lerpf(3.84, 2.96, departure_fraction) - 4.4 * departure_fraction * (1.0 - departure_fraction)
		var clearance := lerpf(opening_height, 2.55, distance / PYLON_DISTANCE)
		return Vector3(lerpf(0.0, -0.25, distance / PYLON_DISTANCE), cable_height - clearance - pylon_clearance, -distance)
	var along_next_span := (distance - PYLON_DISTANCE) / 69.6
	var height := 2.90 + 9.0 * along_next_span - 2.1 * sin(PI * along_next_span) + 0.06
	return Vector3(-0.25 + 1.1 * along_next_span, height - 2.55 - pylon_clearance, -distance)

func _retract_ticket_near_walls(delta: float) -> void:
	if _viewmodel == null:
		return
	var camera := _player.get_camera()
	var start := camera.global_position
	var end := camera.to_global(Vector3(0.20, -0.27, -0.59))
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var fraction := 1.0
	if not hit.is_empty():
		var point: Vector3 = hit["position"]
		fraction = clampf((start.distance_to(point) - 0.065) / start.distance_to(end), 0.20, 1.0)
	var next_scale := _viewmodel_scale * fraction
	_viewmodel.scale = next_scale if fraction < 1.0 else _viewmodel.scale.lerp(next_scale, minf(delta * 12.0, 1.0))

func _arrive_at_station() -> void:
	_arriving = true
	AudioManager.fade_out_alpine_score(1.0)
	_spot_timer.stop()
	var fade := create_tween().set_parallel()
	fade.tween_property(_cabin_bed, "volume_db", -44.0, 0.95)
	fade.tween_property(_roof_creak, "volume_db", -44.0, 0.95)
	GameState.transition_to_scene(STATION_SCENE, "from_gondola", 1.0, 0.9)

func _make_ticket_interactable() -> Interactable:
	var ticket := _gondola.find_child("SM_Hero_Ticket", true, false) as MeshInstance3D
	if ticket == null:
		push_error("The gondola asset is missing its ticket mesh.")
		return null
	var bounds := ticket.get_aabb()
	var area := Interactable.new()
	area.name = "InspectTicket"
	area.position = bounds.get_center()
	area.collision_layer = 2
	area.collision_mask = 0
	area.monitoring = false
	area.is_note = true
	area.note_title = "ALPINE REFUGE"
	area.note_body = "23 JAN 1999\nASCENT\n0175"
	area.sfx_path = PAGE_TURN
	area.sfx_volume_db = -15.0
	area.set_story_flag = "read_gondola_ticket"
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3(0.10, 0.12, 0.03))
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	ticket.add_child(area)
	return area

func _start_cabin_sound() -> void:
	var loop := _cabin_bed.stream.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_cabin_bed.stream = loop
	_cabin_bed.play()
	_spot_timer.timeout.connect(_play_cabin_spot)
	_spot_timer.start(randf_range(14.0, 21.0))

func _play_cabin_spot() -> void:
	_roof_creak.play()

func _stop_cabin_sound() -> void:
	_spot_timer.stop()
	_cabin_bed.stop()
	_cues.voice.stop()
	_roof_creak.stop()
	AudioManager.stop_sfx(PAGE_TURN)

func _prepare_surfaces() -> void:
	prepare_cabin(_gondola)

static func prepare_cabin(model: Node3D) -> void:
	var prepared: Dictionary[BaseMaterial3D, ShaderMaterial] = {}
	var frost: BaseMaterial3D
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var instance := item as MeshInstance3D
		var mesh_name := String(instance.name)
		var exterior := (
			mesh_name.begins_with("Alpine_")
			or mesh_name.begins_with("SM_Alpine_")
			or mesh_name.begins_with("SM_Spruce_")
		)
		var viewmodel := mesh_name.begins_with("SM_Ticket_") or mesh_name == "SM_Hero_Ticket"
		var glass := mesh_name.ends_with("_Glass")
		if mesh_name == "SM_Exterior_Drifting_Snow_Frame":
			instance.hide()
			continue
		if exterior or viewmodel or glass:
			instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		else:
			instance.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		if glass:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for slot in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(slot) as BaseMaterial3D
			if glass and source != null:
				if frost == null:
					frost = source.duplicate() as BaseMaterial3D
					frost.albedo_color = Color(0.91, 0.95, 1.0, 0.64)
				instance.set_surface_override_material(slot, frost)
				continue
			if (
				source == null
				or source.albedo_texture == null
				or source.normal_texture == null
				or source.roughness_texture == null
			):
				continue
			if not prepared.has(source):
				prepared[source] = _surface_with_split_filtering(source)
			instance.set_surface_override_material(slot, prepared[source])

static func _surface_with_split_filtering(source: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = source.resource_name
	material.shader = CABIN_SURFACE
	material.set_shader_parameter("albedo_map", source.albedo_texture)
	material.set_shader_parameter("normal_map", source.normal_texture)
	material.set_shader_parameter("roughness_map", source.roughness_texture)
	material.set_shader_parameter("albedo_tint", source.albedo_color)
	material.set_shader_parameter("normal_depth", source.normal_scale)
	material.set_shader_parameter("metallic_factor", source.metallic)
	material.set_shader_parameter("roughness_weights", CHANNEL_WEIGHTS[source.roughness_texture_channel])
	if source.ao_enabled and source.ao_texture != null:
		material.set_shader_parameter("baked_occlusion", true)
		material.set_shader_parameter("occlusion_map", source.ao_texture)
	if source.emission_enabled:
		material.set_shader_parameter("emission_tint", source.emission)
		material.set_shader_parameter("emission_energy", source.emission_energy_multiplier)
	return material

func _add_exterior_snow() -> void:
	cabin_snow(_gondola,$Mountainside)

static func cabin_snow(model: Node3D, mountainside: Node3D = null) -> void:
	var shell := GPUParticlesCollisionBox3D.new()
	shell.name = "SnowCollisionShell"
	shell.position = Vector3(0, 1.10, -0.02)
	shell.size = Vector3(2.50, 2.36, 2.96)
	model.add_child(shell)

	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color(0.68, 0.77, 0.89, 0.86), Color(0.68, 0.77, 0.89, 0.0)])
	var flake_texture := GradientTexture2D.new()
	flake_texture.gradient = falloff
	flake_texture.fill = GradientTexture2D.FILL_RADIAL
	flake_texture.fill_from = Vector2(0.5, 0.5)
	flake_texture.fill_to = Vector2(0.5, 1.0)
	flake_texture.width = 16
	flake_texture.height = 16

	var flake := StandardMaterial3D.new()
	flake.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.albedo_texture = flake_texture
	var flake_mesh := QuadMesh.new()
	flake_mesh.size = Vector2(0.027, 0.051)
	flake_mesh.material = flake

	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(4.6, 4.5, 9.5)
	drift.direction = Vector3(1.0, -0.36, -0.22)
	drift.spread = 28.0
	drift.initial_velocity_min = 0.45
	drift.initial_velocity_max = 1.3
	drift.gravity = Vector3(0.14, -0.34, 0.0)
	drift.scale_min = 0.55
	drift.scale_max = 1.5
	drift.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

	var snow := GPUParticles3D.new()
	snow.name = "ExteriorSnow"
	snow.position = Vector3(-6.0, 2.4, -3.2)
	snow.amount = 420
	snow.lifetime = 5.2
	snow.preprocess = 5.2
	snow.fixed_fps = 30
	snow.visibility_aabb = AABB(Vector3(-12.0, -9.0, -10.0), Vector3(29.0, 17.0, 20.0))
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	snow.process_material = drift
	snow.draw_pass_1 = flake_mesh
	model.add_child(snow)
	if not mountainside:
		snow.amount = 275
		snow.position = Vector3(-4.,2.,-3.)
		return

	var spindrift := GPUParticles3D.new()
	spindrift.name = "WestSpindrift"
	spindrift.position = Vector3(-28, -10, 4)
	spindrift.amount = 310
	spindrift.lifetime = 5.0
	spindrift.preprocess = 5.0
	spindrift.fixed_fps = 30
	spindrift.visibility_aabb = AABB(Vector3(-45, -27, -42), Vector3(90, 60, 84))
	spindrift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spindrift.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var sweep := drift.duplicate() as ParticleProcessMaterial
	sweep.emission_box_extents = Vector3(18, 8, 24)
	sweep.direction = Vector3(0.36, -0.18, -1.0)
	sweep.spread = 14.0
	sweep.initial_velocity_min = 4.0
	sweep.initial_velocity_max = 8.0
	sweep.gravity = Vector3(0.4, -0.16, -0.36)
	spindrift.process_material = sweep
	var streak := QuadMesh.new()
	streak.size = Vector2(0.28, 0.077)
	var streak_material := flake.duplicate() as StandardMaterial3D
	streak_material.albedo_color = Color(0.82, 0.88, 0.95, 0.27)
	streak.material = streak_material
	spindrift.draw_pass_1 = streak
	mountainside.add_child(spindrift)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE and event.is_action_pressed("cancel_ui"):
		get_viewport().set_input_as_handled()
		_quit_opening()

func _quit_opening() -> void:
	if _quitting:
		return
	_quitting = true
	AudioManager.stop_alpine_score()
	_stop_cabin_sound()
	var tree := get_tree()
	await tree.create_timer(0.10).timeout
	tree.quit()

func _exit_tree() -> void:
	get_tree().auto_accept_quit = _previous_auto_accept_quit
	_stop_cabin_sound()
