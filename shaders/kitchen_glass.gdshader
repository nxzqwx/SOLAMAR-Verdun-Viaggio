shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ridge : source_color, filter_linear, repeat_disable;
uniform sampler2D frost : filter_linear, repeat_disable;
uniform bool night = false;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

// Advect each layer in metres. Adjacent panes share the same storm.
float flakes(vec2 point, float scale, float speed, float seed) {
	float wind = 0.14 * TIME + 0.16 * sin(TIME * 0.91 + seed);
	vec2 grid = (point - vec2(wind, TIME * speed)) * scale + seed;
	vec2 id = floor(grid);
	vec3 hash = fract(id.xyx * vec3(0.1031,0.1030,0.0973));
	hash += dot(hash,hash.yzx + 33.33);
	vec3 random = fract((hash.xxy + hash.yzz) * hash.zyx);
	vec2 p = fract(grid) - mix(vec2(0.15),vec2(0.85),random.xy);
	p.x -= 0.23 * p.y;
	float radius = mix(0.034,0.10,random.z);
	float mask = 1.0-smoothstep(radius*0.2,radius,length(p*vec2(1.0,0.64)));
	return mask * smoothstep(0.52,0.96,random.z);
}
// One continuous view outside, with ice forming at each of the six pane edges.
void fragment() {
	vec2 pane = fract(UV * vec2(2.0,3.0));
	float ice = texture(frost,(pane-0.5)*1.1+0.5).r;
	vec2 point = vec2(world_pos.z,-world_pos.y);
	vec3 sky = texture(ridge, vec2(1.0-UV.x,0.32+0.68*UV.y)).rgb * vec3(0.77,0.84,0.96);
	vec3 distant = texture(ridge, vec2(UV.x,0.55+0.37*UV.y)).rgb;
	float bank = 0.91 - 0.16*UV.x + 0.018*sin(UV.x*6.0);
	sky = mix(sky,vec3(0.075,0.11,0.17)+distant*0.7,smoothstep(bank-0.01,bank,UV.y));
	vec3 nearby = texture(ridge, vec2(0.97-UV.x*0.75,0.02+0.74*UV.y)).rgb;
	float crest = 0.48 + 0.095*sin(4.0*UV.x-0.8) - 0.032*cos(14.0*UV.x);
	sky = mix(sky,nearby*vec3(0.45,0.55,0.62),0.48*smoothstep(crest-0.03,crest,UV.y)*(1.0-smoothstep(bank-0.01,bank,UV.y)));
	sky += 0.17 * (flakes(point,8.0,0.58,0.5) + 0.54*flakes(point,14.0,0.39,7.1));
	ALBEDO = vec3(0.025);
	SPECULAR = 0.14;
	EMISSION = mix(sky,vec3(0.37,0.48,0.59),sqrt(ice)*0.78);
	if (night) {
		EMISSION *= vec3(.034,.056,.091);
	}
	ROUGHNESS = 0.55+ice*0.35;
}
