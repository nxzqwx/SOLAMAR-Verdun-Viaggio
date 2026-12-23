extends Node3D
## Short continuation of the switchback visible beyond the return fade.
func _height(x: float,z: float) -> float:
	var lane := x-1.6*sin(.45*(z-2.))
	var bank := smoothstep(.83,3.8,absf(lane))
	var cliff := smoothstep(4.6,10.,absf(x))
	var drift := .35*sin(x*1.6+z*.87)+.21*cos(z*2.7-x)+.65
	var edge := smoothstep(1.63,2.1,z)
	return -.08-.19*(z-2.) + bank*drift*edge + .034*sin(z*3.+x)*edge - cliff*13. - 13.*(1.-edge)*smoothstep(1.,1.44,absf(x))

func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 81:
		for col in 81:
			var x := (col-40)*.25
			var z := 1.65+row*.25
			surface.set_uv(Vector2(x,z)*.68)
			surface.add_vertex(Vector3(x,_height(x,z),z))
			if col and row:
				var p := row*81+col
				for i in [p-82,p-81,p,p-82,p,p-1]:
					surface.add_index(i)
	surface.generate_normals()
	var snow := StandardMaterial3D.new()
	snow.albedo_texture = preload("res://assets/models/tower_BC_Snow_snow.png")
	snow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	snow.roughness = .86
	var slope := MeshInstance3D.new()
	slope.mesh = surface.commit()
	slope.material_override = snow
	add_child(slope)
	var trees := [preload("res://assets/models/tower_Spruce_00.res"),
		preload("res://assets/models/tower_Spruce_01.res"),
		preload("res://assets/models/tower_Spruce_02.res")]
	for i in 12:
		var tree := MeshInstance3D.new()
		tree.mesh = trees[i%3]
		var z := 4.2 + i*1.37
		var x := (3.15+.81*sin(i*2.5))*(1 if i%2 else -1)+1.2*sin(.45*(z-2.))
		var bounds := tree.mesh.get_aabb()
		tree.rotation.y = 2.7*i
		tree.scale *= (4.8+1.6*sin(i*.88))/bounds.size.y
		tree.position = Vector3(x,_height(x,z)-.35,z)-tree.basis*Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		add_child(tree)
	for i in 6:
		var z := 2.63 + i*1.52
		var x := 1.6*sin(.45*(z-2.))+(1.14 if i%2 else -1.14)
		var post := MeshInstance3D.new()
		post.mesh = preload("res://assets/models/tower_SM_Path_Marker_00.res")
		post.position = Vector3(x,_height(x,z)-.06,z)
		add_child(post)
	var haze := FogVolume.new()
	haze.size = Vector3(26,18,24)
	haze.position = Vector3(0,0,15)
	var frost := FogMaterial.new()
	frost.density = .37
	frost.edge_fade = .45
	frost.albedo = Color(.43,.5,.61)
	frost.emission = Color(.16,.19,.24)
	haze.material = frost
	add_child(haze)
