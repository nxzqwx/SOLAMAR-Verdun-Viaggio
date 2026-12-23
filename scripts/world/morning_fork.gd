extends Node3D

const FORK := Vector3(1.65,.03,-5.55)
const END_LOOK := Vector2(-.50,.015)
@onready var player := $"../Player" as PlayerController
@onready var overlay := $"../TapeOverlay" as CanvasLayer
var shot: Tween
var bars: Array[ColorRect] = []
var waiting := false
var initial := Vector2.ZERO

func start(arrival: String) -> void:
	var ridge := preload("res://scripts/world/station_peaks.gd").new()
	ridge.rotation.y = 1.27
	ridge.scale = Vector3(.42,.54,.42)
	ridge.position.y = -4.
	add_child(ridge)
	add_child(preload("res://scripts/world/avalanche_debris.gd").new())
	if arrival == "from_tower":
		return
	if arrival == "at_fork":
		player.position = FORK
		player.set_look_angles(END_LOOK.x,END_LOOK.y)
		player.reset_physics_interpolation()
	else:
		player.set_look_angles(-.26,-.32)
	waiting = not GameState.saw_slide()

func _reveal() -> void:
	waiting = false
	$"../TrailBeacon".time = 0.
	initial = Vector2(wrapf(player.rotation.y,-PI,PI),player.get_node("Head").rotation.x)
	GameState.set_flag("saw_slide")
	AudioManager.play_sfx("res://assets/audio/sfx_gust.wav",-14.,.63,.63)
	GameState.save_dorm_checkpoint("storm_path")
	player.controls_locked = true
	overlay.get_node("CamcorderOSD").hide()
	overlay.get_node("MinimalHUD").hide()
	if player.has_node("Head/FlashlightMount"):
		player.get_node("Head/FlashlightMount").hide()
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.
		overlay.add_child(bar)
		bars.append(bar)
	_frame(0.)
	shot = create_tween()
	shot.tween_method(_frame,0.,7.,7.)
	shot.tween_callback(_finish)

func _frame(t: float) -> void:
	var turn := smoothstep(.0,2.38,t)
	var guide := smoothstep(3.35,6.65,t)
	var target := Vector3(-1.28,.25,-10.)-player.position
	var yaw := atan2(-target.x,-target.z)
	var heading := lerp_angle(initial.x,yaw,turn)
	player.set_look_angles(lerp_angle(heading,END_LOOK.x,guide),
		lerpf(lerpf(initial.y,-.21,turn),END_LOOK.y,guide)+.22*sin(PI*guide))
	var cam := player.get_camera()
	cam.fov = 58.-3.*turn*(1.-guide)
	var fraction := smoothstep(0.,.56,t)*.105*(1.-smoothstep(6.32,7.,t))
	bars[0].anchor_bottom = fraction
	bars[1].anchor_top = 1.-fraction

func _input(event: InputEvent) -> void:
	if shot and (event.is_action_pressed("interact") or event.is_action_pressed("cancel_ui")):
		get_viewport().set_input_as_handled()
		shot.kill()
		_finish()

func _finish() -> void:
	shot = null
	_frame(7.)
	for bar in bars:
		bar.queue_free()
	overlay.get_node("CamcorderOSD").show()
	overlay.get_node("MinimalHUD").show()
	if player.has_node("Head/FlashlightMount"):
		player.get_node("Head/FlashlightMount").show()
	player.controls_locked = false

func _process(_delta: float) -> void:
	if waiting and player.position.z <= -5.2 and not GameState.is_transitioning:
		_reveal()
