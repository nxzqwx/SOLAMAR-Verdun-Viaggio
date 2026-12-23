shader_type spatial;
uniform sampler2D powder : source_color, filter_nearest_mipmap;
uniform sampler2D track : source_color, filter_nearest_mipmap;
uniform sampler2D powder_n : hint_normal, filter_linear_mipmap;
uniform sampler2D track_n : hint_normal, filter_linear_mipmap;
uniform sampler2D powder_r : filter_linear_mipmap;
uniform sampler2D track_r : filter_linear_mipmap;
uniform sampler2D baked : filter_linear_mipmap, repeat_disable;

void fragment() {
	float wear = COLOR.g;
	ALBEDO = mix(texture(powder, UV).rgb, pow(texture(track, UV).rgb, vec3(1.45)) * 0.81, wear) * (1.0 - 0.18 * COLOR.r);
	NORMAL_MAP = mix(texture(powder_n, UV).rgb, texture(track_n, UV).rgb, wear);
	NORMAL_MAP_DEPTH = 0.52;
	ROUGHNESS = mix(mix(texture(powder_r, UV).g, texture(track_r, UV).g, wear), 0.48, COLOR.r);
	AO = texture(baked, UV2).r;
	AO_LIGHT_AFFECT = 0.67;
}

