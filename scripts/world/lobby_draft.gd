extends Node3D

# The flexible lead starts where the fixed ceiling loop ends.
const ANCHOR := Vector3(3.03, 2.57, -0.69)
const BULB := Vector3(3.03, 2.143, -0.69)
const GAP := Vector3(2.62, 1.87, 0.64)
const LENGTH := 0.427
const GRAVITY := 9.81
const GUST_SOUND := preload("res://assets/audio/sfx_gust.wav")

var pivot := Node3D.new()
var wind := AudioStreamPlayer3D.new()
var angle := 0.0
var velocity := 0.0
var elapsed := -2.0
var strength := 1.0
var next_gust := 12.0
var draft_direction := Vector3(BULB.x - GAP.x, 0, BULB.z - GAP.z).normalized()
var glass: ShaderMaterial
var trails := MultiMeshInstance3D.new()
var air := ShaderMaterial.new()
var rush := AudioStreamPlayer3D.new()
var pendant: OmniLight3D
var filament: BaseMaterial3D
var full_light: float
var full_glow: float
var flicker_time := -1.0
var flicker_this_gust := false
var sash := Node3D.new()
var sealed := false
var settling := 0.0
var bars: Array[ColorRect] = []

func setup(room: Node3D, pane: ShaderMaterial) -> void:
	glass = pane
	_open_window()
	pivot.name = "CordAnchor"
	add_child(pivot)
	pivot.position = ANCHOR
	var mount := StandardMaterial3D.new()
	mount.albedo_color = Color("#342b21")
	mount.metallic = 0.62
	_rail(self, ANCHOR + Vector3.UP*.072, Vector3(.105,.026,.105), mount)
	_rail(self, ANCHOR + Vector3.UP*.03, Vector3(.026,.068,.026), mount)
	_split_cord(room.get_node("Lobby/Flex_and_socket"))
	var bulb := room.get_node("Lobby/Filament_bulb") as MeshInstance3D
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bulb.reparent(pivot)
	var light := room.get_node("Pendant") as OmniLight3D
	light.position = BULB
	light.light_size = 0.055
	light.reparent(pivot)
	room.get_node("Haze").reparent(pivot)
	wind.stream = GUST_SOUND
	wind.position = GAP
	wind.volume_db = 3.0
	wind.unit_size = 1.7
	wind.max_distance = 8.0
	add_child(wind)
	pendant = light
	full_light = light.light_energy
	filament = bulb.get_active_material(0) as BaseMaterial3D
	full_glow = filament.emission_energy_multiplier
	rush.stream = preload("res://assets/audio/amb_storm_slope.wav")
	rush.pitch_scale = 1.28
	rush.unit_size = 1.6
	rush.volume_db = -80
	add_child(rush)
	_make_trails()
	if GameState.has_flag("lobby_window_closed"):
		_seal()

func _split_cord(source: MeshInstance3D) -> void:
	var fixed := ArrayMesh.new()
	var swinging := ArrayMesh.new()
	for slot in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(slot)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var groups := [PackedInt32Array(), PackedInt32Array()]
		for i in range(0, indices.size(), 3):
			var hanging := true
			for corner in 3:
				var p := source.to_global(points[indices[i + corner]]) - ANCHOR
				if absf(p.x) > .034 or absf(p.z) > .034:
					hanging = false
			groups[int(hanging)].append_array(indices.slice(i,i+3))
		for group in 2:
			if groups[group].is_empty():
				continue
			var mesh := swinging if group else fixed
			arrays[Mesh.ARRAY_INDEX] = groups[group]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,source.get_active_material(slot))
	var drop := MeshInstance3D.new()
	drop.name = "SuspendedSocket"
	drop.mesh = swinging
	drop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pivot.add_child(drop)
	drop.global_transform = source.global_transform
	for i in source.mesh.get_surface_count():
		source.set_surface_override_material(i,null)
	source.mesh = fixed

func _rail(parent: Node3D, center: Vector3, size: Vector3, mat: Material) -> void:
	var piece := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	piece.mesh = box
	piece.material_override = mat
	piece.position = center
	parent.add_child(piece)

