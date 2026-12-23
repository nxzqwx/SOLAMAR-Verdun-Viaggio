shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_map : source_color, filter_nearest_mipmap, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D occlusion_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float relief;
uniform float metal;
uniform float roughness;
uniform bool damp;
uniform bool bulb;
uniform bool reflector;
uniform float freeze = 0.0;
varying vec3 room_pos;

void vertex() {
	room_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float wet = damp ? COLOR.r : 0.0;
	ALBEDO = texture(albedo_map, UV).rgb * tint.rgb * mix(vec3(1.0), vec3(0.51,0.58,0.64), wet);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = mix(relief, 0.11, wet);
	ROUGHNESS = mix(texture(roughness_map, UV).g * roughness, 0.24, wet);
	METALLIC = metal;
	AO = texture(occlusion_map, UV2).r;
	AO_LIGHT_AFFECT = 0.68;
	if (reflector) {
		EMISSION = vec3(1.0,0.57,0.18) * ((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).y < -0.1 ? 0.78 : 0.075);
	}
	if (bulb) {
		EMISSION = vec3(1.0,0.72,0.38) * 13.0;
	}

	if (freeze > 0.) {
		// The cold front travels down across the shelves, following the grain.
		float grain = texture(roughness_map, UV).g + NORMAL_MAP.x * .4;
		float ridge = sin(room_pos.x*8.+room_pos.z*5.)*.055 + sin(room_pos.z*11.-room_pos.x*17.)*.03;
		float edge = room_pos.y + ridge + .38*(grain-.85) - mix(2.98,-.6,freeze);
		float ice = smoothstep(-.16,.11,edge);
		ALBEDO = mix(ALBEDO,vec3(.46,.59,.65),ice*.87);
		ROUGHNESS = mix(ROUGHNESS,.43,ice);
		EMISSION *= 1.-smoothstep(.0,.13,freeze);
		EMISSION += vec3(.32,.54,.73)*(.45*ice + .18*exp(-abs(edge)*24.))*grain;
	}
}
