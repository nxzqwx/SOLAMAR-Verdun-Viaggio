extends Node

const PANES := [
	"SM_Left_Side_Glass",
	"SM_Left_Side_Glass",
	"SM_Door_Glass",
	"SM_Right_Sidelight_Glass",
	"SM_Right_Side_Glass",
]

var _panes: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _timer := Timer.new()
var _flake: QuadMesh

func setup(cabin: Node3D) -> void:
	for name in PANES:
		var pane := cabin.find_child(name, true, false) as MeshInstance3D
		if pane != null:
			_panes.append(pane)
	if _panes.is_empty():
		return

	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.98)
	texture.width = 16
	texture.height = 16
	_flake = QuadMesh.new()
	_flake.size = Vector2(1, 1)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 3
	_flake.material = material
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_send_flake)
	_timer.start(0.32)

func _send_flake() -> void:
	_timer.start(_rng.randf_range(0.48, 1.12))
	_spawn_flake(_panes[_rng.randi_range(0, _panes.size() - 1)])

func _spawn_flake(pane: MeshInstance3D) -> void:
	var bounds := pane.get_aabb()
	var side := bounds.size.x < bounds.size.z
	var center := bounds.get_center()
	var normal := Vector3(signf(center.x), 0, 0) if side else Vector3(0, 0, signf(center.z))
	var tangent := Vector3.BACK if side else Vector3.RIGHT
	var width := bounds.size.z if side else bounds.size.x
	var contact := center + tangent * width * _rng.randf_range(-0.41, 0.41)
	contact.y += bounds.size.y * _rng.randf_range(-0.40, 0.40)
	contact += normal * 0.008

	var speck := MeshInstance3D.new()
	speck.name = "WindowFlake"
	speck.mesh = _flake
	speck.material_override = _flake.material.duplicate() as StandardMaterial3D
	speck.material_override.albedo_color = Color(0.78, 0.85, 0.93, 0.70)
	speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	speck.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pane.add_child(speck)
	var size := _rng.randf_range(0.015, 0.031)
	speck.rotation.y = PI / 2.0 if side else 0.0
	speck.rotation.z = _rng.randf_range(-0.27, 0.27)
	speck.scale = Vector3(size, size * 0.84, 1)
	speck.position = contact + normal * 0.94 + Vector3.UP * 0.51 - tangent * 0.22

	var flight := speck.create_tween()
	flight.tween_property(speck, "position", contact, _rng.randf_range(0.27, 0.50))
	var trace := flight.parallel().tween_property(speck, "scale:y", size * 1.2, 0.30)
	trace.set_trans(Tween.TRANS_SINE)
	flight.tween_property(speck, "scale", Vector3(size * 1.22, size * 1.72, 1), 0.13)
	flight.tween_property(speck, "position:y", contact.y - size * 0.65, 0.34)
	flight.parallel().tween_property(speck.material_override, "albedo_color:a", 0.40, 0.34)
	flight.tween_property(speck.material_override, "albedo_color:a", 0.0, _rng.randf_range(0.85, 1.65))
	flight.tween_callback(speck.queue_free)
