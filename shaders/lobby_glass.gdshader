shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ridge : source_color, filter_linear, repeat_disable;
uniform sampler2D frost : filter_linear, repeat_disable;
uniform float draft = 0.0;
uniform bool night = false;
uniform bool whiteout = false;
varying vec3 world_pos;
varying vec3 facing;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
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
void fragment(){
	vec2 uv = UV;
	vec3 sky = texture(ridge,vec2(uv.x,0.37+0.53*uv.y)).rgb * vec3(0.54,0.62,0.78);
	float bank = 0.72 + 0.047*sin(uv.x*4.8-0.8) - 0.065*cos(uv.x*3.0);
	sky = mix(sky,vec3(0.17,0.24,0.37),smoothstep(bank-0.004,bank,uv.y));
	sky = mix(sky,vec3(0.24,0.32,0.43),smoothstep(0.81,0.82,uv.y + 0.033*sin(uv.x*6.0)));
	float along = abs(facing.x) > 0.5 ? world_pos.z + 27.1 : -world_pos.x;
	vec2 point = vec2(along, -world_pos.y);
	float gust = 0.68 + 0.25*sin(2.4*along - TIME*0.72 + world_pos.y);
	sky += (gust + 0.35*draft) * vec3(0.48) * (flakes(point,7.0,0.58,0.5) + 0.65*flakes(point,12.0,0.39,7.1) + 0.34*flakes(point,19.0,0.25,18.3));
	float ice = texture(frost,uv).r;
	if (whiteout && world_pos.z > .55) {
		float plume = smoothstep(.1,.95,1.9-world_pos.y+.12*sin(3.*along-TIME));
		sky = mix(sky,vec3(.48,.49,.63),plume*.85);
		sky += flakes(point+vec2(TIME,0.),13.,.08,4.)*.52;
		sky += vec3(.6,.026,.008)*exp(-4.*abs(mod(TIME*1.6+along,12.16)-6.));
	}
	if (world_pos.z > 0.88 && world_pos.x > 2.55 && world_pos.x < 3.25) {
		ice = 0.0;
	}
	ALBEDO = vec3(0.016);
	SPECULAR = 0.14;
	EMISSION = mix(sky,vec3(0.46,0.55,0.67),ice*0.76);
	if (night) {
		EMISSION *= vec3(.034,.056,.091);
	}
	ROUGHNESS = 0.55+ice*0.35;
}




