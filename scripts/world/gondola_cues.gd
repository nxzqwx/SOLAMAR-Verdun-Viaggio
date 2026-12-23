extends Node

signal ready_to_leave

enum Cue { TICKET, VILLAGE, WIND, PYLON, STATION }
const LINES := [
	preload("res://assets/audio/voiceline1.mp3"),
	preload("res://assets/audio/voiceline2.mp3"),
	preload("res://assets/audio/voiceline3.mp3"),
	preload("res://assets/audio/voiceline4.mp3"),
	preload("res://assets/audio/voiceline5.mp3")
]
const GAINS := [3.0, 2.0, 3.0, 5.0, 0.0]
const RUSTLE := preload("res://assets/audio/sfx_ticket_rustle.wav")
const CLUNK := preload("res://assets/audio/sfx_pylon_clunk.wav")
const CREAK := preload("res://assets/audio/sfx_metal_creak.wav")
const APRON := preload("res://scenes/alpine_station_apron.tscn")

var player: PlayerController
var camera: Camera3D
var cabin: Node3D
var hand: Node3D
var sleeve: Node3D
var cuff: Transform3D
var thumb: Node3D
var ticket: MeshInstance3D
var lamp: OmniLight3D
var snow: GPUParticles3D
var flood := OmniLight3D.new()
var door := preload("res://scripts/world/gondola_props.gd").new()
var voice := AudioStreamPlayer.new()
var focus := Interactable.new()
var village: Vector3
var village_window: AABB
var rest_camera: Transform3D
var rest_fov: float
var rest_hand: Basis
var rest_thumb: Vector3
var bars: Array[ColorRect] = []
var queue: Array[int] = []
var triggered := {}
var speaking := -1
var zoom := 0.0
var lift := 0.0
var pocket := 0.0
var pocket_started := false
var arrival_view := 0.0
var rub := 0.0
var gust := -1.0
var jolt := -1.0
var braking := -1.0
var stopped := false
var announced := false
var opening := false
var under_roof := false
var approach_distance: float

func setup(actor: PlayerController, model: Node3D, stop: Vector3) -> void:
	player = actor
	camera = player.get_camera()
	cabin = player.get_parent()
	hand = model
	sleeve = hand.find_child("SM_Ticket_Hand_Sleeve", true, false)
	cuff = sleeve.transform
	thumb = hand.find_child("SM_Ticket_Thumb", true, false)
	ticket = hand.find_child("SM_Hero_Ticket", true, false)
	rest_camera = camera.transform
	rest_hand = hand.basis.orthonormalized()
	rest_thumb = thumb.position
	rest_fov = camera.fov
	lamp = cabin.get_node("CabinLamp")
	snow = cabin.get_node("ExteriorSnow")
	var town := get_parent().get_node("Mountainside/Alpine_Valley_Village") as MeshInstance3D
	village = town.to_global(town.get_aabb().get_center())
	var glass := cabin.find_child("SM_Left_Side_Glass", true, false) as MeshInstance3D
	village_window = cabin.global_transform.affine_inverse() * glass.global_transform * glass.get_aabb()
	cabin.add_child(door)
	door.mount_door(cabin)
	_build_approach(stop)
	add_child(voice)
	voice.finished.connect(_finish_line)
	focus.sfx_path = ""
	focus.monitoring = false
	focus.collision_layer = 0
	add_child(focus)
	focus.activated.connect(_request.bind(Cue.VILLAGE))
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	for bottom in [false, true]:
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.anchor_top = float(bottom)
		bar.anchor_bottom = float(bottom)
		layer.add_child(bar)
		bars.append(bar)
	var fade := ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var intro := create_tween()
	intro.tween_property(fade, "modulate:a", 0.0, 0.8)
	intro.tween_callback(fade.queue_free)
	intro.tween_interval(0.35)
	intro.tween_callback(_request.bind(Cue.TICKET))

func _build_approach(stop: Vector3) -> void:
	var apron := APRON.instantiate() as Node3D
	apron.set("approach_only", true)
	for label in ["Player", "Environment", "DuskSky", "TapeOverlay", "Mountainside"]:
		apron.get_node(label).free()
	apron.position = stop + Vector3(0, 0.024, -7.95)
	get_parent().add_child(apron)
	approach_distance = -apron.position.z - 9.0 # Second crossbeam, inside the shelter.
	flood.light_color = Color(1.0, 0.74, 0.43)
	flood.light_energy = 0.0
	flood.omni_range = 5.2
	flood.position = Vector3(0, 2.0, 6.25)
	apron.add_child(flood)

