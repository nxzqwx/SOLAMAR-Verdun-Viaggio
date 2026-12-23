extends Node3D
# A second walker leads only as far as the repaired lamp.
enum Leg { STATION, TRAIL, DECK }
const PATHS := [
	[Vector3(0,0,.7),Vector3(-1,0,3.9),Vector3(-2,0,5),Vector3(-4.2,0,4.6),Vector3(-5.6,0,3.15),Vector3(-6.19,0,1.3)],
	[Vector3.ZERO,Vector3(.95,0,-2),Vector3(1.65,0,-5),Vector3(1.5,0,-6.6),Vector3(2.2,0,-8.35),Vector3(3.92,0,-8.45),Vector3(4.55,0,-11),Vector3(5.5,0,-15),Vector3(6.16,0,-18.5)],
	[Vector3(-.25,0,0),Vector3(-.17,0,-4),Vector3(.08,0,-7.35)]
]
var leg: int
var prints: Array[MeshInstance3D] = []
var next := 0
var beat := .16
var clock := 0.
var mist := ShaderMaterial.new()
var drift := FogVolume.new()
var wash := OmniLight3D.new()
var step := AudioStreamPlayer3D.new()
var returning := false
@onready var walker := $"../Player" as PlayerController

static func attach(scene: Node3D, section: int, already_walked: bool) -> void:
	var tracks := new()
	tracks.name = "PassengerTracks"
	tracks.leg = section
	tracks.returning = already_walked
	scene.add_child(tracks)

func _ready() -> void:
	drift.size = Vector3(36,12,36)
	var noise := FastNoiseLite.new()
	noise.frequency = .016
	noise.fractal_octaves = 3
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.noise = noise
	mist.shader = preload("res://shaders/avalanche_mist.gdshader")
	mist.set_shader_parameter("clouds",texture)
	mist.set_shader_parameter("across",Vector3.LEFT if leg == Leg.STATION else Vector3.FORWARD)
	drift.material = mist
	add_child(drift)
	wash.light_color = Color("#ff2815")
	wash.omni_range = 4.2
	wash.light_energy = 0.
	wash.light_volumetric_fog_energy = 0.
	add_child(wash)
	step.stream = preload("res://assets/audio/sfx_tower_step.ogg") if leg == Leg.DECK else preload("res://assets/audio/sfx_step_snow.wav")
	step.volume_db = -19. if leg == Leg.DECK else -24.
	step.unit_size = 3.8
	step.max_db = step.volume_db
	step.max_polyphony = 4
	add_child(step)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var trail := Curve3D.new()
	for point in PATHS[leg]:
		trail.add_point(point)
	var boot := PlaneMesh.new()
	boot.size = Vector2(.255,.415)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/last_passenger.gdshader")
	surface.set_shader_parameter("steel",leg == Leg.DECK)
	boot.material = surface
	var length := trail.get_baked_length()
	var distance := 1.65
	while distance < length:
		var side := 1. if prints.size()%2 else -1.
		var at := trail.sample_baked(distance)
		var heading := (trail.sample_baked(distance+.12)-trail.sample_baked(distance-.12)).normalized()
		at += heading.cross(Vector3.UP)*side*.118
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*4.,at+Vector3.DOWN*5.)
		ray.exclude = [walker.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.normal.y > .65:
			var mark := MeshInstance3D.new()
			mark.mesh = boot
			mark.position = hit.position + Vector3.UP*.012
			mark.basis = Basis.looking_at(heading.slide(hit.normal),hit.normal).rotated(hit.normal,-side*.092)
			mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mark)
			mark.visible = returning
			if returning:
				mark.set_instance_shader_parameter("weight",1.)
			prints.append(mark)
		distance += .72+.036*sin(distance*4.)
	if returning:
		next = prints.size()

func _process(delta: float) -> void:
	clock += delta
	var foot := walker.global_position
	drift.position = foot
	var across := Vector3.LEFT if leg == Leg.STATION else Vector3.FORWARD
	var sweep := fposmod(clock+1.6,7.6)*3.4-10.
	var strength := .82+.42*sin(clock*1.16)
	if leg == Leg.TRAIL:
		strength *= 1.6-.8*smoothstep(8.,18.,-foot.z)
	elif leg == Leg.DECK:
		strength *= 1.-smoothstep(2.,7.,-foot.z)
		sweep = 30.
	mist.set_shader_parameter("sweep",sweep)
	mist.set_shader_parameter("ground",foot.y)
	mist.set_shader_parameter("wind",clock*3.2)
	mist.set_shader_parameter("strength",strength)
	wash.position = foot+across*sweep+Vector3.UP*1.1
	wash.light_energy = 2.8*(1.-smoothstep(5.,9.,absf(sweep)))
	if next >= prints.size() or GameState.is_transitioning:
		return
	beat -= delta
	var mark := prints[next]
	var distance := mark.position.distance_to(foot)
	if (beat > 0. and distance > 1.65) or distance > 5.2:
		return
	if walker.controls_locked and leg == Leg.TRAIL and next >= 8:
		return
	mark.show()
	var appear := create_tween()
	appear.tween_method(func(v: float): mark.set_instance_shader_parameter("weight",v),0.,1.,.18)
	step.position = mark.position
	# Use the softer heel in the recording. Keep the player's louder crunch distinct.
	step.pitch_scale = (.81 if leg == Leg.DECK else 1.04)+.065*sin(next*2.7)
	step.play(0. if leg == Leg.DECK else .69)
	next += 1
	beat = .245 if leg != Leg.DECK else .275
	if distance < 2.45:
		beat = .15
	if leg == Leg.STATION and next < 4:
		beat = .37
	if leg == Leg.DECK and next == prints.size():
		GameState.set_flag("followed_passenger")
		GameState.save_dorm_checkpoint("cable_tower")
		var wind := $"../Wind" as AudioStreamPlayer
		create_tween().tween_property(wind,"volume_db",-24.,1.55)
		get_parent()._squall(.06)
