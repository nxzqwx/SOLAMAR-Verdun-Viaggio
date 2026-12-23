extends Node3D

const Opening := preload("res://scripts/world/alpine_gondola_start.gd")
const MENU := "res://scenes/alpine_main_menu.tscn"
@export var audio_enabled := true
var elapsed := 0.
var door := preload("res://scripts/world/gondola_props.gd").new()
var beacon := SpotLight3D.new()
var shaft := ShaderMaterial.new()
var lens := StandardMaterial3D.new()
var title := HBoxContainer.new()
var credit: Label
var wind: AudioStreamPlayer
var rollers: AudioStreamPlayer
var score: AudioStreamPlayer
@onready var car: Node3D = $Gondola
@onready var eye: Camera3D = $Gondola/Eye

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	AudioManager.stop_alpine_score()
	$TapeOverlay/CamcorderOSD.show_station_time("06:40",24)
	car.find_child("Gondola_Viewmodel",true,false).hide()
	for part in car.find_children("*","MeshInstance3D",true,false):
		if part.name.begins_with("SM_Alpine_") or part.name.begins_with("Alpine_") or part.name.begins_with("SM_Spruce_"):
			part.hide()
	Opening.prepare_cabin(car)
	Opening.cabin_snow(car)
	var snow := preload("res://scripts/world/gondola_window_snow.gd").new()
	car.add_child(snow)
	snow.setup(car)
	car.add_child(door)
	door.mount_door(car)
	eye.make_current()
	var land := preload("res://scripts/world/descent_landscape.gd").new()
	add_child(land)
	land.handrail(car)
	$Sun.look_at(Vector3(1,-1.25,.06))
	$Tower.find_child("HaulCables",true,false).hide()
	for part in ["LowerSlope","SnowFence","Scree"]:
		$Tower.find_child(part,true,false).hide()
	lens.emission_enabled = true
	lens.emission = Color(1,.018,.006)
	lens.albedo_color = Color(.4,.02,.01)
	$Tower.find_child("FresnelLens",true,false).material_override = lens
	var amber := StandardMaterial3D.new()
	amber.emission_enabled = true
	amber.emission = Color(1,.56,.21)
	amber.emission_energy_multiplier = 2.
	$Tower.find_child("HutGlass",true,false).material_override = amber
	add_child(beacon)
	beacon.position = $Tower.to_global(Vector3(.82,4.54,-7.4))
	beacon.light_color = Color(1.,.04,.01)
	beacon.light_energy = 42.
	beacon.spot_range = 21.
	beacon.spot_angle = 19.
	var haze := FogVolume.new()
	haze.size = Vector3(22,16,22)
	haze.position = beacon.position
	shaft.shader = preload("res://shaders/tower_beacon.gdshader")
	shaft.set_shader_parameter("origin",beacon.position)
	shaft.set_shader_parameter("drift",preload("res://assets/textures/station_apron/T_StormClouds.png"))
	haze.material = shaft
	add_child(haze)
	$TapeOverlay.add_child(title)
	title.add_theme_constant_override("separation",19)
	for letter in "SOLAMAR":
		title.add_child(_title(letter,52,0))
	credit = _title("Verdun Viaggio",23,4)
	$TapeOverlay.add_child(credit)
	var center := get_viewport().get_visible_rect().size*.5
	title.position = center - title.get_combined_minimum_size()*.5 + Vector2(0,-33)
	credit.position = center - credit.get_combined_minimum_size()*.5 + Vector2(2,40)
	if audio_enabled:
		wind = _sound(preload("res://assets/audio/amb_breeze_village.wav"),-15.)
		rollers = _sound(preload("res://assets/audio/amb_cabin_interior.wav"),-22.,true)
	_pose(0.)

func _title(words: String,size: int,tracking: int) -> Label:
	var label := Label.new()
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.spacing_glyph = tracking
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("e7ddca"))
	label.text = words
	return label

func _sound(stream: AudioStream,db: float,loop := false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = stream
	if stream is AudioStreamWAV:
		var clip := stream.duplicate() as AudioStreamWAV
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		player.stream = clip
	player.volume_db = db
	player.play()
	return player

func _mix(previous: float,t: float) -> void:
	wind.volume_db = -15.-58.*smoothstep(.5,2.4,t)
	rollers.volume_db = -22.+9.*smoothstep(1.7,4.,t)-63.*smoothstep(35.9,37.5,t)
	if previous < .48 and t >= .48:
		_sound(preload("res://assets/audio/sfx_brake_hiss.wav"),-21.)
	if previous < 2.1 and t >= 2.1:
		_sound(preload("res://assets/audio/sfx_pylon_clunk.wav"),-19.)
	if previous < 12. and t >= 12.:
		score = _sound(preload("res://assets/audio/ost_alpine_descent.ogg"),-28.)
	if score:
		score.volume_db = -10.-20.*(1.-smoothstep(12.,12.8,t))-65.*smoothstep(29.,34.,t)

func _process(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	if audio_enabled:
		_mix(previous,elapsed)
	_pose(elapsed)
	if elapsed >= 46.:
		set_process(false)
		GameState.transition_to_scene(MENU,"",.01,1.)

func _pose(t: float) -> void:
	door.position = Vector3(1.06*(1.-smoothstep(.42,1.81,t)),0,-.32*(1.-smoothstep(1.8,2.16,t)))
	var run := maxf(t-2.,0.)
	var d := 1.32*(run*run/4. if run<2. else run-1.)
	var turn := smoothstep(10.3,17.4,t)
	car.position = Vector3(-d,-.11*d+.035*sin(t*1.35),0)
	car.rotation.z = .012*sin(t*1.17)+.038*sin(run*3.)*exp(-run*.66)
	eye.position = Vector3(-.12+.50*smoothstep(2.,7.,t),1.43,-1.04).lerp(Vector3(.094,1.43,-.24),turn)
	eye.rotation = Vector3(lerpf(.147+.183*smoothstep(2.,6.,t),-.081,turn),lerpf(.46-1.46*smoothstep(2.,9.5,t),1.746,turn),-.018*turn)
	var angle := TAU*smoothstep(6.,12.,t)-PI
	beacon.rotation = Vector3(-.43,PI+angle,0)
	shaft.set_shader_parameter("axis",-beacon.global_basis.z)
	lens.emission_energy_multiplier = .52+14.*pow(maxf(0.,cos(angle-.88)),22.)
	$TapeOverlay/Black.color.a = smoothstep(30.,36.,t)
	var end := 1.-smoothstep(43.6,45.9,t)
	# Reserve the full word's width so the first letter stays put.
	for i in title.get_child_count():
		var start := 36. + i*.39
		title.get_child(i).modulate.a = smoothstep(start,start+.36,t)
	title.modulate.a = end
	credit.modulate.a = smoothstep(39.,40.8,t)*end
