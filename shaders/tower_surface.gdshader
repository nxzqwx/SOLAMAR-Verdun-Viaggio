shader_type spatial;
uniform sampler2D paint : source_color, filter_nearest_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D rough : filter_linear_mipmap;
uniform sampler2D baked : filter_linear_mipmap, repeat_disable;
uniform float metal;
uniform float depth;
uniform float brightness = 1.;
uniform bool wet_mask;
uniform bool window;
uniform bool snow_bounce;
void fragment() {
	float wet = wet_mask ? COLOR.r : 0.;
	vec3 color = texture(paint, UV).rgb;
	ALBEDO = color * brightness * (1.-.24*wet);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = depth;
	ROUGHNESS = mix(clamp(texture(rough, UV).g,.28,.96),.32,wet);
	METALLIC = metal;
	SPECULAR = .27;
	AO = texture(baked, UV2).r;
	AO_LIGHT_AFFECT = .67;
	if (snow_bounce) {
		EMISSION = color * vec3(.07,.1,.15);
	}
	if (window) {
		ALBEDO *= .08;
		EMISSION = color * vec3(1.,.79,.52) * 1.55;
	}
}
