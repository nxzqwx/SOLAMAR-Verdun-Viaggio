shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 emission_tint : source_color = vec4(0.0);
uniform float emission_energy = 0.0;
uniform float normal_depth = 0.5;
uniform float metallic_factor = 0.0;
uniform vec4 roughness_weights = vec4(1.0, 0.0, 0.0, 0.0);
uniform bool baked_occlusion = false;
uniform bool painted_wetness = false;
uniform bool trail = false;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 coordinates = trail ? world_position.xz * 0.37 : UV;
	ALBEDO = texture(albedo_map, coordinates).rgb * albedo_tint.rgb;
	NORMAL_MAP = texture(normal_map, coordinates).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = dot(texture(roughness_map, UV), roughness_weights);
	if (painted_wetness) {
		float wetness = COLOR.r;
		ALBEDO *= mix(1.0, 0.72, wetness);
		ROUGHNESS = mix(ROUGHNESS, 0.40, wetness);
	}
	METALLIC = metallic_factor;
	EMISSION = emission_tint.rgb * emission_energy;
	AO = baked_occlusion ? texture(occlusion_map, UV2).r : 1.0;
	AO_LIGHT_AFFECT = 0.66;

}
