shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D rock : source_color, filter_nearest_mipmap, repeat_enable;
varying vec3 slope_normal;
void vertex() {
	slope_normal = NORMAL;
}
void fragment() {
	vec3 n = normalize(slope_normal);
	float stone = texture(rock, UV * vec2(0.36, 0.53)).r;
	float snow = smoothstep(0.45, 0.72, abs(n.y) + stone * 0.76 - COLOR.b * 0.46);
	float shade = 0.38 + 0.62 * max(0.0, dot(n, normalize(vec3(-0.74, 0.56, 0.28))));
	vec3 slate = mix(vec3(0.004, 0.009, 0.016), vec3(0.031, 0.051, 0.082), snow);
	vec3 ridge = slate * (0.72 + stone * 0.9) * shade;
	ALBEDO = mix(ridge, vec3(0.032, 0.053, 0.077), mix(COLOR.g, 1.0, smoothstep(0.19, 0.88, COLOR.b)));
}


