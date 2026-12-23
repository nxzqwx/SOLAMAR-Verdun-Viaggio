shader_type spatial;
// Soft camera-facing flakes for the chapel terrace: gentle fall, lit by the scene so the door spill catches them.
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
uniform float opacity = 0.38;

void vertex() {
	// Billboard each particle quad toward the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0),
		vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = max(0.0, 1.0 - dot(p, p));
	ALBEDO = vec3(0.88, 0.92, 1.0);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.15);
	// Flakes right at the lens fade out so they never blot the view.
	// and far ones dissolve into the fog instead of reading as stars.
	ALPHA = edge * edge * opacity * smoothstep(0.5, 1.65, -VERTEX.z) * (1.0 - smoothstep(3.5, 8.0, -VERTEX.z));
}
