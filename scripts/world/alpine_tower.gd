extends "res://scripts/world/tower_weather.gd"

const OPEN := "tower_cabinet_open"
const FITTED := "tower_fuse_fitted"
const ACTIVE := "beacon_restarted"
const TRAIL := "res://scenes/alpine_storm_path.tscn"
const DOOR_PARTS := ["Louvers","KeyCylinder","LatchGrip","LidScrews"]
const HINGE_ANGLE := 2.13
const CABINET_YAW := -.41
@onready var player: PlayerController = $Player
var cabinet: Interactable
var fuse: MeshInstance3D
var motor: AudioStreamPlayer3D
var busy := false
var lock: Node3D

func _ready() -> void:
	var arrival := GameState.consume_pending_spawn_id()
	player.position = $Tower/From_Trail.position
	player.set_look_angles(0,0)
	if arrival == "from_dispatch":
		player.position = Vector3(.38,.035,-10.51)
	player.get_camera().fov = 60.0
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		var torch := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		torch.rotation_degrees = Vector3(-12,-5,0)
		torch.light_specular = .14
		torch.light_color = Color(.46,.45,.4)
		torch.light_volumetric_fog_energy = 0
		torch.spot_range = 12
	$TapeOverlay/CamcorderOSD.show_station_time("18:35")
	$TapeOverlay/MinimalHUD.bind_player(player)
	_materials()
	add_child(preload("res://scripts/world/tower_approach.gd").new())
	_start_weather()
	_soundscape()
	_interactions()
	var restored := GameState.has_flag(ACTIVE)
	fuse.visible = restored or GameState.has_flag(FITTED)
	if fuse.visible or GameState.has_flag(OPEN):
		_turn_key(PI/2)
		_swing(HINGE_ANGLE)
	if restored:
		_pull(1.)
		_ignite()
		$Wind.volume_db = -9
		motor.volume_db = -7
		_squall(.74)
	if GameState.has_flag("woke_in_dorm"):
		preload("res://scripts/world/refuge_dawn.gd").light($World,$Moon)
		var tracks := preload("res://scripts/world/passenger_tracks.gd")
		tracks.attach(self,tracks.Leg.DECK,GameState.has_flag("followed_passenger"))
		player.set_look_angles(PI if arrival == "from_dispatch" else 0.,-.27)
		if GameState.has_flag("followed_passenger"):
			$Wind.volume_db = -24.
			_squall(.06)
		else:
			_squall(.22)
		var tag := preload("res://scripts/world/service_key.gd").service_tag()
		tag.position = Vector3(.68,.94,-11.976)
		tag.scale *= 2.45
		add_child(tag)

func _materials() -> void:
	var cache := {}
	for part: MeshInstance3D in $Tower.find_children("*","MeshInstance3D",true,false):
		var wet := part.name.begins_with("SM_Tower_DeckBay") or part.name in ["SM_Tower_Landing","ServiceDoor","DoorSill","SM_Tower_WindowBay"]
		if not (part.name in DOOR_PARTS or part.name in ["Lever","LeverGrip"]):
			part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			var key := [source,wet]
			if not cache.has(key):
				cache[key] = _surface(source,wet)
			part.set_surface_override_material(i,cache[key])

func _surface(src: StandardMaterial3D, wet: bool) -> Material:
	var key := src.resource_name
	if not src.albedo_texture:
		var solid := src.duplicate() as StandardMaterial3D
		solid.resource_name = key
		solid.ao_light_affect = .67
		if key in ["Tower_Fittings_Solid_red","Tower_Fittings_Solid_core"]:
			solid.emission_enabled = true
			solid.emission = Color(1,.08,.04)
			solid.albedo_color = Color(.29,.044,.025)
			lenses.append(solid)
		return solid
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/tower_surface.gdshader")
	mat.set_shader_parameter("paint",src.albedo_texture)
	mat.set_shader_parameter("relief",src.normal_texture)
	mat.set_shader_parameter("rough",src.roughness_texture)
	mat.set_shader_parameter("baked",src.ao_texture)
	mat.set_shader_parameter("metal",src.metallic)
	mat.set_shader_parameter("depth",src.normal_scale)
	mat.set_shader_parameter("wet_mask",wet)
	mat.set_shader_parameter("window","_Glass_" in key)
	if "_Valley_" in key:
		mat.set_shader_parameter("brightness",1.24)
		mat.set_shader_parameter("snow_bounce",key.ends_with("_snow"))
	elif "_Zinc_" in key:
		mat.set_shader_parameter("brightness",1.23)
	return mat

