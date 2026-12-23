shader_type spatial;
uniform sampler2D albedo_map : source_color, filter_nearest_mipmap;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D roughness_map : filter_linear_mipmap;
uniform sampler2D occlusion_map : hint_default_white, filter_linear_mipmap;
uniform vec4 albedo_tint : source_color;
uniform vec4 roughness_weights;
uniform float metallic_factor;
uniform float beacon_time = -4.0;
uniform bool night = false;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	float wet = COLOR.r;
	ALBEDO = texture(albedo_map,UV).rgb * albedo_tint.rgb * mix(vec3(1.),vec3(.51,.58,.64),wet);
	ROUGHNESS = mix(dot(texture(roughness_map,UV),roughness_weights),.24,wet);
	NORMAL_MAP = texture(normal_map,UV).rgb;
	NORMAL_MAP_DEPTH = mix(.35,.11,wet);
	METALLIC = metallic_factor;
	AO = texture(occlusion_map,UV2).r;
	AO_LIGHT_AFFECT = .66;
	// Soft image of the sash in the thin water film, clipped to painted boards.
	vec3 ray = reflect(normalize(world-CAMERA_POSITION_WORLD),vec3(0.,1.,0.));
	float gust = sin(TIME*1.7)*pow(max(0.,sin(TIME*.81)),6.);
	vec2 hit = world.xy + ray.xy * (world.z+5.89)/max(.01,-ray.z);
	hit += (NORMAL_MAP.xy-.5)*(.48+.19*gust);
	vec2 pane = abs(hit-vec2(.18,1.71));
	vec2 frame = smoothstep(vec2(0.),vec2(.12),pane)*(1.-smoothstep(vec2(.55,.69),vec2(.83,1.),pane));
	vec3 sky = vec3(.12,.17,.23)*frame.x*frame.y*wet*step(world.y,.06);
	if (night) {
		sky *= vec3(.034,.056,.091);
	}

	float d = beacon_time - (hit.x-.18)*.59;
	float sweep = exp(-d*d*5.);
	EMISSION = sky*(1.-.72*sweep) + vec3(1.05,.034,.01)*sweep*frame.x*frame.y*wet*step(world.y,.06);
}
