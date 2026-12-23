extends CharacterBody3D
class_name PlayerController

## Grounded 1999 Neo-PSX first-person controller with full KB/Mouse + Gamepad parity,
## hitch-free concentric-cookie flashlight with sway lag, footstep cadence, and diegetic raycast interaction.

@warning_ignore("unused_signal")
signal hover_changed(active: bool, prompt_text: String)

@export var walk_speed: float = 2.45
@export var sprint_speed: float = 3.80
@export var acceleration: float = 11.0
@export var deceleration: float = 13.0
@export var jump_velocity: float = 4.1
@export var mouse_sensitivity: float = 0.0022
@export var gamepad_look_speed: float = 2.15
@export var head_height: float = 1.56
@export var interact_reach: float = 2.65
@export var capture_mouse_on_ready: bool = true
@export var stationary_view: bool = false
@export var body_radius: float = 0.34
@export var body_height: float = 1.72
@export var flashlight_available: bool = true
@export var footstep_sfx: String = ""
@export var footsteps_enabled := true
@export var footstep_volume_db := -11.0
@export var consume_cancel: bool = false
@export var note_close_sfx: String = "res://assets/audio/sfx_paper_rustle.wav"
@export var note_close_volume_db: float = -9.0

var controls_locked := false
var focus_interactable: Interactable
var held_interactable: Interactable = null

var _head: Node3D = null
var _camera: Camera3D = null
var _interact_ray: RayCast3D = null
var _flashlight_mount: Node3D = null
var _flashlight: SpotLight3D = null
var _station_hand: Node3D
var _hand_rest: Vector3
var _hand_motion: Tween
var _beam_probe: RayCast3D
const STATION_BEAM := 16.0
# The hand is drawn as if the camera had this FOV (the lobby, where the torch is first picked up),
# so it keeps one size and place on screen whatever FOV a scene or cutscene uses.
const VIEWMODEL_FOV := 72.0
var _viewmodel_frame: Node3D
var _viewmodel_pivot: Node3D
var _hand_fill: OmniLight3D

var _pitch: float = 0.0
var _bob_phase: float = 0.0
var _step_dist_acc: float = 0.0
var _current_target: Interactable = null
var _flash_sway_pitch: float = 0.0
var _flash_sway_yaw: float = 0.0
var _gravity: float = 9.8
var _rest_yaw: float = 0.0
var _rest_pitch: float = 0.0

