shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Multi-layered animated scrolling-noise fireplace flame (blackbody red -> orange -> gold -> white core).

uniform float speed : hint_range(0.2, 6.0) = 2.4;
uniform float intensity : hint_range(0.5, 12.0) = 5.2;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Flip UV.y so v=0 is bottom (logs) and v=1 is top (tapered flame tips) in Godot glTF UVs!
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float t = TIME * speed;

	// Tapered flame silhouette: wide at log base (v=0), dancing narrow tongues at top (v=1)
	float cx = (uv.x - 0.5) * 2.0;
	float width_profile = mix(0.92, 0.08, pow(uv.y, 0.68));
	float horiz = 1.0 - smoothstep(width_profile * 0.28, width_profile, abs(cx));

	// Dual upward-scrolling turbulence layers
	float n1 = fbm(vec2(uv.x * 4.5, uv.y * 3.4 - t * 1.25));
	float n2 = fbm(vec2(uv.x * 8.2 + 1.7, uv.y * 5.8 - t * 2.05));
	float turb = n1 * 0.62 + n2 * 0.38;

	float base_fade = smoothstep(0.0, 0.12, uv.y);
	float top_fade = 1.0 - smoothstep(0.36, 0.96, uv.y + (turb - 0.5) * 0.52);
	float flame = clamp(horiz * base_fade * top_fade * (0.42 + turb * 1.18), 0.0, 1.0);

	// Rich blackbody temperature ramp without pure-white clipping
	vec3 col_outer = vec3(0.88, 0.12, 0.01);
	vec3 col_mid   = vec3(1.00, 0.44, 0.05);
	vec3 col_core  = vec3(1.00, 0.86, 0.44);

	vec3 col = mix(col_outer, col_mid, smoothstep(0.18, 0.54, flame));
	col = mix(col, col_core, smoothstep(0.62, 0.92, flame));

	float alpha = smoothstep(0.14, 0.60, flame);
	ALBEDO = col * intensity;
	ALPHA = alpha;
}
