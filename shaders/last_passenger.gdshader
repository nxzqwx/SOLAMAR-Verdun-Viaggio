shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform bool steel;
instance uniform float weight = 0.;
void fragment() {
	vec2 p = (UV-.5)*vec2(2.5,2.4);
	float toe = length((p-vec2(0.,-.43))*vec2(1.37,1.79));
	float heel = length(max(abs(p-vec2(0.,.59))-vec2(.34,.18),vec2(0.)))*5.;
	float arch = length((p-vec2(0.,.14))*vec2(1.93,2.3));
	float grit = fract(sin(dot(floor(UV*65.),vec2(37.43,71.22)))*924.2);
	float d = min(toe,min(heel,arch))+.21*(grit-.5);
	float rim = smoothstep(.78,1.02,d)*(.58+.42*p.x);
	float tread = smoothstep(.36,.43,abs(fract((p.y+.15*abs(p.x))*6.)-.5));
	float press = smoothstep(.0,.48,weight+.33*p.y);
	vec3 snow = mix(vec3(.026,.034,.064),vec3(.17,.22,.33),tread+.16*grit);
	ALBEDO = steel ? vec3(.79,.85,.96)*(.7+.3*grit) : mix(snow,vec3(.57,.64,.78),rim);
	ROUGHNESS = .91;
	EMISSION = steel ? vec3(.055,.078,.099) : vec3(.025,.034,.049)*rim;
	ALPHA = press*weight*(1.-smoothstep(.89,1.16,d))*(steel ? (.38+.51*grit-.33*tread) : .63+.19*grit);
}
