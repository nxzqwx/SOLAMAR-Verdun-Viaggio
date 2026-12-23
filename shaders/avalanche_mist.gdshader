shader_type fog;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float wind;
uniform float ground;
uniform float strength;
uniform float sweep;
uniform vec3 across;
void fog() {
	vec3 p = WORLD_POSITION;
	vec3 rel = p-OBJECT_POSITION;
	vec2 uv = vec2(p.x-wind,p.z+.65*p.y);
	float bank = textureLod(clouds,uv*vec2(.024,.068),1.).r;
	float detail = textureLod(clouds,uv*.11+vec2(.04*wind,.01*wind),1.).r;
	float edge = 1.-smoothstep(10.,17.,length(rel));
	float height = p.y-ground;
	float low = 1.-smoothstep(.0,.24+1.15*bank,height);
	float stream = smoothstep(.26,.77,bank*.72+detail*.28);
	float density = strength*edge*(.004+.028*stream+.31*low*stream);
	float red = exp(-1.3*abs(dot(rel,across)-sweep));
	DENSITY = density;
	ALBEDO = vec3(.68,.77,.94);
	EMISSION = vec3(.11,.15,.23)*density*3.+vec3(1.,.026,.009)*red*density*5.;
}
