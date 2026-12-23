shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float progress = 0.0;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * .1031);
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}

float ice_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = (uv-.5)*vec2(1.33,1.);
	float grain = ice_noise(p*14.)*.53 + ice_noise(p*39.)*.29 + ice_noise(p*109.)*.18;
	float bloom = smoothstep(.08,.51,progress)*(1.-smoothstep(.57,.99,progress));
	float needles = ice_noise(vec2(p.x+p.y*.55,p.y)*vec2(260.,24.));
	float frost = smoothstep(.78,1.04,length(p)+.28*(grain-.5)+.66*bloom+.09*(needles-.5));
	frost *= smoothstep(0.,.24,bloom);
	float tracking = 1.-smoothstep(.0,.14,abs(progress-.54));
	float row = floor(uv.y*310.);
	float field = floor(progress*52.);
	float band = exp(-abs(uv.y-(progress-.45)*5.)*19.);
	float slip = hash(vec2(row,field))-.5;
	float snow = hash(floor(FRAGCOORD.xy*.52)+field)-.5;
	vec2 offset = vec2((.012+.085*band)*tracking*slip,0.) + (grain-.5)*p*.045*frost;
	vec3 scene = textureLod(frame,uv+offset,3.8*frost+tracking*.9).rgb;
	vec3 cold = vec3(.66,.79,.87)*(.67+grain*.46+needles*.12+snow*.095);
	vec3 col = mix(scene,cold,frost*.8);
	col += tracking*(.065+snow*.16+band*(.14+snow*.36));
	COLOR = vec4(col,1.);
}

