shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 wax_base : source_color = vec3(0.86, 0.78, 0.62);
uniform vec3 glow_color : source_color = vec3(1.0, 0.68, 0.22);
uniform float glow_strength : hint_range(0.0, 5.0) = 1.8;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	// Top ~35% of each pillar candle glows warmly from the wick inside the translucent beeswax!
	float top_glow = smoothstep(0.16, 0.34, local_y);
	ALBEDO = mix(wax_base * 0.88, wax_base, top_glow);
	ROUGHNESS = 0.48;
	METALLIC = 0.0;
	SPECULAR = 0.40;
	EMISSION = glow_color * (top_glow * top_glow) * glow_strength;
}
