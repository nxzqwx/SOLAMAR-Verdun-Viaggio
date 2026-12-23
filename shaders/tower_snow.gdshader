shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform float far_limit = 16.;
uniform float opacity = .6;
uniform float blur = .05;
void vertex() {
	vec3 v = (VIEW_MATRIX * vec4(.96,-.43,.16,0.)).xyz;
	vec2 dir = v.xy / max(length(v.xy),.0001);
	float z = -(VIEW_MATRIX*MODEL_MATRIX[3]).z;
	float k = length(MODEL_MATRIX[0].xyz);
	float stretch = blur*length(v.xy) * (.6+.4*sin(MODEL_MATRIX[3].z*2.7));
	VERTEX.xy = (VERTEX.xy*k + dir*dot(dir,VERTEX.xy)*stretch)*min(1.,max(0.,z)*.67);
	MODELVIEW_MATRIX = mat4(vec4(1,0,0,0),vec4(0,1,0,0),vec4(0,0,1,0),VIEW_MATRIX*MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p = UV*2.-1.;
	float soft = max(0.,1.-dot(p,p));
	ALBEDO=vec3(.36,.39,.45);
	EMISSION=vec3(.051,.056,.063);
	ALPHA = soft*soft*opacity*smoothstep(.32,1.3,-VERTEX.z)*(1.-smoothstep(far_limit*.31,far_limit,-VERTEX.z));
}
