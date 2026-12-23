shader_type sky;
uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_enable;
void sky(){
	float angle = atan(EYEDIR.x,-EYEDIR.z) / 6.283185;
	float h = max(0.,asin(clamp(EYEDIR.y,-1.,1.)));
	vec2 uv = vec2(angle+.79 + TIME*.0016, .385-.33*h);
	float body = textureLod(clouds,uv,1.3).r;
	float scud = textureLod(clouds,uv*vec2(1.7,.74)+vec2(TIME*.003,.025),1.).r;
	vec3 tint = mix(vec3(.006,.009,.014),vec3(.082,.122,.15),smoothstep(.084,.48,body*.65+scud*.35));
	COLOR = mix(vec3(.002,.003,.006),tint,smoothstep(.0,.32,h));
}