func _soundscape() -> void:
	motor = AudioStreamPlayer3D.new()
	var hum := preload("res://assets/audio/amb_hut_hum.wav").duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = roundi(hum.mix_rate*hum.get_length())
	motor.stream = hum
	motor.unit_size = 5
	motor.volume_db = -20
	motor.pitch_scale = .78
	motor.position = Vector3(1.7,3.8,-6.2)
	add_child(motor)
	motor.play()
	var steel := AudioStreamPlayer3D.new()
	steel.stream = preload("res://assets/audio/sfx_metal_creak.wav")
	steel.volume_db = -14
	steel.unit_size = 4
	steel.position = Vector3(1.5,2,-7)
	add_child(steel)
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(func():
		steel.pitch_scale = randf_range(.92,1.05)
		steel.play()
		timer.start(randf_range(14,25))
	)
	timer.start(12)

func _interactions() -> void:
	# All moving parts share the hinge origin in the delivery mesh.
	for part in DOOR_PARTS:
		$Tower.get_node(part).reparent($Tower/RelayDoor)
	lock = Node3D.new()
	lock.position = $Tower/RelayKeyAim.position - $Tower/RelayDoor.position
	$Tower/RelayDoor.add_child(lock)
	$Tower/RelayDoor/KeyCylinder.reparent(lock)
	fuse = MeshInstance3D.new()
	fuse.name = "InstalledFuse"
	fuse.mesh = preload("res://assets/models/tower_Pickup_TowerFuse.res")
	add_child(fuse)
	fuse.position = $Tower/FuseAim.position
	fuse.rotation = Vector3(0,CABINET_YAW,PI/2)
	fuse.scale.x = 1.25
	var center: Vector3 = ($Tower/RelayKeyAim.position + $Tower/LeverAim.position)*.5
	cabinet = _spot("Relay",center,Vector3(.78,.93,.41))
	cabinet.rotation.y = CABINET_YAW
	cabinet.activated.connect(_use_relay)
	var hut := _spot("HutDoor",$Tower/HutDoorAim.position,Vector3(.98,2,.22))
	if GameState.has_flag("woke_in_dorm") and GameState.has_flag("taken_service_key"):
		hut.prompt_label = "ENTER SERVICE HUT"
		hut.sfx_path = "res://assets/audio/sfx_chapel_key.ogg"
		hut.sfx_volume_db = -17.
		hut.target_scene_path = "res://scenes/alpine_dispatch.tscn"
		hut.target_spawn_id = "from_tower"
	elif GameState.has_flag("woke_in_dorm"):
		hut.whisper_text = "The service key. The register said to check the station counter."
	else:
		hut.whisper_text = "The service hut is locked."
	var gate := Area3D.new()
	gate.name = "TrailTransition"
	gate.collision_layer = 0
	add_child(gate)
	gate.position = $Tower/Trail_Return.position
	_hit(gate,Vector3(2.4,3,.32))
	gate.body_entered.connect(func(body: Node3D):
		if body == player and not busy and not GameState.is_transitioning:
			create_tween().tween_property($Wind,"volume_db",-42.,.8)
			GameState.transition_to_scene(TRAIL,"from_tower",.85,.8)
	)

func _spot(label: String, at: Vector3, size: Vector3) -> Interactable:
	var spot := Interactable.new()
	spot.name = label
	spot.sfx_path = ""
	spot.collision_layer = 2
	spot.collision_mask = 0
	add_child(spot)
	spot.position = at
	_hit(spot,size)
	return spot

func _hit(area: Area3D, size: Vector3) -> void:
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	area.add_child(hit)

func _swing(angle: float) -> void:
	$Tower/RelayDoor.rotation.y = angle

