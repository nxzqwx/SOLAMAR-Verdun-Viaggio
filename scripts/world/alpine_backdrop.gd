extends Node3D

@export var source_model: PackedScene

func adopt_scenery(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var part_name := String(part.name)
		if not (
			part_name.begins_with("Alpine_")
			or part_name.begins_with("SM_Alpine_")
			or part_name.begins_with("SM_Spruce_")
		):
			continue
		part.reparent(self)
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if part_name == "Alpine_Valley_Village":
			_keep_village_clear(part)
			var chapel := preload("res://scripts/world/alpine_chapel.gd").new()
			chapel.name = "VillageChapel"
			chapel.position = Vector3(-74.0, -35.95, -97.0)
			chapel.rotation.y = 1.06
			add_child(chapel)
		elif part_name == "SM_Alpine_Slope":
			var lake := preload("res://scripts/world/alpine_frozen_lake.gd").new()
			lake.name = "FrozenLake"
			add_child(lake)
			lake.sculpt(part)
			var details := preload("res://scripts/world/alpine_slope_details.gd").new()
			details.name = "WestSlopeDetails"
			add_child(details)
			details.plant(part)
			var ridge := preload("res://scripts/world/alpine_ridge_extension.gd").new()
			ridge.name = "WestRidgeExtension"
			add_child(ridge)
			ridge.build(part)

func _keep_village_clear(village: MeshInstance3D) -> void:
	for slot in village.mesh.get_surface_count():
		var source := village.mesh.surface_get_material(slot) as BaseMaterial3D
		if source != null:
			var material := source.duplicate() as BaseMaterial3D
			material.disable_fog = true
			village.set_surface_override_material(slot, material)
