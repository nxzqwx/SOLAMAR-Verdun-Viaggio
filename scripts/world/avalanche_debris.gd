extends StaticBody3D

func _ready() -> void:
	name = "Avalanche"
	position = Vector3(-1.28,-.86,-10.)
	rotation.y = .77
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.8,4.2,1.6)
	hit.position = Vector3(0,1.2,.55)
	hit.shape = box
	add_child(hit)
	var snow := StandardMaterial3D.new()
	snow.albedo_texture = preload("res://assets/models/storm_path_Path_Slope_snow_BC.png")
	snow.normal_enabled = true
	snow.normal_texture = preload("res://assets/models/storm_path_T_Snow_N.png")
	snow.normal_scale = .57
	snow.roughness = .92
	snow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var noise := FastNoiseLite.new()
	noise.seed = 1987
	noise.frequency = 1.15
	noise.fractal_octaves = 4
	var pile := SurfaceTool.new()
	pile.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 57:
		for col in 77:
			var x := (col-38)*.16
			var z := (row-40)*.16
			var n := noise.get_noise_2d(x,z)
			var lip := 1.88+.23*sin(2.4*x)+.3*n
			var bank := (1.-smoothstep(lip-2.65,lip,z)) * smoothstep(-6.4,-3.3,z)
			var slope := smoothstep(-4.3,1.6,x)*(1.-smoothstep(3.,6.,x))
			var height := bank*slope*(3.52+.59*n+.4*sin(1.7*x-.9*z))-.33+.11*z
			height += .17*n+.12*sin(5.*x-z)*bank
			pile.set_uv(Vector2(x,z-height*.46)*.65)
			pile.add_vertex(Vector3(x,height,z))
			if row and col:
				var p := row*77+col
				for i in [p-78,p-77,p,p-78,p,p-1]:
					pile.add_index(i)
	pile.generate_normals()
	var drift := MeshInstance3D.new()
	drift.mesh = pile.commit()
	drift.material_override = snow
	add_child(drift)
	# Broken slab faces along the toe of the slide.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var chunk := BoxMesh.new()
	for i in 41:
		var slab := MeshInstance3D.new()
		slab.mesh = chunk
		slab.material_override = snow
		var size := rng.randf_range(.13,.74)
		slab.scale = Vector3(size*1.35,size*.63,size)
		var x := rng.randf_range(-1.96,2.1)
		var z := rng.randf_range(.42,1.95)
		slab.position = Vector3(x,maxf(0.,1.43-z)*smoothstep(-2.6,.6,x)*1.48+.09,z)
		slab.rotation = Vector3(rng.randf_range(-.8,.4),rng.randf_range(-1.,1.),rng.randf_range(-.46,.5))
		add_child(slab)
	var spruce := MeshInstance3D.new()
	spruce.mesh = preload("res://assets/models/tower_Spruce_01.res")
	var bounds := spruce.mesh.get_aabb()
	spruce.rotation = Vector3(.12,.06,1.32)
	spruce.scale *= 3.64/bounds.size.y
	spruce.position = Vector3(1.7,.26,1.14)-spruce.basis*Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	add_child(spruce)
	var marker := MeshInstance3D.new()
	marker.mesh = preload("res://assets/models/tower_SM_Path_Marker_00.res")
	marker.rotation.z = -.63
	marker.position = Vector3(-1.1,.06,1.32)
	add_child(marker)
	var veil := FogVolume.new()
	veil.position = Vector3(.1,1.78,-1.7)
	veil.size = Vector3(16.,7.,8.)
	var fog := FogMaterial.new()
	fog.density = .46
	fog.edge_fade = .6
	fog.albedo = Color(.76,.83,.97)
	fog.emission = Color(.18,.19,.28)
	veil.material = fog
	add_child(veil)
