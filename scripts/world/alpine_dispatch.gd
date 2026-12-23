extends Node3D

const PRESS := preload("res://scripts/world/lobby_ticket_press.gd")
const BOOK := Vector3(0,.965,-2.69)
const RUSTLE := "res://assets/audio/sfx_ticket_rustle.wav"
const CLICK := "res://assets/audio/sfx_flap_click.wav"
const PULL := .98
@onready var player: PlayerController = $Player
@onready var osd: CamcorderOSD = $TapeOverlay/CamcorderOSD
var hand: Node3D
var ticket: MeshInstance3D
var enclosed: MeshInstance3D
var lever: Interactable
var register: Interactable
var busy := false
var rpm := 1.65

func _ready() -> void:
	GameState.consume_pending_spawn_id()
	_surfaces()
	$Lamp.look_at(Vector3(-.09,.92,-2.67))
	$Window.look_at(Vector3(-.28,1.08,-2.65))
	player.position = Vector3(-.58,.018,-.53)
	player.set_look_angles(-.26,-.175)
	player.get_camera().fov = 66.
	if GameState.has_flag("taken_flashlight"):
		var office := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(office.get_node("Pickup_RefugeFlashlight"))
		office.free()
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.light_color = Color(.22,.20,.16)
		beam.spot_range = 4.
	osd.show_station_time("05:58",24)
	$TapeOverlay/MinimalHUD.bind_player(player)
	var hum := preload("res://assets/audio/amb_hut_hum.wav").duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = roundi(hum.mix_rate*hum.get_length())
	$Hum.stream = hum
	$Hum.play()
	_walls()
	_ledger()
	var exit := _spot("TowerDoor",Vector3(-.625,1.,-.01),Vector3(.98,2.1,.16),"RETURN TO TOWER")
	exit.target_scene_path = "res://scenes/alpine_cable_tower.tscn"
	exit.target_spawn_id = "from_dispatch"
	exit.sfx_path = "res://assets/audio/sfx_metal_door.wav"
	exit.sfx_volume_db = -21.
	lever = _spot("Departure",Vector3(.59,1.185,-2.73),Vector3(.35,.5,.5),"DEPARTURE LEVER")
	register = _spot("Dispatch",BOOK,Vector3(.55,.16,.41),"READ DISPATCH LOG")
	lever.activated.connect(_use_lever)
	register.activated.connect(_read)
	if GameState.has_flag("service_car_ready"):
		$Room/DepartureLever.rotation.x = PULL
		_set_running()
	elif GameState.has_flag("compared_tickets"):
		lever.prompt_label = "PULL LEVER"
	GameState.save_dorm_checkpoint("dispatch")

