extends "res://scripts/world/tower_weather.gd"
const STEEL := preload("res://assets/models/storm_path_Path_Detail_trim_BC.png")
const SNOW := preload("res://assets/textures/chapel/T_Snow_BC.png")
const WEATHERED := preload("res://assets/textures/chapel/T_Iron_BC.png")

func _ready() -> void:
	$Player.get_camera().fov = 60.0
	$Player.set_look_angles(0,0)
	var source := preload("res://assets/models/ticket_lobby.glb").instantiate()
	$Player.equip_station_flashlight(source.get_node("Pickup_RefugeFlashlight"))
	source.free()
	if not GameState.flashlight_on:
		GameState.toggle_flashlight()
	var torch := $Player.get_node("Head/FlashlightMount/FlashlightSpot") as SpotLight3D
	torch.rotation_degrees = Vector3(-12,-5,0)
	torch.light_energy = 9
	torch.light_specular = .14
	torch.light_color = Color(.46,.45,.4)
	torch.light_volumetric_fog_energy = 0
	torch.spot_range = 12
	_study_materials()
	_block(Vector3(0,-.183,-5),Vector3(2.2,.36,14))
	for side in [-1,1]:
		_block(Vector3(side*1.14,1,-5),Vector3(.16,2.4,14))
	_block(Vector3(0,1,1.98),Vector3(2.2,2.4,.15))
	_block(Vector3(0,1,-11.72),Vector3(2.2,2.4,.15))
	_block(Vector3(1.11,1.46,-3.55),Vector3(.65,.94,.52))
	_start_weather()

func _block(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	add_child(body)

func _study_materials() -> void:
	var cache := {}
	for part: MeshInstance3D in $Study.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			var lens := part.name in ["FresnelLens","FresnelRibs"]
			var valley := part.name in ["LowerSlope","SnowFence","Scree"]
			var slot := [source,lens,valley]
			if not cache.has(slot):
				var mat := source.duplicate() as StandardMaterial3D
				var key := source.resource_name.trim_prefix("Study_")
				mat.resource_name = key
				if valley:
					mat.albedo_color = mat.albedo_color.darkened(.26)
				if key == "band":
					mat.albedo_color = Color(.32,.23,.105)
				mat.roughness = .74
				mat.metallic_specular = .015 if key in ["band","ceramic"] else .19
				if key in ["red","core"] and lens:
					mat.emission_enabled = true
					mat.emission = Color(1,.08,.04)
					mat.albedo_color = Color(.29,.044,.025)
					lenses.append(mat)
				elif key == "glass":
					mat.emission_enabled = true
					mat.emission = Color(1,.75,.41)
					mat.albedo_color = Color(.26,.205,.152)
					mat.emission_energy_multiplier = .46
				else:
					mat.uv1_triplanar = true
					mat.uv1_world_triplanar = true
					mat.uv1_scale = Vector3.ONE * 1.42
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					if key in ["snow","ice"]:
						mat.albedo_texture = SNOW
					elif key in ["steel","zinc","flange","iron","enamel","bolt","rib","oxide"]:
						mat.albedo_texture = WEATHERED if key in ["rib","oxide"] else STEEL
						mat.metallic = .23
						mat.roughness = .68
				cache[slot] = mat
			part.set_surface_override_material(i,cache[slot])

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		set_beacon(not running)


