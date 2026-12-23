extends Node3D

# The existing fork post carries the board. The ground height comes from the
# exported tread, so neither the sign nor the bag needs a second terrain mesh.
const WOOD := preload("res://assets/models/storm_path_Path_Fence_wood_BC.png")
const SNOW := preload("res://assets/models/storm_path_Path_Fence_frost_BC.png")
const CLOTH := preload("res://assets/textures/ticket_lobby/T_Wool_BC.png")
const BRASS := preload("res://assets/textures/ticket_lobby/T_Brass_BC.png")

func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	_board(_ground(2.81,-7.19))
	_satchel(_ground(3.69,-11.15))

func _ground(x: float,z: float) -> Vector3:
	var top := Vector3(x,5,z)
	var ray := PhysicsRayQueryParameters3D.create(top,top + Vector3.DOWN * 12)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position

func _finish(texture: Texture2D, tint: Color, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = .79 - metal * .45
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 2.4
	return mat

func _piece(parent: Node3D, at: Vector3, size: Vector3, mat: Material, rounded := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if rounded:
		var ball := SphereMesh.new()
		ball.radial_segments = 12
		ball.rings = 6
		part.mesh = ball
		part.scale = size * Vector3(1,.5,1)
	else:
		var block := BoxMesh.new()
		block.size = size
		part.mesh = block
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part

func _board(base: Vector3) -> void:
	var post := Node3D.new()
	post.name = "ServiceSign"
	add_child(post)
	post.position = base + Vector3(0,.62,-.17)
	post.rotation.y = -.22
	var timber := _finish(WOOD,Color(.73,.65,.56))
	var paint := _finish(null,Color("#ffcb18"))
	paint.roughness = .49
	paint.emission_enabled = true
	paint.emission = Color("#ffc414")
	paint.emission_energy_multiplier = .095
	var iron := _finish(BRASS,Color(.79,.76,.66),.65)
	var snow := _finish(SNOW,Color.WHITE)
	_piece(post,Vector3(0,.91,0),Vector3(.088,1.53,.088),timber)
	_piece(post,Vector3(0,1.43,.065),Vector3(1.34,.33,.06),timber)
	_piece(post,Vector3(0,1.43,.099),Vector3(1.30,.29,.012),paint)
	_piece(post,Vector3(0,1.598,.068),Vector3(1.35,.052,.09),snow,true)
	_piece(post,Vector3(-.29,1.607,.06),Vector3(.66,.061,.092),snow,true)
	var enamel := _finish(null,Color("#11100d"))
	enamel.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for side in [-1,1]:
		_piece(post,Vector3(.606*side,1.43,.108),Vector3(.021,.021,.014),iron,true)
		_piece(post,Vector3(0,1.43+.122*side,.107),Vector3(1.25,.011,.003),enamel)
		_piece(post,Vector3(.62*side,1.43,.107),Vector3(.011,.238,.003),enamel)
	var letters := Label3D.new()
	letters.text = "GONDOLA SERVICE"
	letters.font_size = 73
	letters.pixel_size = .00156
	letters.outline_size = 0
	letters.shaded = false
	letters.modulate = Color("#090907")
	letters.position = Vector3(0,1.43,.11)
	post.add_child(letters)

func _satchel(base: Vector3) -> void:
	var bag := Interactable.new()
	bag.name = "MaintenanceSatchel"
	bag.position = base + Vector3(0,.095,0)
	bag.rotation = Vector3(-.18,.88,-.14)
	bag.collision_layer = 2
	bag.collision_mask = 0
	bag.prompt_label = "SEARCH SATCHEL"
	bag.is_note = true
	bag.note_title = "GONDOLA SERVICE   /   23 JAN 1999"
	bag.note_body = "17:15   Beacon out again. Fuse in the kitchen.\nLeft the tower key with the caretaker.\nHe took the ledger down to the chapel.\nStill have to pull the relay by hand."
	bag.activated.connect($"../TapeOverlay/MinimalHUD".set_note_handwriting)
	var narrator := preload("res://scripts/world/alpine_narrator.gd").new()
	get_parent().add_child(narrator)
	narrator.soften_during_speech($"../Breeze")
	narrator.soften_during_speech($"../Gust")
	bag.activated.connect(func():
		await GameState.note_state_changed # Report opened.
		await GameState.note_state_changed # Report dismissed.
		narrator.cue(8, 1.2)
	, CONNECT_ONE_SHOT)
	bag.set_story_flag = "read_maintenance_report"
	bag.sfx_path = "res://assets/audio/sfx_page_turn.wav"
	bag.sfx_volume_db = -12
	add_child(bag)
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.51,.39,.29)
	hit.shape = shape
	bag.add_child(hit)
	var canvas := _finish(CLOTH,Color(.79,.6,.35))
	var leather := _finish(WOOD,Color(.55,.35,.23))
	var buckles := _finish(BRASS,Color.WHITE,.64)
	var snow := _finish(SNOW,Color.WHITE)
	_piece(bag,Vector3.ZERO,Vector3(.39,.285,.136),canvas)
	_piece(bag,Vector3(0,.067,.077),Vector3(.409,.166,.024),leather)
	_piece(bag,Vector3(0,.148,.01),Vector3(.419,.052,.181),leather,true)
	_piece(bag,Vector3(0,.215,0),Vector3(.16,.026,.032),leather)
	for side in [-1,1]:
		var x: float = side*.122
		_piece(bag,Vector3(side*.065,.181,0),Vector3(.025,.083,.032),leather).rotation.z = -side*.35
		_piece(bag,Vector3(x,.027,.093),Vector3(.036,.246,.013),canvas)
		for edge in [-1,1]:
			_piece(bag,Vector3(x,-.018+edge*.024,.106),Vector3(.055,.007,.012),buckles)
			_piece(bag,Vector3(x+edge*.024,-.018,.106),Vector3(.007,.05,.012),buckles)
		_piece(bag,Vector3(side*.196,-.024,0),Vector3(.059,.25,.135),canvas,true)
	_piece(bag,Vector3(-.079,.166,.021),Vector3(.277,.042,.149),snow,true)
	_piece(bag,Vector3(.12,-.112,.067),Vector3(.38,.151,.22),snow,true)

