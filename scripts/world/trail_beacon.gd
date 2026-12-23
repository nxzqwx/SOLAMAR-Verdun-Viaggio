extends Node3D

# Use the same tower on every crossing. Only its power state changes.
var lens: StandardMaterial3D
var time := 0.

func _ready() -> void:
	var model := preload("res://assets/models/tower.glb").instantiate()
	var running := GameState.has_flag("beacon_restarted")
	set_process(running)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not (part.name.begins_with("SM_Tower_Leg") or part.name.begins_with("SM_Tower_XBrace") or part.name in [&"SM_Tower_BeaconArm",&"SM_Tower_Ladder",&"LensGuard",&"FresnelLens",&"MotorHousing"]):
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.transform = part.transform
		add_child(copy)
		if part.name == &"FresnelLens":
			lens = StandardMaterial3D.new()
			lens.albedo_color = Color("#d81608") if running else Color("#431a14")
			lens.emission_enabled = running
			lens.emission = Color("#ff2208")
			copy.material_override = lens
	model.free()

func _process(delta: float) -> void:
	time += delta
	lens.emission_energy_multiplier = 2.+26.*pow(maxf(0.,cos((time-5.95)*TAU/7.6)),9.)
