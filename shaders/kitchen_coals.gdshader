shader_type spatial;

uniform sampler2D fuel : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 bed = texture(fuel, UV).rgb;
	float heat = 0.93 + 0.07 * sin(3.1 * TIME + 13.0 * UV.x)
		+ 0.045 * sin(5.4 * TIME - 21.0 * UV.y);
	ALBEDO = bed * 0.25;
	EMISSION = bed * vec3(3.0, 6.5, 1.7) * heat;
	ROUGHNESS = 0.95;
	AO = texture(occlusion, UV2).r;
	AO_LIGHT_AFFECT = 0.66;
}
