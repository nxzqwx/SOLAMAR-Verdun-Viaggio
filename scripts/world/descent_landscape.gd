extends Node3D

var steel := StandardMaterial3D.new()
var snow := StandardMaterial3D.new()
var noise := FastNoiseLite.new()

func _ready() -> void:
	steel.albedo_color = Color("293241")
	steel.metallic = .58
	snow.albedo_texture = preload("res://assets/textures/gondola_start/T_Alpine_Snow_BC.png")
	snow.albedo_color = Color("8398b3")
	noise.frequency = .028
	noise.fractal_octaves = 5
	_slope()
	for i in 3:
		_ridge(i)
	for d in [62.,134.,215.]:
		_pylon(d)
	for z in [-2.4,-1.9,.45,.95]:
		var last := Vector3(0,3.55,z)
		for span in [Vector2(0,62),Vector2(62,134),Vector2(134,215)]:
			for i in range(1,21):
				var u := i/20.
				var d := lerpf(span.x,span.y,u)
				var point := Vector3(-d,3.55-.11*d-6.*u*(1.-u),z)
				_bar(self,last,point,.037,steel)
				last = point

func _height(d: float,z: float) -> float:
	var drop := smoothstep(4.,66.,z)
	return -8.-.11*d - 26.*drop + maxf(-z-4.,0.)*.128 + (.55+absf(z)*.084)*noise.get_noise_2d(d,z)

func _slope() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 161:
		for col in 201:
			var d := col*1.5-48.
			var z := 120.-row*1.5
			surface.set_uv(Vector2(d,z)/9.)
			surface.add_vertex(Vector3(-d,_height(d,z),z))
			_quad(surface,row,col,201)
	surface.generate_normals()
	_show_mesh(self,surface.commit(),snow)

func _ridge(index: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("445675").lerp(Color("acacc9"),index*.26)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for row in 21:
		for col in 641:
			var angle := (col-320)*PI/320.
			var r := 190.+index*96.-row*4.
			var x := r*cos(angle)
			var z := r*sin(angle)
			var rise := 21.*noise.get_noise_2d(x*.38+index*90,z*.38) + 7.*noise.get_noise_2d(x*2.,z*2.)
			surface.add_vertex(Vector3(x-20.,-36.+index*5.+rise-row*3.,z))
			_quad(surface,row,col,641)
	surface.generate_normals()
	_show_mesh(self,surface.commit(),mat)

func _quad(surface: SurfaceTool,row: int,col: int,width: int) -> void:
	if row and col:
		var p := row*width+col
		for i in [p-width-1,p-width,p,p-width-1,p,p-1]:
			surface.add_index(i)

func _show_mesh(parent: Node3D,mesh: Mesh,material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part

func _bar(parent: Node3D,a: Vector3,b: Vector3,width: float,mat: Material,depth := 0.) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(width,depth if depth else width,a.distance_to(b))
	var part := _show_mesh(parent,box,mat)
	part.position = (a+b)*.5
	part.basis = Basis.looking_at(b-a,Vector3.RIGHT if absf((b-a).normalized().y)>.98 else Vector3.UP)

func _pylon(d: float) -> void:
	var mast := Node3D.new()
	add_child(mast)
	mast.position = Vector3(-d,3.55-.11*d,-.725)
	var shaft := CylinderMesh.new()
	shaft.radial_segments = 8
	shaft.top_radius = .2
	shaft.bottom_radius = .71
	shaft.height = 15.
	_show_mesh(mast,shaft,steel).position.y = -7.9
	_bar(mast,Vector3(0,-.38,-2.36),Vector3(0,-.38,2.36),.37,steel,.23)
	_bar(mast,Vector3(0,.68,-2.),Vector3(0,.68,2.),.15,steel)
	_bar(mast,Vector3(0,-2.,0),Vector3(0,.68,0),.21,steel)
	for side in [-1,1]:
		_bar(mast,Vector3(0,-2.2,0),Vector3(0,-.43,side*1.42),.13,steel)
		_bar(mast,Vector3(0,-.34,side*1.84),Vector3(0,.66,side*1.3),.12,steel)
		for z in [1.175,1.675]:
			_bar(mast,Vector3(-1.,-.24,z*side),Vector3(1.,-.24,z*side),.12,steel)
			for i in 5:
				var wheel := CylinderMesh.new()
				wheel.height = .14
				wheel.top_radius = .17
				wheel.bottom_radius = .17
				wheel.radial_segments = 12
				var part := _show_mesh(mast,wheel,steel)
				part.rotation.x = PI/2.
				part.position = Vector3(i*.46-.92,-.17,z*side)

# A mitten cuff, palm and curled fingers resting over the handrail.
func handrail(cabin: Node3D) -> void:
	var wool := StandardMaterial3D.new()
	wool.albedo_color = Color("292529")
	wool.roughness = .89
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("514637")
	var rail := StandardMaterial3D.new()
	rail.albedo_color = Color("646369")
	rail.metallic = .65
	rail.roughness = .36
	_round(cabin,Vector3(-1.04,.83,-1.2),Vector3(-1.04,.83,1.2),.024,rail)
	var wrist := Vector3(-.925,.847,.29)
	_round(cabin,Vector3(-.46,.59,.48),wrist,.081,coat)
	_round(cabin,wrist+Vector3(.06,-.035,.035),wrist,.084,coat)
	_round(cabin,wrist,Vector3(-1.037,.89,.25),.058,wool)
	_round(cabin,wrist,Vector3(-.999,.827,.191),.022,wool)
	for i in 4:
		var knuckle := Vector3(-1.034,.898,.20+.032*i)
		var tip := knuckle + Vector3(-.06+.005*i,-.023,0)
		_round(cabin,knuckle+Vector3(.046,-.016,.016),tip,.019,wool)
		_round(cabin,tip,tip+Vector3(.004,-.05,0),.017,wool)

func _round(parent: Node3D,a: Vector3,b: Vector3,r: float,mat: Material) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = a.distance_to(b)+2*r
	mesh.radial_segments = 16
	mesh.rings = 5
	var part := _show_mesh(parent,mesh,mat)
	part.position = (a+b)*.5
	part.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