func _request(cue: int) -> void:
	if triggered.has(cue):
		return
	triggered[cue] = true
	queue.append(cue)
	_next()

func _next() -> void:
	if speaking != -1 or queue.is_empty():
		return
	speaking = queue.pop_front()
	voice.stream = LINES[speaking]
	voice.volume_db = GAINS[speaking]
	AudioManager.duck_alpine_score(true)
	voice.play()
	preload("res://scripts/ui/refuge_subtitles.gd").new().follow(voice,speaking+1)
	match speaking:
		Cue.TICKET:
			_spot(RUSTLE, -12, 0.94)
			var inspect := create_tween().set_trans(Tween.TRANS_SINE)
			inspect.tween_property(self, "lift", 1.0, 0.85)
			inspect.tween_property(self, "rub", 1.0, 0.38)
			inspect.tween_property(self, "rub", 0.0, 0.48)
		Cue.VILLAGE:
			player.controls_locked = true
			GameState.close_note()
			_spot(preload("res://assets/audio/sfx_bell_distant.wav"), -27, 0.84)
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "zoom", 1.0, 1.15)
		Cue.STATION:
			GameState.close_note()
			player.controls_locked = true
			_pocket_ticket()
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "arrival_view", 1.0, 1.28)

func _pocket_ticket() -> void:
	if pocket_started:
		return
	pocket_started = true
	GameState.close_note()
	var inspect := player.held_interactable
	player.held_interactable = null
	if is_instance_valid(inspect):
		inspect.queue_free()
	_spot(RUSTLE, -11, 0.85)
	door.fold(ticket)
	var tuck := create_tween().set_trans(Tween.TRANS_SINE)
	tuck.tween_interval(0.38)
	tuck.tween_property(self, "pocket", 1.0, 0.9)
	tuck.tween_callback(hand.hide)

func _finish_line() -> void:
	AudioManager.duck_alpine_score(false)
	match speaking:
		Cue.TICKET:
			await create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "lift", 0.0, 0.62).finished
		Cue.VILLAGE:
			await create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "zoom", 0.0, 0.84).finished
			_pocket_ticket()
			player.controls_locked = false
		Cue.PYLON:
			if not triggered.has(Cue.VILLAGE):
				_pocket_ticket()
		Cue.STATION:
			announced = true
	speaking = -1
	_next()

func advance(delta: float, distance: float, tower: float, end: float) -> void:
	if distance >= 13.5 and gust < 0:
		gust = 0
		_spot(preload("res://assets/audio/sfx_gust.wav"), 3)
		_spot(CREAK, -14, 0.87)
	if gust >= 0 and gust < 5:
		gust += delta
		if gust >= 1.2 and not triggered.has(Cue.WIND):
			_spot(preload("res://assets/audio/sfx_flap_click.wav"), -25)
			_request(Cue.WIND)
	if distance >= tower and jolt < 0:
		jolt = 0
		_spot(CLUNK, 2.0, 1.0, true)
	if jolt >= 0 and jolt < 1:
		jolt += delta
		if jolt >= 0.68:
			_request(Cue.PYLON)
	if distance >= approach_distance and not under_roof:
		under_roof = true
		_spot(CLUNK, -10, 1.46, true)
		_request(Cue.STATION)
	if under_roof:
		flood.light_energy = 4.8 * smoothstep(approach_distance, end, distance)
	if distance >= end - 0.08 and braking < 0:
		braking = 0
		_spot(preload("res://assets/audio/sfx_brake_hiss.wav"), -1)
	if distance >= end and not stopped:
		stopped = true
		_spot(CLUNK, -12, 0.83, true)
	if stopped:
		braking += delta
		if announced and braking >= 0.52 and not opening:
			_open()
	_pose()
	var available := triggered.has(Cue.TICKET) and not triggered.has(Cue.VILLAGE) and not under_roof
	player.focus_interactable = focus if available and _looking_at_village() else null

