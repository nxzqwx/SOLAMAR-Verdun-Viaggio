shader_type fog;

void fog() {
	vec3 p = (UVW - vec3(0.5)) * vec3(2.35, 2.4, 2.44);
	float drop = clamp((1.17 - p.y) / 2.32, 0.0, 1.0);
	vec2 axis = mix(vec2(0.065, -0.38), vec2(-0.06, 0.37), drop);
	float radius = mix(0.085, 0.86, drop);
	float radial = length((p.xz - axis) * vec2(1.0, 0.86));
	float cone = 1.0 - smoothstep(radius * 0.44, radius, radial);
	float ends = smoothstep(0.0, 0.07, drop) * (1.0 - smoothstep(0.77, 1.0, drop));
	DENSITY = cone * ends * mix(0.17, 0.044, drop);
	ALBEDO = vec3(0.86, 0.71, 0.50);
	EMISSION = vec3(0.25, 0.10, 0.029) * cone * ends * (1.0 - drop) * 0.23;
}