func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.28
	floor_stop_on_slope = true
	max_slides = 6

	_ensure_rig()
	if stationary_view:
		_rest_yaw = rotation.y
		_rest_pitch = _head.rotation.x
		_pitch = _rest_pitch
		collision_layer = 0
		collision_mask = 0
	elif flashlight_available:
		_pitch = _head.rotation.x
		_sync_flashlight(GameState.flashlight_on)
		if not GameState.flashlight_toggled.is_connected(_sync_flashlight):
			GameState.flashlight_toggled.connect(_sync_flashlight)
	else:
		_pitch = _head.rotation.x

	if capture_mouse_on_ready and not DisplayServer.get_name().to_lower().contains("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ensure_rig() -> void:
	var col: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null and not stationary_view:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = body_radius
		cap.height = body_height
		col.shape = cap
		col.position = Vector3(0.0, body_height * 0.5, 0.0)
		add_child(col)

	_head = get_node_or_null("Head") as Node3D
	if _head == null:
		_head = Node3D.new()
		_head.name = "Head"
		_head.position = Vector3(0.0, head_height, 0.0)
		add_child(_head)

	_camera = _head.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = 64.5
		_camera.near = 0.05
		_camera.far = 85.0
		_head.add_child(_camera)
	_camera.current = true

	_interact_ray = _camera.get_node_or_null("InteractRay") as RayCast3D
	if _interact_ray == null:
		_interact_ray = RayCast3D.new()
		_interact_ray.name = "InteractRay"
		_interact_ray.target_position = Vector3(0.0, 0.0, -interact_reach)
		_interact_ray.collide_with_areas = true
		_interact_ray.collide_with_bodies = false
		_interact_ray.collision_mask = 2
		_camera.add_child(_interact_ray)

	if stationary_view or not flashlight_available:
		return

	_flashlight_mount = _head.get_node_or_null("FlashlightMount") as Node3D
	if _flashlight_mount == null:
		_flashlight_mount = Node3D.new()
		_flashlight_mount.name = "FlashlightMount"
		_flashlight_mount.position = Vector3(0.22, -0.18, -0.20)
		_head.add_child(_flashlight_mount)

	_flashlight = _flashlight_mount.get_node_or_null("FlashlightSpot") as SpotLight3D
	if _flashlight == null:
		_flashlight = SpotLight3D.new()
		_flashlight.name = "FlashlightSpot"
		# Always visible = true (toggle light_energy only so toggling never hitches!)
		_flashlight.visible = true
		_flashlight.light_color = Color(1.0, 0.94, 0.82)
		_flashlight.light_energy = 0.0
		_flashlight.light_indirect_energy = 1.4
		_flashlight.light_volumetric_fog_energy = 1.8
		_flashlight.spot_range = 18.0
		_flashlight.spot_attenuation = 1.25
		_flashlight.spot_angle = 32.0
		_flashlight.spot_angle_attenuation = 0.65
		_flashlight.shadow_enabled = true
		_flashlight.shadow_bias = 0.03
		_flashlight.shadow_blur = 1.3
		_flashlight.light_projector = _generate_flashlight_cookie()
		_flashlight_mount.add_child(_flashlight)

func equip_station_flashlight(torch: MeshInstance3D) -> void:
	flashlight_available = true
	_ensure_rig()
	if not GameState.flashlight_toggled.is_connected(_sync_flashlight):
		GameState.flashlight_toggled.connect(_sync_flashlight)
	var hand := preload("res://assets/models/station_flashlight_grip.glb").instantiate() as Node3D
	_station_hand = hand
	hand.name = "StationFlashlightViewmodel"
	hand.get_node("StationFlashlight").free()
	var barrel := MeshInstance3D.new()
	barrel.mesh = torch.mesh
	barrel.position = Vector3(.149,-.278,-.486)
	hand.add_child(barrel)
	for part: MeshInstance3D in hand.find_children("*","MeshInstance3D",true,false):
		if part != barrel:
			# Roll the wrist around the barrel, keeping the thumb over the switch.
			var roll := Basis(Vector3.BACK,deg_to_rad(9))
			part.transform = Transform3D(roll,barrel.position - roll * barrel.position) * part.transform
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = 2
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as BaseMaterial3D
			if mat:
				var local := mat.duplicate() as BaseMaterial3D
				local.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				local.vertex_color_use_as_albedo = false
				if part != barrel:
					local.emission_enabled = false
					local.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Wool_BC.png")
					local.uv1_triplanar = true
					local.uv1_scale = Vector3.ONE * 12.0
					local.albedo_color = Color(.39,.40,.45) if part.name != &"Sleeve" else Color(.77,.68,.52)
					local.roughness = .86
					local.metallic = 0.0
				part.set_surface_override_material(i,local)
	_flashlight_mount.position = Vector3(.071,-.125,-.245)
	_flashlight.position = Vector3(-.028,.078,.116)
	_flashlight.rotation_degrees = Vector3(-6,1,0)
	_flashlight.light_color = Color(1,.985,.94)
	_flashlight.light_cull_mask &= ~2
	_beam_probe = RayCast3D.new()
	_beam_probe.target_position = Vector3.FORWARD * 3.0
	_beam_probe.collision_mask = 1
	_beam_probe.add_exception(self)
	_flashlight.add_child(_beam_probe)
	_flashlight.spot_range = 28
	_flashlight.spot_attenuation = .86
	_flashlight.spot_angle = 35
	_flashlight.spot_angle_attenuation = .42
	_flashlight.light_volumetric_fog_energy = .32
	_flashlight.light_indirect_energy = .25
	# The hand lives under the camera in a frame that cancels the scene FOV; the pivot follows the mount's sway.
	_viewmodel_frame = Node3D.new()
	_viewmodel_frame.name = "ViewmodelFrame"
	_camera.add_child(_viewmodel_frame)
	_viewmodel_pivot = Node3D.new()
	_viewmodel_pivot.name = "ViewmodelPivot"
	_viewmodel_frame.add_child(_viewmodel_pivot)
	_viewmodel_pivot.add_child(hand)
	# A little reflected snow light keeps the bezel and knuckles readable at night.
	var bounce := OmniLight3D.new()
	_hand_fill = bounce
	bounce.light_cull_mask = 2
	bounce.light_color = Color(.72,.81,1)
	bounce.light_energy = .23
	bounce.light_indirect_energy = 0
	bounce.light_volumetric_fog_energy = 0
	bounce.omni_range = .48
	bounce.position = Vector3(-.12,.19,-.06)
	_viewmodel_pivot.add_child(bounce)
	_sync_viewmodel()
	hand.scale = Vector3.ONE * .48
	hand.rotation_degrees = Vector3(6,13,0)
	_hand_rest = -(hand.basis * barrel.position)
	hand.visible = GameState.flashlight_on
	hand.position = _hand_rest if hand.visible else _hand_rest + Vector3.DOWN * .16
	_flashlight.light_energy = STATION_BEAM if GameState.flashlight_on else 0.0

func get_camera() -> Camera3D:
	return _camera

## Tints the small light that only falls on the hand (snow bounce outdoors, hearth glow indoors).
func set_hand_fill(color: Color, energy: float) -> void:
	if _hand_fill:
		_hand_fill.light_color = color
		_hand_fill.light_energy = energy

func _process(_delta: float) -> void:
	_sync_viewmodel()

func _sync_viewmodel() -> void:
	if _viewmodel_frame == null:
		return
	# Screen position is x / (z * tan(fov/2)); scaling camera-space x and y by the FOV ratio keeps it fixed.
	var k := tan(deg_to_rad(_camera.fov) * 0.5) / tan(deg_to_rad(VIEWMODEL_FOV) * 0.5)
	_viewmodel_frame.scale = Vector3(k, k, 1.0)
	_viewmodel_pivot.transform = _flashlight_mount.transform
	# Hidden with the mount, and while a cutscene has moved the camera off the head.
	_viewmodel_frame.visible = _flashlight_mount.is_visible_in_tree() and _camera.position.length_squared() < 1e-6

func set_look_angles(yaw_rad: float, pitch_rad: float) -> void:
	rotation.y = yaw_rad
	_pitch = clampf(pitch_rad, deg_to_rad(-82.0), deg_to_rad(82.0))
	if _head != null:
		_head.rotation.x = _pitch

func _generate_flashlight_cookie() -> Texture2D:
	var res: int = 128
	var img: Image = Image.create(res, res, false, Image.FORMAT_RGBA8)
	var half: float = float(res) * 0.5
	for y: int in range(res):
		for x: int in range(res):
			var dx: float = (float(x) - half + 0.5) / half
			var dy: float = (float(y) - half + 0.5) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = clampf(1.0 - smoothstep(0.18, 0.58, r), 0.0, 1.0)
			var spill: float = clampf(1.0 - smoothstep(0.45, 0.96, r), 0.0, 1.0) * 0.34
			# Subtle classic 1999 incandescent parabolic reflector ring
			var ring: float = exp(-pow((r - 0.66) * 14.0, 2.0)) * 0.14
			var val: float = clampf(core * 0.86 + spill + ring, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)

func _sync_flashlight(enabled: bool) -> void:
	if _flashlight == null:
		return
	_flashlight.light_energy = (STATION_BEAM if _station_hand else 4.2) if enabled else 0.0
	if not _station_hand:
		return
	if _hand_motion:
		_hand_motion.kill()
	_station_hand.show()
	var target := _hand_rest if enabled else _hand_rest + Vector3.DOWN * .16
	_hand_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hand_motion.tween_property(_station_hand,"position",target,.30 if enabled else .21)
	if not enabled:
		_hand_motion.tween_callback(_station_hand.hide)

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or GameState.is_transitioning:
		return
	if event.is_action_pressed("toggle_slow_walk") and not stationary_view and not GameState.is_reading_note:
		GameState.keyboard_slow_walk = not GameState.keyboard_slow_walk
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not GameState.is_reading_note:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_apply_look(mm.relative * mouse_sensitivity)
		_flash_sway_yaw = clampf(_flash_sway_yaw - mm.relative.x * 0.0005, -0.09, 0.09)
		_flash_sway_pitch = clampf(_flash_sway_pitch - mm.relative.y * 0.0005, -0.09, 0.09)

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not GameState.is_reading_note:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if stationary_view or consume_cancel:
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("cancel_ui"):
		if GameState.is_reading_note:
			_close_note()
			if stationary_view or consume_cancel:
				get_viewport().set_input_as_handled()
				return
		elif event is not InputEventJoypadButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if stationary_view or consume_cancel:
				get_viewport().set_input_as_handled()
				return

	if not stationary_view and flashlight_available and event.is_action_pressed("flashlight") and not GameState.is_reading_note:
		GameState.toggle_flashlight()
		AudioManager.play_sfx("res://assets/audio/sfx_flap_click.wav", -8.0, 0.96, 1.04)

	if event.is_action_pressed("interact"):
		if GameState.is_reading_note:
			_close_note()
		elif is_instance_valid(_current_target):
			_current_target.interact()
		elif is_instance_valid(held_interactable):
			held_interactable.interact()

func _physics_process(delta: float) -> void:
	if stationary_view:
		if controls_locked or GameState.is_reading_note or GameState.is_transitioning:
			_update_hover(null)
		else:
			_update_gamepad_look(delta)
			_refresh_hover()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if controls_locked or GameState.is_reading_note or GameState.is_transitioning:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		move_and_slide()
		_update_hover(null)
		return

	# Gamepad right-stick smooth look
	_update_gamepad_look(delta)

	var movement := _stick_response(Input.get_vector("move_left", "move_right", "move_forward", "move_backward"), .45)
	var speed := walk_speed
	if Input.is_action_pressed("sprint"):
		speed = sprint_speed
	elif GameState.keyboard_slow_walk and Input.is_action_pressed("keyboard_move"):
		speed *= .5
	var target := transform.basis * Vector3(movement.x, 0., movement.y) * speed
	var rate := acceleration if not movement.is_zero_approx() else deceleration
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	move_and_slide()

	# Subtle grounded head-bob & footstep foley
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.01:
		_bob_phase += delta * horiz_speed * 3.1
		if footsteps_enabled:
			_step_dist_acc += horiz_speed * delta
		if footsteps_enabled and _step_dist_acc >= 1.48:
			_step_dist_acc = 0.0
			var step_sfx := footstep_sfx
			if step_sfx.is_empty():
				step_sfx = "res://assets/audio/sfx_step_stair.wav" if global_position.z < -14.2 else "res://assets/audio/sfx_step_wetcobble.wav"
			AudioManager.play_sfx(step_sfx, footstep_volume_db, 0.90, 1.12)
		var stride := smoothstep(0., walk_speed, horiz_speed)
		var bob_y: float = sin(_bob_phase) * 0.022 * stride
		var bob_x: float = cos(_bob_phase * 0.5) * 0.012 * stride
		_head.position.y = lerpf(_head.position.y, head_height + bob_y, minf(1.0, delta * 12.0))
		_head.position.x = lerpf(_head.position.x, bob_x, minf(1.0, delta * 12.0))
	else:
		_head.position.y = lerpf(_head.position.y, head_height, minf(1.0, delta * 10.0))
		_head.position.x = lerpf(_head.position.x, 0.0, minf(1.0, delta * 10.0))

	# Smooth handheld flashlight sway lag
	_flash_sway_yaw = lerpf(_flash_sway_yaw, 0.0, minf(1.0, delta * 7.5))
	_flash_sway_pitch = lerpf(_flash_sway_pitch, 0.0, minf(1.0, delta * 7.5))
	if _flashlight_mount != null:
		_flashlight_mount.rotation.y = _flash_sway_yaw
		_flashlight_mount.rotation.x = _flash_sway_pitch
		if _beam_probe and GameState.flashlight_on:
			var reach := 3.0
			if _beam_probe.is_colliding():
				reach = _beam_probe.global_position.distance_to(_beam_probe.get_collision_point())
			_flashlight.light_energy = lerpf(1.05, STATION_BEAM, smoothstep(.55, 2.85, reach))

	# Diegetic raycast hover check
	_refresh_hover()

func _stick_response(axis: Vector2, curve: float) -> Vector2:
	# Input.get_vector has already removed the center deadzone. Allow for
	# sticks that stop just short of the rim, preserving diagonal direction.
	var magnitude := minf(axis.length() / .97, 1.)
	return axis.normalized() * lerpf(magnitude, magnitude * magnitude, curve)

func _update_gamepad_look(delta: float) -> void:
	var look_vec := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look_vec.length_squared() > 0.0001:
		var motion := _stick_response(look_vec,.68) * gamepad_look_speed * delta
		_apply_look(motion)
		_flash_sway_yaw = clampf(_flash_sway_yaw - motion.x*.22,-.09,.09)
		_flash_sway_pitch = clampf(_flash_sway_pitch - motion.y*.22,-.09,.09)

func _apply_look(motion: Vector2) -> void:
	if stationary_view:
		rotation.y = _rest_yaw + clampf(rotation.y - motion.x - _rest_yaw, deg_to_rad(-26.0), deg_to_rad(26.0))
		_pitch = _rest_pitch + clampf(_pitch - motion.y - _rest_pitch, deg_to_rad(-18.0), deg_to_rad(18.0))
	else:
		rotation.y -= motion.x
		_pitch = clampf(_pitch - motion.y, deg_to_rad(-82.0), deg_to_rad(82.0))
	_head.rotation.x = _pitch

func _close_note() -> void:
	GameState.close_note()
	AudioManager.play_sfx(note_close_sfx, note_close_volume_db, 0.88, 0.96)

func _refresh_hover() -> void:
	_interact_ray.force_raycast_update()
	var hit: Object = _interact_ray.get_collider()
	if is_instance_valid(focus_interactable):
		_update_hover(focus_interactable)
	elif hit is Interactable:
		_update_hover(hit as Interactable)
	else:
		_update_hover(null)

func _update_hover(target: Interactable) -> void:
	if target == _current_target:
		return
	_current_target = target
	if _current_target != null:
		hover_changed.emit(true, _current_target.prompt_label)
	else:
		hover_changed.emit(false, "")