func _open_window() -> void:
	sash.name = "InwardCasement"
	add_child(sash)
	sash.position = Vector3(3.17,1.005,.732)
	sash.rotation.y = deg_to_rad(-17.0)
	var timber := StandardMaterial3D.new()
	timber.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Casing_BC.png")
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	timber.albedo_color = Color(.72,.64,.56)
	var brass := StandardMaterial3D.new()
	brass.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Brass_BC.png")
	brass.metallic = .62
	brass.roughness = .62
	for x in [-.575,-.023]:
		_rail(sash,Vector3(x,.494,0),Vector3(.046,.988,.055),timber)
	for y in [.023,.965]:
		_rail(sash,Vector3(-.299,y,0),Vector3(.506,.046,.055),timber)
	for y in [.13,.86]:
		_rail(sash,Vector3(0,y,0),Vector3(.038,.108,.072),brass)
	_rail(sash,Vector3(-.575,.494,-.039),Vector3(.029,.119,.024),brass)
	_rail(sash,Vector3(-.575,.526,-.068),Vector3(.015,.016,.045),brass)
	_rail(sash,Vector3(-.575,.479,-.09),Vector3(.017,.107,.016),brass)
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.51,.90)
	sheet.mesh = quad
	sheet.position = Vector3(-.299,.494,0)
	var frost := StandardMaterial3D.new()
	frost.cull_mode = BaseMaterial3D.CULL_DISABLED
	frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Frost_BC.png")
	frost.albedo_color = Color(.73,.84,1,.22)
	frost.roughness = .32
	sheet.material_override = frost
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sash.add_child(sheet)

func _gust(t: float) -> float:
	return strength * smoothstep(0.0,.62,t) * (1.0-smoothstep(1.5,3.8,t))

func _physics_process(delta: float) -> void:
	if sealed:
		settling += delta
		var damping := lerpf(1.45,8.0,smoothstep(.85,1.8,settling))
		velocity -= (GRAVITY / LENGTH * sin(angle) + damping * velocity) * delta
		angle += velocity * delta
		pivot.basis = Basis(Vector3.DOWN.cross(draft_direction).normalized(), angle)
		if settling > 2.85 or (absf(angle) < .0005 and absf(velocity) < .002):
			angle = 0
			velocity = 0
			pivot.basis = Basis.IDENTITY
			set_physics_process(false)
		return
	var previous := elapsed
	elapsed += delta
	if previous < 0 and elapsed >= 0:
		flicker_this_gust = not flicker_this_gust
		flicker_time = -1.0
		rush.play()
		wind.volume_db = 3.0 + linear_to_db(strength)
		wind.play()
	if elapsed >= next_gust:
		elapsed = -0.15
		strength = randf_range(.62,1.12)
		next_gust = randf_range(11.0,21.0)
	var gust := _gust(elapsed - .30)
	# Accelerated air arrives at the pendant after passing through the sash.
	var force := gust * (1.27 + .34 * sin(5.2 * (elapsed - .30)) + .16 * sin(9.3 * (elapsed - .30)))
	var acceleration := (force*cos(angle) - GRAVITY*sin(angle))/LENGTH - 1.5*velocity
	velocity += acceleration * delta
	angle += velocity * delta
	pivot.basis = Basis(Vector3.DOWN.cross(draft_direction).normalized(), angle)
	glass.set_shader_parameter("draft",_gust(elapsed))
	_update_effects(delta)



func _make_trails() -> void:
	var strip := PlaneMesh.new()
	strip.orientation = PlaneMesh.FACE_Z
	strip.subdivide_width = 42
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = strip
	batch.instance_count = 132
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
	trails.multimesh = batch
	trails.custom_aabb = AABB(Vector3(1,0,-2.8),Vector3(3,2.7,3.7))
	trails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trails.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	air.shader = preload("res://shaders/lobby_wind.gdshader")
	trails.material_override = air
	trails.visible = false
	add_child(trails)

func _update_effects(delta: float) -> void:
	trails.visible = elapsed >= 0.0 and elapsed < 3.8
	if trails.visible:
		air.set_shader_parameter("age",elapsed)
		air.set_shader_parameter("intensity",strength)
	if rush.playing:
		rush.position = GAP.lerp(BULB, smoothstep(0.0,.62,elapsed))
		var envelope := _gust(elapsed) * (1.0 - smoothstep(.7,2.4,elapsed))
		rush.volume_db = -3.0 + linear_to_db(maxf(.0001,envelope))
		if elapsed >= 2.4:
			rush.stop()
	# Match the first swing's timing even on weaker odd-numbered gusts.
	if flicker_this_gust and flicker_time < 0 and absf(angle) > deg_to_rad(8.0) * strength:
		flicker_time = 0.0
	if flicker_time >= 0.0 and flicker_time < .6:
		flicker_time += delta
		var t := flicker_time
		var dip := smoothstep(0.0,.045,t)*(1.0-smoothstep(.10,.23,t))
		var echo := smoothstep(.25,.32,t)*(1.0-smoothstep(.33,.51,t))
		var power := 1.0 - .64*dip - .28*echo
		pendant.light_energy = full_light*power
		filament.emission_energy_multiplier = full_glow*power*power