func _surfaces() -> void:
	var cache := {}
	$Room/PendantBulb.material_override = StandardMaterial3D.new()
	for part: MeshInstance3D in $Room.get_children():
		if part.name not in [&"Flywheel",&"DepartureLever"]:
			part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		for i in part.mesh.get_surface_count():
			var src := part.mesh.surface_get_material(i) as StandardMaterial3D
			var key := src.resource_name.trim_prefix("Dispatch_")
			if part.name == &"DispatchBook" and key == "ceramic":
				var leaves := ShaderMaterial.new()
				leaves.shader = preload("res://shaders/dispatch_paper.gdshader")
				leaves.set_shader_parameter("pages",preload("res://assets/models/library_BC_Library_Shared_Paper_paper.png"))
				leaves.set_shader_parameter("grain",preload("res://assets/models/library_T_Paper_N.png"))
				part.set_surface_override_material(i,leaves)
				continue
			var kind := key
			if key == "rib":
				kind = "Floor" if part.name == &"Floor" else ("Beam" if part.name in [&"Desk",&"Rafters"] else "Boards")
			elif key in ["steel","flange","iron","bolt","enamel","band"]:
				kind = "Brass" if key == "band" else "Metal"
			var group := key+kind
			if not cache.has(group):
				var mat := src.duplicate() as StandardMaterial3D
				mat.roughness = .83
				if kind != key:
					var base := "res://assets/textures/ticket_lobby/T_"+kind
					mat.albedo_texture = load(base+"_BC.png")
					mat.normal_enabled = true
					mat.normal_texture = load(base+"_N.png")
					mat.normal_scale = .38
					mat.roughness_texture = load(base+"_R.png")
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					mat.albedo_color = Color.WHITE if key == "rib" else src.albedo_color.lightened(.18)
					if key == "enamel":
						mat.albedo_color = Color("#558482")
					if key == "band" or key == "bolt":
						mat.metallic = .46
						mat.roughness = .48
				elif key == "core":
					mat.emission_enabled = true
					mat.emission = Color(1.,.51,.19)
					mat.emission_energy_multiplier = 4.5
				cache[group] = mat
			part.set_surface_override_material(i,cache[group])
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/lobby_glass.gdshader")
	glass.set_shader_parameter("ridge",preload("res://assets/textures/ticket_lobby/T_Ridge.png"))
	glass.set_shader_parameter("frost",preload("res://assets/textures/ticket_lobby/T_Frost_BC.png"))
	$Room/Ice.material_override = glass
	$Room/Ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _walls() -> void:
	var shell := StaticBody3D.new()
	add_child(shell)
	for pair in [
		[Vector3(0,-.08,-1.6),Vector3(3.2,.16,3.4)],
		[Vector3(0,1.3,0),Vector3(3.2,2.6,.12)],
		[Vector3(0,1.3,-3.22),Vector3(3.2,2.6,.12)],
		[Vector3(-1.5,1.3,-1.6),Vector3(.12,2.6,3.2)],
		[Vector3(1.5,1.3,-1.6),Vector3(.12,2.6,3.2)],
		[Vector3(-1.16,.65,-1.55),Vector3(.76,1.35,1.)],
		[Vector3(1.32,1.2,-1.36),Vector3(.46,2.4,1.66)],
		[Vector3(.12,.48,-2.77),Vector3(2.46,.96,.91)],
		[Vector3(.61,.43,-.14),Vector3(.82,.86,.27)]]:
		_box(shell,pair[0],pair[1])

func _box(body: CollisionObject3D,center: Vector3,size: Vector3) -> void:
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	hit.position = center
	body.add_child(hit)

func _spot(label: String,at: Vector3,size: Vector3,prompt: String) -> Interactable:
	var area := Interactable.new()
	area.name = label
	area.position = at
	area.collision_layer = 2
	area.collision_mask = 0
	area.prompt_label = prompt
	area.sfx_path = ""
	add_child(area)
	_box(area,Vector3.ZERO,size)
	return area

func _ink(words: String,at: Vector3,size: float,colour: Color,flat := true) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 60
	label.pixel_size = size/60.
	label.outline_size = 0
	label.modulate = colour
	label.shaded = not flat
	label.position = at
	if flat:
		label.rotation.x = -PI/2
	add_child(label)

func _ledger() -> void:
	var ink := Color("#201913")
	var red := Color("#7d291c")
	_ink("24 January 1987   ·   06:40",Vector3(-.121,.959,-2.843),.0156,red)
	_ink("Last passenger down.",Vector3(-.122,.959,-2.813),.0145,ink)
	_ink("Service car returned empty.",Vector3(-.122,.959,-2.788),.014,ink)
	_ink("Ticket enclosed.",Vector3(-.122,.959,-2.763),.014,ink)
	_ink("VERDUN    /    SERVICE",Vector3(.125,.959,-2.844),.0138,ink)
	_ink("DISPATCH    •    24",Vector3(.125,.959,-2.816),.011,red)
	_ink("DEPARTURE",Vector3(.59,1.002,-2.548),.021,ink)
	_ink("GONDOLA   /   SERVICE",Vector3(.816,1.705,-2.912),.052,Color("#ffe3b1"),false)
	_ink("A",Vector3(.59,1.87,-2.848),.045,ink,false)
	_ink("V",Vector3(1.04,1.87,-2.848),.045,ink,false)
	_ink("VERDUN   ·   LINE  2",Vector3(-.78,1.988,-2.994),.042,ink,false)
	_ink("SERVICE",Vector3(-.78,1.723,-2.994),.032,red,false)
	var paper := ShaderMaterial.new()
	hand = PRESS.make_ticket_hand(paper)
	paper.set_shader_parameter("punched",true)
	paper.set_shader_parameter("reflectance",.35)
	hand.name = "PassengerHand"
	add_child(hand)
	ticket = hand.get_node("SM_Hero_Ticket")
	ticket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	enclosed = MeshInstance3D.new()
	enclosed.name = "EnclosedTicket"
	enclosed.mesh = ticket.mesh
	enclosed.material_override = paper
	enclosed.rotation.x = -PI/2
	enclosed.position = Vector3(-.12,.962,-2.649)
	add_child(enclosed)
	hand.rotation = Vector3(-PI/2,0.,0.)
	hand.hide()

