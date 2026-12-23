shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform float flicker_speed = 7.5;
uniform float emission_boost = 7.0;

void vertex() {
	// Use UV.y (0 at wick base -> 1 at flame tip) and additive millimeter offsets so multi-flame
	// meshes with origin at (0,0,0) stay rock-solid on their candle wicks with gentle tip flicker!
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = TIME * flicker_speed + wp.x * 7.3 + wp.z * 5.1;
	VERTEX.x += sin(phase) * 0.004 * h;
	VERTEX.z += cos(phase * 1.27) * 0.004 * h;
	VERTEX.y += sin(phase * 1.8) * 0.006 * h;
}

void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 core = vec3(1.0, 0.96, 0.78);
	vec3 mid  = vec3(1.0, 0.62, 0.16);
	vec3 tip  = vec3(0.88, 0.24, 0.04);
	vec3 col = mix(core, mid, smoothstep(0.05, 0.58, h));
	col = mix(col, tip, smoothstep(0.55, 1.0, h));
	ALBEDO = col * emission_boost;
}
