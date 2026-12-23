shader_type spatial;
render_mode unshaded;
uniform sampler2D frost : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_nearest_mipmap;
uniform float daylight = 1.0;
varying vec2 pane;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	pane = vec2((world.z + 4.5)/.9 + .5,(world.y - 1.05)/1.45);
}

void fragment() {
	vec2 uv = pane;
	float ice = texture(frost,uv).r;
	float cloud = texture(grain,uv * vec2(.85,1.4)).r;
	vec2 lead = vec2(uv.x*4.0 + uv.y*3.2, uv.x*4.0 - uv.y*3.2);
	vec2 seam = abs(fract(lead + .5) - .5);
	vec2 aa = max(fwidth(lead),vec2(.001));
	vec2 glass = smoothstep(vec2(.0),.027 + aa, seam);
	float light = .23 + .66*uv.y + .5*(cloud-.5) + 1.15*ice;
	ALBEDO = vec3(.61,.79,1.0) * daylight * light * mix(.49,1.0,glass.x*glass.y);
}