func _seal() -> void:
	sealed = true
	sash.rotation.y = 0
	trails.hide()
	glass.set_shader_parameter("draft",0.0)
	pendant.light_energy = full_light
	filament.emission_energy_multiplier = full_glow
	flicker_time = -1
	var fade := create_tween().set_parallel()
	for source: AudioStreamPlayer3D in [wind,rush]:
		fade.tween_property(source,"volume_db",-80.0,.22)
	fade.chain().tween_callback(wind.stop)
	fade.chain().tween_callback(rush.stop)

func _letterbox(amount: float) -> void:
	bars[0].anchor_bottom = amount
	bars[1].anchor_top = 1.0 - amount

func _glove() -> Node3D:
	# Centre the empty grip on the brass pull, with the wrist towards the room.
	var grip := preload("res://assets/models/station_flashlight_grip.glb").instantiate() as Node3D
	grip.get_node("StationFlashlight").free()
	var centre := Vector3(.149,-.278,-.486)
	for mesh: MeshInstance3D in grip.find_children("*","MeshInstance3D",true,false):
		mesh.position -= centre
		if mesh.name == "Sleeve":
			# Lengthen the sleeve along the forearm while keeping the cuff fixed.
			var wrist := Vector3(.253,-.323,-.406) - centre
			var axis := Vector3(.132,-.085,.136).normalized()
			var stretch := axis.outer(axis)
			stretch.x += Vector3.RIGHT
			stretch.y += Vector3.UP
			stretch.z += Vector3.BACK
			mesh.transform = Transform3D(stretch,wrist - stretch * wrist) * mesh.transform
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var wool := mesh.get_active_material(0).duplicate() as StandardMaterial3D
		wool.albedo_texture = preload("res://assets/textures/ticket_lobby/T_Wool_BC.png")
		wool.uv1_triplanar = true
		wool.uv1_scale = Vector3.ONE * 12
		wool.emission_enabled = false
		wool.metallic = 0
		mesh.material_override = wool
	grip.basis = Basis(Vector3.LEFT,Vector3.FORWARD,Vector3.DOWN) * Basis(Vector3.BACK,.82)
	sash.add_child(grip)
	return grip

func close_window(player: PlayerController, target: Interactable) -> void:
	target.collision_layer = 0
	var hud := get_node("../TapeOverlay/MinimalHUD") as Control
	hud.hide()
	player.controls_locked = true
	player.velocity = Vector3.ZERO
	var mount := player.get_node_or_null("Head/FlashlightMount") as Node3D
	if mount:
		mount.hide()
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
	var close := Transform3D(Basis.IDENTITY,Vector3(2.36,1.62,-.21)).looking_at(Vector3(2.78,1.50,.6))
	var reveal := Transform3D(Basis.IDENTITY,Vector3(2.03,1.63,.02)).looking_at(BULB)
	var hand := _glove()
	var handle := Vector3(-.575,.479,-.09)
	var lowered := handle + Vector3(-.09,-.55,-.24)
	hand.position = lowered
	hand.hide()
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(camera,"global_transform",close,.72)
	t.parallel().tween_property(camera,"fov",51.0,.72)
	t.parallel().tween_method(_letterbox,0.0,.095,.48)
	t.tween_callback(hand.show)
	t.tween_property(hand,"position",handle,.48)
	t.tween_callback(AudioManager.play_sfx.bind("res://assets/audio/sfx_wood_soft.wav",-23,1.09,1.09))
	t.tween_property(sash,"rotation:y",-.055,.48)
	t.tween_property(sash,"rotation:y",0.0,.13).set_ease(Tween.EASE_IN)
	t.tween_callback(_seal)
	t.tween_callback(GameState.set_flag.bind("lobby_window_closed"))
	t.tween_callback(AudioManager.play_sfx.bind("res://assets/audio/sfx_flap_click.wav",-10,.77,.77))
	t.tween_interval(.08)
	t.tween_property(hand,"position",lowered,.37)
	t.parallel().tween_property(camera,"global_transform",reveal,.84).set_delay(.18)
	t.parallel().tween_property(camera,"fov",58.0,.84).set_delay(.18)
	t.tween_callback(hand.queue_free)
	t.tween_interval(1.02)
	t.tween_property(camera,"transform",original,.76)
	t.parallel().tween_property(camera,"fov",fov,.76)
	t.parallel().tween_method(_letterbox,.095,0.0,.55)
	await t.finished
	overlay.queue_free()
	target.queue_free()
	if mount:
		mount.show()
	hud.show()
	player.controls_locked = false

