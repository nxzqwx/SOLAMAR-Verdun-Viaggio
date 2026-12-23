extends Node3D

const GONDOLA := preload("res://assets/models/gondola_start.glb")
const OPEN := -PI / 2.0
const SLOT := Vector3(3.876,1.067,-1.771)
const RUSTLE := "res://assets/audio/sfx_ticket_rustle.wav"
const CLICK := "res://assets/audio/sfx_flap_click.wav"
@onready var player: PlayerController = $"../Player"
@onready var gate: Node3D = $"../Lobby/Swing_gate"
@onready var door: Node3D = $"../Lobby/Office_Leaf"
@onready var lever: Node3D = $"../Lobby/Press_lever"
var bars: Array[ColorRect] = []
var paper := ShaderMaterial.new()

func _ready() -> void:
	if GameState.has_flag("ticket_punched"):
		gate.rotation.y = OPEN
		door.rotation.y = OPEN
		return
	var press := Interactable.new()
	press.name = "TicketPress"
	press.position = Vector3(3.92,1.19,-1.88)
	press.collision_layer = 2
	press.collision_mask = 0
	press.sfx_path = ""
	press.prompt_label = "PUNCH TICKET"
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.35,.47,.51)
	hit.shape = shape
	press.add_child(hit)
	add_child(press)
	press.activated.connect(_validate.bind(press), CONNECT_ONE_SHOT)

func _letterbox(amount: float) -> void:
	bars[0].anchor_bottom = amount
	bars[1].anchor_top = 1.0 - amount

func _ticket_hand() -> Node3D:
	var hand := make_ticket_hand(paper)
	add_child(hand)
	hand.basis = Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
	hand.position = SLOT + Vector3(-.42,.02,.35)
	return hand

static func make_ticket_hand(stock_shader: ShaderMaterial) -> Node3D:
	var source := GONDOLA.instantiate()
	var hand := source.find_child("Gondola_Viewmodel",true,false) as Node3D
	hand.get_parent().remove_child(hand)
	source.free()
	var ticket := hand.find_child("SM_Hero_Ticket",true,false) as MeshInstance3D
	stock_shader.shader = preload("res://shaders/lobby_ticket.gdshader")
	var stock := ticket.get_active_material(0) as BaseMaterial3D
	stock_shader.set_shader_parameter("paper", stock.albedo_texture)
	ticket.material_override = stock_shader
	var relative := ticket.transform.affine_inverse()
	for part in hand.get_children():
		part.transform = relative * part.transform
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sleeve := hand.find_child("SM_Ticket_Hand_Sleeve", true, false) as Node3D
	var cuff := Vector3(0,-.084,0)
	var joint := sleeve.transform * cuff
	sleeve.scale.y *= 1.8
	sleeve.position = joint - sleeve.basis * cuff
	return hand

func _validate(press: Interactable) -> void:
	press.collision_layer = 0
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	var camera := player.get_camera()
	var original := camera.transform
	var fov := camera.fov
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(bar)
		bar.anchor_right = 1
		bar.anchor_bottom = i
		bars.append(bar)
	_letterbox(0)
	var close := Transform3D(Basis.IDENTITY,Vector3(3.51,1.42,-1.55)).looking_at(Vector3(3.91,1.125,-1.834))
	var hand := _ticket_hand()
	hand.hide()
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(camera,"global_transform",close,.8)
	t.parallel().tween_property(camera,"fov",53.0,.8)
	t.parallel().tween_method(_letterbox,0.0,.095,.55)
	t.tween_callback(hand.show)
	t.tween_callback(AudioManager.play_sfx.bind(RUSTLE,-12))
	t.tween_property(hand,"position",SLOT + Vector3(-.14,.056,.025),.56)
	t.tween_property(hand,"position",SLOT,.47)
	t.tween_property(lever,"rotation:x",-.64,.15)
	t.tween_callback(AudioManager.play_sfx.bind(CLICK,-3,.72,.72))
	t.tween_callback(paper.set_shader_parameter.bind("punched",true))
	t.tween_interval(.12)
	t.tween_property(lever,"rotation:x",0.0,.22)
	t.tween_callback(AudioManager.play_sfx.bind(RUSTLE,-14))
	t.tween_property(hand,"position",SLOT + Vector3(-.135,.083,.01),.38)
	t.tween_interval(.38)
	t.tween_property(hand,"position",SLOT + Vector3(-.46,.01,.32),.43)
	t.tween_callback(hand.queue_free)
	var reveal := Transform3D(Basis.IDENTITY,Vector3(2.29,1.5,-1.15)).looking_at(Vector3(3.61,1,.12))
	t.tween_property(camera,"global_transform",reveal,.85)
	t.tween_callback(AudioManager.play_sfx.bind(CLICK,-7))
	t.tween_property(gate,"rotation:y",OPEN,.7)
	t.tween_callback(AudioManager.play_sfx.bind("res://assets/audio/sfx_metal_door.wav",-19))
	t.tween_property(door,"rotation:y",OPEN,.82)
	t.tween_callback(GameState.set_flag.bind("ticket_punched"))
	t.tween_property(camera,"transform",original,.78)
	t.parallel().tween_property(camera,"fov",fov,.78)
	t.parallel().tween_method(_letterbox,.095,0.0,.58)
	await t.finished
	overlay.queue_free()
	player.controls_locked = false

