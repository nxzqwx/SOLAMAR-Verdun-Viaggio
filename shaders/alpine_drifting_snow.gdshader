shader_type fog;

uniform float density = 0.036;

void fog() {
	vec3 p = WORLD_POSITION;
	float wind = p.x * 0.092 - p.z * 0.053 - TIME * 0.62;
	float drift = sin(wind + sin(p.z * 0.085 + TIME * 0.11) * 0.8);
	float ribbon = sin(wind * 2.45 + p.y * 0.259);
	float cloud = 0.72 + 0.20 * drift + 0.08 * ribbon;
	vec3 edge = min(UVW, 1.0 - UVW);
	float fade = smoothstep(0.0, 0.25, edge.x) * smoothstep(0.0, 0.27, edge.z);
	float base = 0.31 + 0.073 * drift;
	float altitude = smoothstep(0.0, 0.19, UVW.y) * (1.0 - smoothstep(base, base + 0.53, UVW.y));
	DENSITY = density * fade * altitude * cloud;
	ALBEDO = vec3(0.63, 0.73, 0.84);
	EMISSION = vec3(0.076, 0.109, 0.148);
}
