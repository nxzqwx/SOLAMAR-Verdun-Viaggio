extends Node3D

# The GLB batches the door with the cabin by material. Keep whole triangles,
# UVs and baked shading intact and move the glass and handle with the panel.
func mount_door(cabin: Node3D) -> void:
	cabin.find_child("SM_Door_Glass", true, false).reparent(self)
	for label in ["Gondola_Cabin_Shell", "Gondola_Fixed_Hardware"]:
		var source := cabin.find_child(label, true, false) as MeshInstance3D
		var fixed := ArrayMesh.new()
		var moving := ArrayMesh.new()
		for slot in source.mesh.get_surface_count():
			var arrays := source.mesh.surface_get_arrays(slot)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var groups := [PackedInt32Array(), PackedInt32Array()]
			for i in range(0, indices.size(), 3):
				var panel := true
				for corner in 3:
					var v := vertices[indices[i + corner]]
					if absf(v.x) > 0.605 or v.z > -1.20 or v.y < 0.035 or v.y > 1.94:
						panel = false
						break
				groups[int(panel)].append_array(indices.slice(i, i + 3))
			for part in 2:
				if groups[part].is_empty():
					continue
				var mesh := moving if part else fixed
				arrays[Mesh.ARRAY_INDEX] = groups[part]
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				mesh.surface_set_material(mesh.get_surface_count() - 1, source.get_active_material(slot))
		source.mesh = fixed
		for i in fixed.get_surface_count():
			source.set_surface_override_material(i, null)
		var leaf := MeshInstance3D.new()
		leaf.mesh = moving
		add_child(leaf)

# Two clipped copies rotate around a crease above the gripping fingers.
func fold(ticket: MeshInstance3D) -> void:
	var paper := ticket.get_active_material(0) as StandardMaterial3D
	var flap := MeshInstance3D.new()
	flap.mesh = ticket.mesh
	ticket.add_child(flap)
	for half in [ticket, flap]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ticket_fold.gdshader")
		mat.set_shader_parameter("art", paper.albedo_texture)
		mat.set_shader_parameter("top", half == flap)
		half.material_override = mat
	var tween := ticket.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(angle: float):
		flap.rotation.x = angle
		var hinge := Vector3(0, 0.024, 0)
		flap.position = hinge - flap.basis * hinge
	, 0.0, -2.92, 0.66)
