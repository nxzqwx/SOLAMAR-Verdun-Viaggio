shader_type spatial;
render_mode unshaded;
uniform sampler2D frost : source_color, filter_linear_mipmap;
uniform sampler2D relief : filter_linear_mipmap;
uniform float beacon_time = -4.0;
uniform bool night = false;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	float ice = smoothstep(0.06,0.44,texture(frost,UV).g);
	ice = mix(ice,1.0-smoothstep(.04,.55,texture(relief,UV).r),.64);
	float rim = max(abs(world.x-.18)/.71,abs(world.y-1.71)/.84);
	ice = smoothstep(.01,.44,ice + .18*smoothstep(.56,1.,rim));

	float d = beacon_time - (world.x-.18)*.59 + (world.y-1.7)*.09;
	float halo = exp(-d*d*2.45);
	float core = exp(-d*d*13.0) * (1.0-.52*abs(world.y-1.83));
	vec3 cold = mix(vec3(.065,.108,.17),vec3(.31,.44,.60),ice);
	if (night) {
		cold *= vec3(.034,.056,.091);
	}
	ALBEDO = cold*(1.-.72*halo);
	EMISSION = vec3(1.,.026,.009)*(halo*.42+core*(.7+ice*.65));
	ALPHA = .58+.41*ice;
}
