shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec2 uv = vec2(atan(d.z,d.x)*0.63662,h);
	float mist = texture(clouds, uv*vec2(.5,2.4)).r;
	vec3 c = mix(vec3(.32,.146,.14),vec3(.063,.07,.111),smoothstep(-.046,.042,h+.022*mist));
	c = mix(c,vec3(.021,.055,.12),smoothstep(.06,.46,h));
	c += .013*mist;
	vec2 q = vec2(d.z-.067,h-.155);
	float radius = length(q) + step(0.,d.x);
	float relief = texture(clouds,q*13.0).r;
	c += vec3(.14,.19,.23)*exp(-radius*29.);
	c += (1.0-smoothstep(.017,.0186,radius)) * (.21 + .45*relief);
	COLOR = c;
}
