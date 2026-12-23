shader_type spatial;

uniform sampler2D snow_color : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D concrete_color : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D snow_depth : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 tracks = UV * 0.49 + vec2(0.07, 0.16);
	float depression = 1.0 - texture(snow_depth, tracks).r;
	vec3 snow = texture(snow_color, tracks).rgb;
	vec3 ground = texture(concrete_color, UV * 1.14).rgb;
	float scraped = texture(concrete_color, UV * 0.64 + depression * 0.27).r;
	float thinning = COLOR.r;
	float exposed = smoothstep(0.68, 1.15, thinning * 0.42 + scraped * 0.39 + depression * 0.68);
	vec3 packed_snow = snow * vec3(1.0, 1.02, 1.09) * (1.24 - depression * 0.57 + COLOR.g * 0.15);
	ALBEDO = mix(packed_snow, ground * vec3(0.49, 0.53, 0.57), exposed * 0.69);
	ROUGHNESS = mix(0.89, 0.54, thinning);
	NORMAL_MAP = texture(snow_normal, tracks).rgb;
	NORMAL_MAP_DEPTH = mix(0.66, 0.79, thinning);
}
