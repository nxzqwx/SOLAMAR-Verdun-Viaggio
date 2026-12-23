shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Pulsing charred coal and glowing ember bed for the Tepidarium brick hearth.

uniform float pulse_speed : hint_range(0.2, 5.0) = 1.6;
uniform float glow_strength : hint_range(0.5, 10.0) = 4.5;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = vnoise(world_pos.xz * 12.0) * 0.6 + vnoise(world_pos.xz * 26.0) * 0.4;
	float breath = 0.78 + 0.22 * sin(TIME * pulse_speed + n * 6.28);
	float hot = smoothstep(0.38, 0.76, n);
	ALBEDO = vec3(0.06, 0.05, 0.04);
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	vec3 ember_col = mix(vec3(0.95, 0.16, 0.02), vec3(1.0, 0.62, 0.12), smoothstep(0.58, 0.85, n));
	EMISSION = ember_col * hot * breath * glow_strength;
}