func _process(delta: float) -> void:
	$Room/Flywheel.rotate_x(delta*rpm)

func _bars(amount: float) -> void:
	$TapeOverlay/Top.anchor_bottom = amount
	$TapeOverlay/Bottom.anchor_top = 1.-amount
	osd.position.y = -amount*get_viewport().get_visible_rect().size.y

func _read() -> void:
	if busy:
		return
	if GameState.has_flag("compared_tickets"):
		GameState.open_note("24 JANUARY 1987     06:40","Last passenger down.\nService car returned empty.\nTicket enclosed.")
		return
	busy = true
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	var mount := player.get_node_or_null("Head/FlashlightMount") as Node3D
	if mount:
		mount.hide()
	var camera := player.get_camera()
	var original := camera.transform
	var close := Transform3D(Basis.IDENTITY,Vector3(0.,1.515,-2.549)).looking_at(BOOK)
	var shot := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_method(_bars,0.,.09,.6)
	shot.parallel().tween_property(camera,"global_transform",close,1.48)
	shot.parallel().tween_property(camera,"fov",44.,1.48)
	shot.tween_interval(2.25)
	hand.position = Vector3(.195,1.095,-2.231)
	shot.tween_callback(hand.show)
	shot.tween_callback(AudioManager.play_sfx.bind(RUSTLE,-17.))
	shot.tween_property(hand,"position",Vector3(.131,1.034,-2.602),1.08)
	shot.parallel().tween_property(hand,"rotation:y",-.075,1.08).from(.14)
	shot.tween_interval(.58)
	var grip := Vector3(.12,.997,-2.649)
	shot.tween_property(hand,"position",grip,.65)
	shot.parallel().tween_property(hand,"rotation:y",0.,.65)
	shot.tween_callback(ticket.reparent.bind(self,true))
	shot.tween_property(hand,"position",grip+Vector3(.145,.027,.058),.52)
	shot.parallel().tween_property(ticket,"position:y",.962,.14).set_delay(.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	shot.tween_interval(2.54)
	shot.tween_property(hand,"position",grip,.59)
	shot.parallel().tween_property(ticket,"position:y",grip.y,.18).set_delay(.39)
	shot.tween_callback(ticket.reparent.bind(hand,true))
	shot.tween_callback(AudioManager.play_sfx.bind(RUSTLE,-20.))
	shot.tween_property(hand,"position",Vector3(.19,1.074,-2.225),.93)
	shot.parallel().tween_property(hand,"rotation:y",-.18,.93)
	shot.tween_callback(hand.hide)
	shot.tween_property(camera,"transform",original,1.12)
	shot.parallel().tween_property(camera,"fov",66.,1.12)
	shot.parallel().tween_method(_bars,.09,0.,1.12)
	await shot.finished
	if mount:
		mount.show()
	GameState.set_flag("compared_tickets")
	GameState.save_dorm_checkpoint("dispatch")
	lever.prompt_label = "PULL LEVER"
	player.controls_locked = false
	busy = false

func _set_running() -> void:
	rpm = 3.8
	$Hum.pitch_scale = 1.23
	lever.collision_layer = 0
	$TowerDoor.prompt_label = "BOARD SERVICE CAR"
	$TowerDoor.target_spawn_id = ""
	$TowerDoor.target_scene_path = "res://scenes/alpine_descent.tscn"

func _use_lever() -> void:
	if busy or GameState.has_flag("service_car_ready"):
		return
	if not GameState.has_flag("compared_tickets"):
		_read()
		return
	busy = true
	player.controls_locked = true
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property($Room/DepartureLever,"rotation:x",PULL,.63)
	motion.tween_callback(AudioManager.play_sfx.bind(CLICK,-14.,.74,.74))
	await motion.finished
	GameState.set_flag("service_car_ready")
	_set_running()
	GameState.request_whisper("The service car is waiting outside.")
	GameState.save_dorm_checkpoint("dispatch")
	player.controls_locked = false
	busy = false
