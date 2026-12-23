extends Node3D

const CLICK := "res://assets/audio/sfx_chapel_key.ogg"
@onready var pickup := get_parent() as Interactable
@onready var player := pickup.get_node("../Player") as PlayerController

func _ready() -> void:
	pickup.sfx_path = CLICK
	pickup.sfx_volume_db = -18
	pickup.activated.connect(_take, CONNECT_ONE_SHOT)
	position = Vector3(.012,-.023,0)
	rotation.y = -.22
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#e8ae54")
	brass.metallic = .62
	brass.roughness = .33
	_ring(.021,.029,0.,brass)
	_ring(.009,.011,.033,brass)
	_block(Vector3(0,0,-.071),Vector3(.013,.009,.096),brass)
	for i in 3:
		_block(Vector3(.011,0,-.114+i*.013),Vector3(.03-.006*(i%2),.007,.008),brass)
	var tag := service_tag()
	tag.rotation.x = -PI/2
	tag.rotation.y = -PI/2
	tag.position.z = .088
	add_child(tag)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffda94")
	lamp.position = Vector3(-.12,.28,.05)
	lamp.omni_range = .58
	lamp.light_energy = .42
	add_child(lamp)

static func service_tag() -> Node3D:
	var tag := Node3D.new()
	tag.name = "ServiceTag"
	for i in 2:
		var part := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = Vector3(.102,.068,.008) if i == 0 else Vector3(.093,.059,.002)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e8ae54") if i == 0 else Color("#106264")
		mat.metallic = .62 if i == 0 else 0.
		part.mesh = block
		part.material_override = mat
		part.position.z = i*.004
		tag.add_child(part)
	var label := Label3D.new()
	label.text = "SERVICE"
	label.outline_size = 0
	label.font_size = 48
	label.pixel_size = .00039
	label.modulate = Color("#ffe4a3")
	label.position.z = .006
	tag.add_child(label)
	return tag

func _ring(inner: float,outer: float,z: float,mat: Material) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 24
	torus.ring_segments = 8
	_part(torus,Vector3(0,0,z),mat)

func _block(at: Vector3,size: Vector3,mat: Material) -> void:
	var block := BoxMesh.new()
	block.size = size
	_part(block,at,mat)

func _part(mesh: Mesh,at: Vector3,mat: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = mat
	add_child(part)

func _physics_process(_delta: float) -> void:
	var front := player.position.x < 4.18 and player.position.z < -.48
	pickup.collision_layer = 2 if front else 0
	if front and player.position.distance_to(global_position) < 2.45 and not GameState.has_flag("heard_service_key"):
		GameState.set_flag("heard_service_key")
		AudioManager.play_sfx(CLICK,-23,1.52,1.52)

func _take() -> void:
	GameState.set_flag("taken_service_key")
	GameState.save_dorm_checkpoint("ticket_lobby")
	GameState.request_whisper("Service key collected.")
	pickup.collision_layer = 0
	pickup.queue_free()