func _looking_at_village() -> bool:
	var eye := camera.global_position
	var forward := -camera.global_basis.z.normalized()
	# A small target over the lit houses keeps the surrounding slopes out of focus.
	var to_village := village - eye
	var depth := to_village.dot(forward)
	if depth <= 0.0 or (to_village - forward * depth).length_squared() > 25.0:
		return false
	var cabin_eye := cabin.to_local(eye)
	var cabin_forward := cabin.global_basis.inverse() * forward
	if cabin_forward.x >= -0.001:
		return false
	var window_distance := (village_window.get_center().x - cabin_eye.x) / cabin_forward.x
	var through := cabin_eye + cabin_forward * window_distance
	return window_distance > 0.0 and village_window.grow(0.035).has_point(through)

func _open() -> void:
	opening = true
	_spot(preload("res://assets/audio/sfx_metal_door.wav"), -6, 0.91)
	var slide := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Release the panel onto the exterior track before it passes the sidelight.
	slide.tween_property(door, "position:z", -0.32, 0.28)
	slide.tween_property(door, "position:x", -1.06, 1.14)
	slide.tween_interval(0.48)
	slide.tween_callback(func(): ready_to_leave.emit())

func _spot(clip: AudioStream, db: float, pitch := 1.0, overhead := false) -> void:
	var sound: Node = AudioStreamPlayer3D.new() if overhead else AudioStreamPlayer.new()
	if overhead:
		sound.position = Vector3(0, 2.17, -0.15)
		sound.unit_size = 1.6
	cabin.add_child(sound)
	sound.stream = clip
	sound.volume_db = db
	sound.pitch_scale = pitch
	sound.finished.connect(sound.queue_free)
	sound.play()

func _pose() -> void:
	var wind := smoothstep(0.0, 1.15, gust) * (1.0 - smoothstep(1.2, 4.8, gust))
	var sway := wind * sin(gust * 3.75)
	snow.speed_scale = 1.0 + wind * 2.4
	var impact := 0.0
	if jolt >= 0 and jolt < 0.68:
		impact = sin(jolt * 59) * exp(-jolt * 6)
		if jolt > 0.20:
			impact += sin((jolt - 0.20) * 63) * exp(-(jolt - 0.20) * 8)
		lamp.light_energy = 0.06 if jolt < 0.09 or (jolt > 0.19 and jolt < 0.32) else 1.05
	else:
		lamp.light_energy = 1.05
	if stopped:
		impact += sin(braking * 21) * exp(-braking * 5) * 0.7
	camera.transform = rest_camera
	if zoom > 0:
		var eye := cabin.to_global(Vector3(-0.88, 1.47, 0.32))
		var shot := Transform3D(Basis.looking_at(village - eye), eye)
		camera.global_transform = camera.global_transform.interpolate_with(shot, zoom)
	if arrival_view > 0.0:
		# Ease toward the front window even if the player was facing backwards.
		var target := cabin.to_global(Vector3(0, 1.45, 0.58))
		var front := Transform3D(Basis(Vector3.RIGHT, -0.07), target)
		camera.global_transform = camera.global_transform.interpolate_with(front, arrival_view)
	camera.rotate_object_local(Vector3.BACK, 0.054 * sway + 0.022 * impact)
	camera.rotate_object_local(Vector3.RIGHT, 0.039 * impact)
	camera.position.y += impact * 0.036
	camera.fov = rest_fov * lerpf(1.0, 0.86, zoom)
	bars[0].anchor_bottom = 0.115 * zoom
	bars[1].anchor_top = 1.0 - 0.115 * zoom
	var brace := maxf(0, 1.0 - absf(jolt - 0.18) / 0.50) if jolt >= 0 else 0.0
	var size := hand.scale
	var tilt := Basis.from_euler(Vector3(-0.09 * lift, 0.11 * lift, 0.054 * lift - 0.06 * sway))
	hand.basis = (tilt * rest_hand).scaled_local(size)
	hand.position = (Vector3(0.002, 0.084, 0.068) * lift + Vector3(0.014 * sway, -0.37 * zoom - 0.065 * brace - 0.58 * pocket, 0)) * size.x
	# Extend only the forearm below the cuff so the raised wrist stays attached.
	var anchor := Vector3(0, -0.084, 0)
	sleeve.basis = cuff.basis.scaled_local(Vector3(1, 1 + 0.75 * lift, 1))
	sleeve.position = cuff * anchor - sleeve.basis * anchor
	thumb.position = rest_thumb + thumb.basis * Vector3(-0.003 * brace, rub * 0.005 + brace * 0.002, 0)

