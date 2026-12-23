extends Node3D

const CHANNELS := [Vector4(1,0,0,0), Vector4(0,1,0,0), Vector4(0,0,1,0),
	Vector4(0,0,0,1), Vector4(0.33333,0.33333,0.33333,0)]

@onready var player: PlayerController = $Player

func _enter_tree() -> void:
	# Set the shade's layer before the renderer pairs the room with the lights.
	var fixture := $Room.find_child("Enamel_pendant", true, false) as MeshInstance3D
	fixture.layers = 4

func _ready() -> void:
	var spawn := GameState.consume_pending_spawn_id()
	$TapeOverlay/CamcorderOSD.show_station_time("18:12")
	if spawn == "from_lounge":
		# Back through the lounge door, facing away from it into the kitchen.
		player.global_position = ($Room.find_child("From_Lounge", true, false) as Node3D).global_position
		player.set_look_angles(deg_to_rad(90), deg_to_rad(-8))
	else:
		var arrival := $Room.find_child("From_Lobby", true, false) as Node3D
		player.global_position = arrival.global_position
		player.set_look_angles(deg_to_rad(28), deg_to_rad(-12.5))
	# Same interior view as the lounge; the hand is drawn at the player's fixed viewmodel FOV.
	player.get_camera().fov = 63
	if GameState.has_flag("taken_flashlight"):
		var lobby := preload("res://assets/models/ticket_lobby.glb").instantiate()
		player.equip_station_flashlight(lobby.get_node("Pickup_RefugeFlashlight"))
		lobby.free()
		# The station beam still follows the player's near-wall probe and toggle.
		var beam := player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
		beam.light_color = Color(.35,.34,.31)
		beam.spot_range = 5.5
		player.set_hand_fill(Color(1,.89,.73), .41)
	$TableBounce.look_at(Vector3(0.8,1.27,-5.78))
	$WindowLight.look_at(Vector3(-0.1,0.83,-3.3))
	if GameState.is_refuge_night():
		$WindowLight.light_energy = .24
		$WindowLight.light_volumetric_fog_energy = .35
		$World.environment = $World.environment.duplicate()
		$World.environment.ambient_light_energy = .18
	_restore_surfaces()
	$TapeOverlay/MinimalHUD.bind_player(player)
	# Stop at solid proxies. The fuse target sits just ahead of the shelf proxy.
	var ray := player.get_node("Head/Camera3D/InteractRay") as RayCast3D
	ray.add_exception(player)
	ray.collide_with_bodies = true
	ray.collision_mask = 3
	if GameState.has_flag("taken_tower_fuse"):
		_remove_fuse()
	else:
		$Fuse.activated.connect(_take_fuse, CONNECT_ONE_SHOT)
	var hum := $Hum.stream.duplicate() as AudioStreamWAV
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = roundi(hum.get_length() * hum.mix_rate)
	$Hum.stream = hum
	$Hum.play()
	var fire := $Stove.stream.duplicate() as AudioStreamOggVorbis
	fire.loop = true
	$Stove.stream = fire
	$Stove.play()

func _take_fuse() -> void:
	_remove_fuse()
	GameState.request_whisper("Tower fuse collected.")

func _remove_fuse() -> void:
	$Room/Pickup_TowerFuse.hide()
	$Fuse.collision_layer = 0
	$Fuse.queue_free()

func _restore_surfaces() -> void:
	var materials := {}
	for part: MeshInstance3D in $Room.find_children("*","MeshInstance3D",true,false):
		part.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		var floorboards := part.name == &"SM_Kitchen_Floor"
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as BaseMaterial3D
			if not source:
				continue
			if part.name == &"Enamel_pendant" and "_Ware_" in source.resource_name:
				var shade := _surface(source, false) as ShaderMaterial
				shade.set_shader_parameter("emission_tint", Color(1,.72,.32))
				shade.set_shader_parameter("emission_energy", .45)
				part.set_surface_override_material(i, shade)
				continue
			# Only the deck has wetness, even where it shares a ceiling texture.
			if floorboards:
				part.set_surface_override_material(i, _surface(source, true))
				continue
			if not materials.has(source):
				materials[source] = _surface(source, false)
			part.set_surface_override_material(i, materials[source])

func _surface(source: BaseMaterial3D, wet: bool) -> Material:
	var mat := ShaderMaterial.new()
	if "Frost" in source.resource_name:
		mat.shader = preload("res://shaders/kitchen_glass.gdshader")
		mat.set_shader_parameter("night",GameState.is_refuge_night())
		mat.set_shader_parameter("ridge", preload("res://assets/textures/kitchen/T_Ridge.png"))
		mat.set_shader_parameter("frost", preload("res://assets/textures/kitchen/T_Frost_BC.png"))
		return mat
	if "Firebox" in source.resource_name:
		mat.shader = preload("res://shaders/kitchen_coals.gdshader")
		mat.set_shader_parameter("fuel", source.albedo_texture)
		mat.set_shader_parameter("occlusion", source.ao_texture)
		return mat
	if not source.albedo_texture or not source.normal_texture or not source.roughness_texture:
		var solid := source.duplicate() as BaseMaterial3D
		solid.vertex_color_use_as_albedo = false
		solid.ao_light_affect = 0.66
		if "bulb" in source.resource_name:
			solid.emission = Color(1,.73,.28)
			solid.emission_energy_multiplier = 4.0
		return solid
	mat.shader = preload("res://shaders/station_surface.gdshader")
	mat.set_shader_parameter("albedo_map", source.albedo_texture)
	var tint := source.albedo_color
	# Beams and dado keep their baked albedo so the ceiling and walls sit as dark as the lounge's.
	if "_Floor_" in source.resource_name and not wet:
		tint *= Color(.66,.72,.76)
	elif "_Ware_" in source.resource_name:
		tint *= Color(.81,.8,.74)
	mat.set_shader_parameter("albedo_tint", tint)
	mat.set_shader_parameter("roughness_map", source.roughness_texture)
	mat.set_shader_parameter("roughness_weights", CHANNELS[source.roughness_texture_channel])
	mat.set_shader_parameter("metallic_factor", source.metallic)
	mat.set_shader_parameter("normal_map", source.normal_texture)
	mat.set_shader_parameter("normal_depth", source.normal_scale)
	mat.set_shader_parameter("painted_wetness", wet)
	mat.set_shader_parameter("occlusion_map", source.ao_texture)
	mat.set_shader_parameter("baked_occlusion", source.ao_texture != null)
	return mat
