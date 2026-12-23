shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
uniform float strength = 0.0;
uniform bool blizzard = false;
uniform bool powder = false;
void vertex() {
	// Brief motion blur along the projected wind. Cap near-lens size and
	// fade the blur when looking into the wind instead of drawing fixed streaks.
	vec3 wind = (VIEW_MATRIX * vec4(1., powder ? .04 : -.16, .12, 0.)).xyz;
	float speed = min(1.,length(wind.xy));
	vec2 axis = wind.xy / max(.001,speed);
	float depth = -(VIEW_MATRIX * MODEL_MATRIX[3]).z;
	float blur = (blizzard ? .95 : .35) * (.5 + strength);
	VERTEX.xy += axis * dot(axis,VERTEX.xy) * speed * blur;
	VERTEX.xy *= min(1.,max(.0,depth)*.45);
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(scale,0,0,0), vec4(0,scale,0,0),
		vec4(0,0,scale,0), VIEW_MATRIX * MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = max(0.0, 1.0 - dot(p,p));
	ALBEDO = vec3(0.86,0.91,1.0);
	EMISSION = vec3(0.012,0.014,0.018);
	if (blizzard) EMISSION += vec3(.08,.11,.15) * (.6 + strength);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = edge * smoothstep(.65,2.1,-VERTEX.z) * (powder ? .14 : .39) * (.76 + .42*strength);
}
