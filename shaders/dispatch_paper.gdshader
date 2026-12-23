shader_type spatial;
uniform sampler2D pages : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap, repeat_disable;
void vertex() {
	// The atlas spans the two open leaves. Keep the stitched spine in the gutter.
	vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	UV = vec2(.5,.5) + vec2(world.x,world.z+2.69)*vec2(1.86,2.38);
}
void fragment() {
	vec3 fibre = texture(pages,UV).rgb;
	ALBEDO = mix(vec3(.68,.56,.42),fibre,.61)*.36;
	NORMAL_MAP = texture(grain,UV).rgb;
	NORMAL_MAP_DEPTH = .13;
	ROUGHNESS = .92;
}