func _turn_key(angle: float) -> void:
	lock.basis = Basis(Vector3.BACK.rotated(Vector3.UP,CABINET_YAW),angle)

func _pull(amount: float) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP,CABINET_YAW)
	for part in [$Tower/Lever,$Tower/LeverGrip]:
		part.basis = Basis(axis,amount*2.28)

func _use_relay() -> void:
	if busy or GameState.is_transitioning:
		return
	if running:
		GameState.request_whisper("The beacon is running.")
		return
	if not GameState.has_flag(OPEN) and not GameState.has_flag("taken_tower_key"):
		GameState.request_whisper("Locked. I need the tower key.")
		return
	if GameState.has_flag(OPEN) and not fuse.visible and not GameState.has_flag("taken_tower_fuse"):
		GameState.request_whisper("An empty fuse holder. There was a spare in the kitchen.")
		return
	busy = true
	player.controls_locked = true
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not GameState.has_flag(OPEN):
		AudioManager.play_sfx("res://assets/audio/sfx_chapel_key.ogg",-10)
		t.tween_method(_turn_key,0.,PI/2,.33)
		t.tween_callback(func(): AudioManager.play_sfx("res://assets/audio/sfx_metal_door.wav",-14))
		t.tween_method(_swing,0.,HINGE_ANGLE,.86)
		await t.finished
		GameState.set_flag(OPEN)
	elif not fuse.visible:
		fuse.position += Vector3.BACK.rotated(Vector3.UP,CABINET_YAW)*.26
		fuse.show()
		t.tween_property(fuse,"position",$Tower/FuseAim.position,.38)
		await t.finished
		AudioManager.play_sfx("res://assets/audio/sfx_flap_click.wav",-7,.81,.87)
		GameState.set_flag(FITTED)
	else:
		t.tween_method(_pull,0.,1.,.28)
		await t.finished
		await _restart()
		GameState.refuge_line("heard_tower_return",10,"That's it… I should get back to the lounge. I need somewhere to sleep.",5.2,3.0)
	player.controls_locked = false
	busy = false

func _ignite() -> void:
	set_beacon(true)
	motor.pitch_scale = 1.08

func _squall(strength: float) -> void:
	for flakes in layers:
		flakes.speed_scale = strength
		# Keep all emitters alive as the storm subsides.
		flakes.amount_ratio = minf(1.,strength*1.17)

func _bars(amount: float) -> void:
	$TapeOverlay/Top.anchor_bottom = amount
	$TapeOverlay/Bottom.anchor_top = 1.-amount

func _restart() -> void:
	AudioManager.play_sfx("res://assets/audio/sfx_pylon_clunk.wav",-5,.94,.96)
	var camera := player.get_camera()
	var toward := camera.global_position.direction_to($Tower/BeaconOrigin.global_position + Vector3(-1.3,-1.55,0))
	var yaw := player.rotation.y
	var pitch := player.get_node("Head").rotation.x as float
	var look := func(k: float):
		player.set_look_angles(lerp_angle(yaw,atan2(-toward.x,-toward.z),k),lerpf(pitch,asin(toward.y),k))
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(_bars,0.,.105,.48)
	t.parallel().tween_property($Wind,"volume_db",-12.,.48)
	t.tween_property(motor,"volume_db",-4.,.95)
	t.parallel().tween_method(_squall,1.,1.4,1.32)
	t.parallel().tween_method(look,0.,1.,1.32)
	t.tween_callback(func():
		rotating = false
		_ignite()
		GameState.set_flag(ACTIVE)
	)
	t.tween_interval(.68)
	t.tween_callback(func(): rotating = true)
	t.tween_property($Wind,"volume_db",-9.,1.75)
	t.parallel().tween_property(motor,"volume_db",-7.,1.75)
	t.parallel().tween_method(_squall,1.4,.74,1.75)
	t.tween_method(_bars,.105,0.,.57)
	await t.finished

func _exit_tree() -> void:
	$Wind.stop()
	if motor:
		motor.stop()
	AudioManager.stop_sfx(player.footstep_sfx)


