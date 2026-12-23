shader_type spatial;
uniform sampler2D albedo_map : source_color, filter_nearest_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D roughness_map : filter_linear_mipmap;
uniform sampler2D occlusion_map : filter_linear_mipmap, repeat_disable;

void fragment() {
	ALBEDO = texture(albedo_map, UV).rgb * vec3(0.55,0.12,0.12);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.29;
	ROUGHNESS = texture(roughness_map, UV).g;
	AO = texture(occlusion_map, UV2).r;
	AO_LIGHT_AFFECT = 0.67;
}

void light() {
	// Only the hand lamp is a local light on the pass.
	float gain = LIGHT_IS_DIRECTIONAL ? 0.0 : 3.8 * smoothstep(0.98, 0.999, dot(VIEW, LIGHT));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) * (0.36 + gain) / PI;
}


