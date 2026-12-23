shader_type spatial;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_field(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 blend = local * local * (3.0 - 2.0 * local);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), blend.x),
		blend.y
	);
}

float snow_bank(vec2 p, vec2 center, vec2 oval) {
	vec2 q = (p - center) / oval;
	float broken_edge = noise_field(p * 21.0) * 0.25;
	return 1.0 - smoothstep(0.75, 1.02, length(q) + broken_edge);
}

void fragment() {
	vec2 p = UV;
	vec2 wind = vec2(p.x + p.y * 0.48, p.y);
	float wind_scratches = noise_field(wind * vec2(4.0, 34.0));
	float frost = noise_field(wind * vec2(5.0, 12.0));
	float grain = noise_field(p * 118.0);
	float reflected_sky = dot(normalize(NORMAL), normalize(VIEW));
	vec3 ice = mix(vec3(0.060, 0.126, 0.172), vec3(0.19, 0.30, 0.36),
		clamp(frost * 0.54 + wind_scratches * 0.10 + (1.0 - reflected_sky) * 0.25, 0.0, 1.0));

	float fault = abs(p.x + 0.27 * p.y - 0.09 + 0.047 * sin(p.y * 10.1) + 0.018 * sin(p.y * 24.0));
	float twig = abs(p.x - 0.47 * p.y + 0.13 + 0.030 * sin(p.y * 16.0));
	float fractures = (1.0 - smoothstep(0.005, 0.012, fault)) * smoothstep(-0.88, -0.63, p.y);
	fractures = max(fractures, (1.0 - smoothstep(0.002, 0.008, twig)) * (1.0 - smoothstep(0.23, 0.47, p.y)));
	ice = mix(ice, vec3(0.52, 0.64, 0.72), fractures * 0.58);
	ice += vec3(grain * 0.028);

	// Wind leaves separate banks on the outlet and in the sheltered cove.
	float drift = snow_bank(wind, vec2(-0.48, 0.72), vec2(0.61, 0.23));
	drift = max(drift, snow_bank(wind, vec2(0.60, -0.48), vec2(0.49, 0.15)));
	drift = max(drift, snow_bank(wind, vec2(0.21, -0.82), vec2(0.41, 0.15)));
	float dust = smoothstep(0.64, 0.91, frost * 0.68 + wind_scratches * 0.32);
	vec3 snow = mix(vec3(0.28, 0.38, 0.46), vec3(0.49, 0.59, 0.66), grain * 0.56 + 0.15);
	ALBEDO = mix(ice, snow, max(drift * 0.95, dust * 0.54));
	EMISSION = ALBEDO * 0.13;
	ROUGHNESS = mix(0.40, 0.94, max(drift, dust));
	SPECULAR = 0.46;
}
