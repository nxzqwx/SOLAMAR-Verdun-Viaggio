extends Node

## Central runtime state and full Keyboard/Mouse + Gamepad InputMap setup for Solamar '99 — Cate Biani.

@warning_ignore("unused_signal")
signal flashlight_toggled(enabled: bool)
@warning_ignore("unused_signal")
signal vhs_mode_changed(mode: String)
@warning_ignore("unused_signal")
signal note_state_changed(is_open: bool, title: String, body: String)
@warning_ignore("unused_signal")
signal status_whisper_requested(text: String, duration: float)
signal gamepad_changed(active: bool)

var using_gamepad := false
var keyboard_slow_walk := false

func _input(event: InputEvent) -> void:
	var active := using_gamepad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > .2):
		active = true
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length_squared() > 4.):
		active = false
	set_gamepad_active(active)

func set_gamepad_active(active: bool) -> void:
	if active != using_gamepad:
		using_gamepad = active
		gamepad_changed.emit(active)

var flashlight_on: bool = false
var vhs_mode: String = "play" # "play" | "pause" | "rec" | "tracking"
var is_reading_note: bool = false
var is_transitioning: bool = false
var pending_spawn_id: String = ""
var station_time := ""
var station_day := 23
var dread_level: float = 0.0
var flags: Dictionary = {}

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween = null

func _ready() -> void:
	_setup_input_actions()
	_setup_fade_overlay()

func _setup_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "GlobalFadeLayer"
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func transition_to_scene(scene_path: String, spawn_id: String = "", fade_out_sec: float = 0.55,
		fade_in_sec: float = 0.75, lead_sec := 0.0, hold_sec := 0.0) -> void:
	if is_transitioning:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("GameState.transition_to_scene: missing scene " + scene_path)
		return
	is_transitioning = true
	pending_spawn_id = spawn_id
	close_note()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	if lead_sec > 0.:
		_fade_tween.tween_interval(lead_sec)
	_fade_tween.tween_property(_fade_rect, "color:a", 1.0, fade_out_sec)
	if hold_sec > 0.:
		_fade_tween.tween_interval(hold_sec)
	_fade_tween.tween_callback(_finish_scene_swap.bind(scene_path, fade_in_sec))

func _finish_scene_swap(scene_path: String, fade_in_sec: float) -> void:
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("Failed to change scene to " + scene_path + " err=" + str(err))
		is_transitioning = false
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_interval(0.10)
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, fade_in_sec)
	_fade_tween.tween_callback(_clear_transition_flag)

func _clear_transition_flag() -> void:
	is_transitioning = false

func consume_pending_spawn_id() -> String:
	var sid: String = pending_spawn_id
	pending_spawn_id = ""
	return sid

func set_flag(flag_name: String, value: bool = true) -> void:
	flags[flag_name] = value

func has_flag(flag_name: String) -> bool:
	var val: Variant = flags.get(flag_name, false)
	return bool(val)

func is_refuge_night() -> bool:
	# Pre-window checkpoints all start after the beacon repair.
	return not has_flag("woke_in_dorm") and (has_flag("first_dark") or has_flag("beacon_restarted"))

func saw_slide() -> bool:
	# Checkpoints from the first morning route used the old name.
	return has_flag("saw_slide") or has_flag("saw_fire_route")

func can_sleep() -> bool:
	return has_flag("beacon_restarted") and has_flag("read_storm_ledger") and not has_flag("woke_in_dorm") and station_day == 24 and station_time >= "02:47"

func toggle_flashlight() -> bool:
	flashlight_on = not flashlight_on
	flashlight_toggled.emit(flashlight_on)
	return flashlight_on

func open_note(title: String, body: String) -> void:
	is_reading_note = true
	note_state_changed.emit(true, title, body)

func close_note() -> void:
	if not is_reading_note:
		return
	is_reading_note = false
	note_state_changed.emit(false, "", "")

func request_whisper(text: String, duration: float = 3.2) -> void:
	status_whisper_requested.emit(text, duration)

