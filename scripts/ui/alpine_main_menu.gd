extends Control

const GONDOLA := "res://scenes/alpine_gondola_start.tscn"

@onready var _start: Button = %StartGame
@onready var _quit: Button = %Quit
var _stick_direction := 0
var _options: Array[Button] = []

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start.pressed.connect(_start_game)
	_quit.pressed.connect(_quit_game)
	if GameState.checkpoint_path.is_empty():
		GameState.checkpoint_path = GameState.DORM_SAVE
	if not GameState.read_dorm_checkpoint().is_empty():
		var resume := _start.duplicate(0) as Button
		resume.name = "Continue"
		resume.text = "  Continue"
		$Content.add_child(resume)
		$Content.move_child(resume,_start.get_index())
		resume.focus_neighbor_bottom = NodePath("../StartGame")
		_start.focus_neighbor_top = NodePath("../Continue")
		_quit.focus_neighbor_bottom = NodePath("../Continue")
		resume.pressed.connect(func():
			if not GameState.is_transitioning:
				AudioManager.stop_alpine_score()
				GameState.resume_dorm()
		)
		_options.append(resume)
	_options.append_array([_start,_quit])
	_options[0].grab_focus()
	get_viewport().gui_focus_changed.connect(_highlight)
	GameState.gamepad_changed.connect(_device_changed)
	_device_changed(GameState.using_gamepad)
	AudioManager.start_alpine_score(false)

func _device_changed(_active: bool) -> void:
	_highlight(get_viewport().gui_get_focus_owner())

func _highlight(focused: Control) -> void:
	# Don't let a parked mouse highlight a second row over the pad selection.
	for option in _options:
		option.remove_theme_stylebox_override("normal")
		option.remove_theme_stylebox_override("hover")
		if GameState.using_gamepad:
			var style := option.get_theme_stylebox("focus" if option == focused else "normal")
			option.add_theme_stylebox_override("normal",style)
			option.add_theme_stylebox_override("hover",style)

func _input(event: InputEvent) -> void:
	# Consume these before GUI navigation so a single tilt moves exactly one row.
	var step := 0
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		get_viewport().set_input_as_handled()
		if absf(event.axis_value) < .24:
			_stick_direction = 0
		var direction := int(signf(event.axis_value))
		if absf(event.axis_value) < .52 or direction == _stick_direction:
			return
		_stick_direction = direction
		step = _stick_direction
	elif event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_A]:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			return
		if event.button_index != JOY_BUTTON_A:
			step = -1 if event.button_index == JOY_BUTTON_DPAD_UP else 1
	else:
		return
	if GameState.is_transitioning or _start.disabled:
		return
	GameState.set_gamepad_active(true)
	var index := _options.find(get_viewport().gui_get_focus_owner())
	if index < 0:
		_options[0].grab_focus()
	elif step != 0:
		_options[posmod(index + step,_options.size())].grab_focus()
	else:
		_options[index].pressed.emit()

func _start_game() -> void:
	if GameState.is_transitioning:
		return
	_start.disabled = true
	_quit.disabled = true
	GameState.flags.clear()
	GameState.keyboard_slow_walk = false
	GameState.station_time = ""
	GameState.station_day = 23
	GameState.flashlight_on = false
	GameState.dread_level = 0.
	GameState.transition_to_scene(GONDOLA, "", 0.6, 0.65)

func _quit_game() -> void:
	_start.disabled = true
	_quit.disabled = true
	AudioManager.stop_alpine_score()
	await get_tree().create_timer(0.10).timeout
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_transitioning:
		return
	var button := get_viewport().gui_get_focus_owner()
	if not button:
		_start.grab_focus()
		return
	if event.is_action_pressed("move_forward"):
		button.get_node(button.focus_neighbor_top).grab_focus()
	elif event.is_action_pressed("move_backward"):
		button.get_node(button.focus_neighbor_bottom).grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


