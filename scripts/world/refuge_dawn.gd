extends RefCounted

static func light(world: WorldEnvironment,sun: DirectionalLight3D) -> void:
	var env := world.environment.duplicate() as Environment
	var sky := Sky.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://shaders/station_dusk_sky.gdshader")
	clouds.set_shader_parameter("storm",preload("res://assets/textures/station_apron/T_StormClouds.png"))
	clouds.set_shader_parameter("dawn",true)
	sky.sky_material = clouds
	env.sky = sky
	env.background_energy_multiplier = 1.15
	env.ambient_light_color = Color(.68,.73,1.)
	env.ambient_light_energy = .41
	env.fog_light_color = Color(.54,.44,.60)
	env.glow_enabled = true
	env.glow_intensity = .45
	env.glow_bloom = .02
	world.environment = env
	sun.light_energy = .65
	sun.light_color = Color(1.,.74,.69)
	sun.rotation = Vector3(-.25,-.94,0)
