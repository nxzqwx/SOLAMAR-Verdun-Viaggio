shader_type fog;
// The lens casts a narrow central ray inside a wider fan of illuminated snow.
uniform vec3 axis = vec3(-.9,-.43,.05);
uniform sampler2D drift : repeat_enable, filter_linear_mipmap;
uniform vec3 origin = vec3(.82,4.54,-7.4);
void fog(){
	vec3 p = WORLD_POSITION - origin;
	float d = dot(p,axis);
	float r = length(p-axis*d);
	float slope = r / max(.1,d+.18);
	float fan = 1.-smoothstep(.195,.265,slope);
	float core = exp(-slope*slope*155.);
	float fade = smoothstep(.05,.29,d)*(1.-smoothstep(2.4,9.5,d));
	vec2 uv = vec2(p.x+p.z*.55,p.y)*.055-vec2(.085,-.034)*TIME;
	float gust = textureLod(drift,uv,1.).r;
	float scatter = fade*(.36*fan+core)*mix(.55,1.35,gust)/(1.+.23*d*d);
	EMISSION = vec3(1.,.026,.009)*scatter*(24.+620.*exp(-d*1.35));
	DENSITY = .029*fan*fade;
	ALBEDO = vec3(.2,.06,.02);
}
