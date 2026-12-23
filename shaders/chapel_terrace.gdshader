shader_type spatial;

uniform sampler2D powder : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, repeat_disable;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	// Blend across the two exported snow surfaces along the winding boot track.
	vec2 uv = ground * .48;
	float center = -.4 * clamp((ground.y-3.4)/3.8,0.,1.)
		- clamp((ground.y-7.2)/4.3,0.,1.) - .2 * clamp((ground.y-11.5)/3.,0.,1.);
	float grain = texture(powder,uv*.31).r;
	float lane = 1.0 - smoothstep(.36,1.06,abs(ground.x-center) + .42*(grain-.5));
	ALBEDO = texture(powder,uv).rgb * mix(vec3(.86,.9,.97),vec3(.62,.69,.79),lane);
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = mix(.34,.18,lane);
	ROUGHNESS = mix(.91,.59,lane);
	AO = texture(occlusion,UV2).r;
	AO_LIGHT_AFFECT = .66;
}