func _setup_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("keyboard_move", [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT])
	_ensure_key_action("toggle_slow_walk", [KEY_CAPSLOCK])
	_ensure_key_action("sprint", [KEY_SHIFT])
	_ensure_key_action("jump", [KEY_SPACE])
	_ensure_key_action("interact", [KEY_E])
	_ensure_key_action("flashlight", [KEY_F])
	_ensure_key_action("cancel_ui", [KEY_ESCAPE, KEY_TAB, KEY_BACKSPACE])

	# Mouse button bindings (Left click interacts cleanly in addition to E)
	_add_mouse_button("interact", MOUSE_BUTTON_LEFT)
	_add_mouse_button("flashlight", MOUSE_BUTTON_RIGHT)

	# Movement and look use radial deadzones via Input.get_vector.
	_add_joy_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0, 0.16)
	_add_joy_axis("move_backward", JOY_AXIS_LEFT_Y, 1.0, 0.16)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0, 0.16)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0, 0.16)

	_ensure_action("look_left")
	_ensure_action("look_right")
	_ensure_action("look_up")
	_ensure_action("look_down")
	_add_joy_axis("look_left", JOY_AXIS_RIGHT_X, -1.0, 0.14)
	_add_joy_axis("look_right", JOY_AXIS_RIGHT_X, 1.0, 0.14)
	_add_joy_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0, 0.14)
	_add_joy_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0, 0.14)

	_add_joy_button("sprint", JOY_BUTTON_LEFT_STICK)
	_add_joy_button("jump", JOY_BUTTON_A)
	_add_joy_axis("jump", JOY_AXIS_TRIGGER_RIGHT, 1.0, 0.45)
	_add_joy_button("interact", JOY_BUTTON_X)
	_add_joy_button("flashlight", JOY_BUTTON_Y)
	_add_joy_button("flashlight", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_button("cancel_ui", JOY_BUTTON_B)

func _ensure_action(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

func _ensure_key_action(action_name: String, keys: Array[int]) -> void:
	_ensure_action(action_name)
	for k: int in keys:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = k as Key
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)

func _add_mouse_button(action_name: String, btn: MouseButton) -> void:
	_ensure_action(action_name)
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = btn
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

func _add_joy_axis(action_name: String, axis: JoyAxis, axis_val: float, deadzone: float) -> void:
	_ensure_action(action_name)
	InputMap.action_set_deadzone(action_name, deadzone)
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = axis_val
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

func _add_joy_button(action_name: String, btn: JoyButton) -> void:
	_ensure_action(action_name)
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = btn
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

# This checkpoint is enabled by the menu only. Standalone previews never write a save.
const DORM_SAVE := "user://alpine_dorm_v1.json"
var checkpoint_path := ""

func save_dorm_checkpoint(room: String, spawn := "") -> void:
	if checkpoint_path.is_empty() or not has_flag("beacon_restarted"):
		return
	var file := FileAccess.open(checkpoint_path + ".tmp", FileAccess.WRITE)
	if not file:
		push_warning("Could not write refuge checkpoint")
		return
	file.store_string(JSON.stringify({"room":room,"flags":flags,"time":station_time,
		"day":station_day,"light":flashlight_on,"spawn":spawn}))
	file.flush()
	if file.get_error() != OK:
		push_warning("Incomplete refuge checkpoint")
		return
	file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(checkpoint_path+".tmp"),ProjectSettings.globalize_path(checkpoint_path)) != OK:
		push_warning("Could not replace refuge checkpoint")

func read_dorm_checkpoint() -> Dictionary:
	if checkpoint_path.is_empty() or not FileAccess.file_exists(checkpoint_path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(checkpoint_path))
	if not data is Dictionary or data.get("room") not in ["lounge","dorm","library","ticket_lobby","storm_path","cable_tower","dispatch"]:
		return {}
	if not data.get("flags") is Dictionary or data.flags.get("beacon_restarted") != true:
		return {}
	if data.room in ["ticket_lobby","storm_path","cable_tower","dispatch"] and data.flags.get("woke_in_dorm") != true:
		return {}
	if data.room == "dispatch" and data.flags.get("taken_service_key") != true:
		return {}
	if not data.get("time") is String or not data.get("light") is bool:
		return {}
	var day = data.get("day",23)
	if typeof(day) not in [TYPE_INT,TYPE_FLOAT] or (day != 23 and day != 24):
		return {}
	var time: String = data.time
	if not time.is_empty():
		var clock := RegEx.create_from_string("^(?:[01][0-9]|2[0-3]):[0-5][0-9]$")
		if not clock.search(time):
			return {}
	return data

func resume_dorm() -> void:
	var data := read_dorm_checkpoint()
	if data.is_empty() or is_transitioning:
		return
	flags = data.flags
	station_time = data.time
	station_day = int(data.get("day",23))
	flashlight_on = data.light
	var spawn := "from_lounge" if data.room == "dorm" else ("from_dorm" if has_flag("dorm_gate_open") else "from_kitchen")
	if data.room == "library":
		spawn = "from_dorm"
	elif data.room == "ticket_lobby":
		spawn = "from_kitchen"
	elif data.room == "storm_path":
		spawn = "at_fork"
	elif data.room == "cable_tower":
		spawn = "from_trail"
	elif data.room == "dispatch":
		spawn = "from_tower"
	elif data.room == "dorm" and data.get("spawn") in ["from_library","beside_bunk"]:
		spawn = data.spawn
	transition_to_scene("res://scenes/alpine_%s.tscn" % data.room,spawn)

# Keep the timer, voice and caption above the scene fade so immediate travel is safe.
func refuge_line(flag: String, number: int, words: String, seconds: float, delay := 0.0) -> void:
	if has_flag(flag):
		return
	set_flag(flag)
	if delay > 0:
		await get_tree().create_timer(delay,false).timeout
	var layer := preload("res://scripts/ui/refuge_subtitles.gd").new()
	add_child(layer)
	var label := layer.label
	label.text = words
	var path := "res://assets/audio/voiceline%d.mp3" % number
	if ResourceLoader.exists(path):
		var voice := AudioStreamPlayer.new()
		layer.add_child(voice)
		voice.stream = load(path)
		# Keep the tower line above the wind and the gate whisper quieter.
		voice.volume_db = 3.0 if number == 10 else 1.5
		voice.play()
		if voice.playing:
			var minimum := seconds
			await voice.finished
			seconds = maxf(.2,minimum-voice.stream.get_length())
	var tween := layer.create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(label,"modulate:a",0.,.32)
	tween.tween_callback(layer.queue_free)



