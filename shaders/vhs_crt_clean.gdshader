shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float crt_curvature : hint_range(0.0, 0.05) = 0.0015;
uniform float chroma_aberration : hint_range(0.0, 0.005) = 0.00035;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.20;
uniform float vhs_bar_height : hint_range(0.0, 0.05) = 0.005;
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.03;

float bayer4(vec2 frag_coord) {
	int x = int(mod(frag_coord.x, 4.0));
	int y = int(mod(frag_coord.y, 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		0.0,  8.0,  2.0, 10.0,
		12.0, 4.0, 14.0,  6.0,
		3.0, 11.0,  1.0,  9.0,
		15.0, 7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;
	float r2 = dot(centered, centered);
	vec2 warped = uv + centered * (r2 * crt_curvature);

	// Very subtle edge frame (open & airy like refs/03_lobby_atrium.jpeg, no heavy black border)
	vec2 edge_d = abs(warped * 2.0 - 1.0);
	float bezel = smoothstep(0.998, 1.004, max(edge_d.x, edge_d.y));

	float in_bar = step(1.0 - vhs_bar_height, warped.y);
	float bar_jitter = (hash12(vec2(floor(warped.y * 240.0), floor(TIME * 24.0))) - 0.5) * 0.005 * in_bar;
	vec2 sample_uv = clamp(warped + vec2(bar_jitter, 0.0), vec2(0.001), vec2(0.999));

	float cr = texture(screen_tex, sample_uv + vec2(chroma_aberration, 0.0)).r;
	float cg = texture(screen_tex, sample_uv).g;
	float cb = texture(screen_tex, sample_uv - vec2(chroma_aberration, 0.0)).b;
	vec3 col = vec3(cr, cg, cb);

	// Neutral-clean late-90s analog tape tone preserving cool daylight vs. warm candle contrast
	col = mix(col, pow(max(col, vec3(0.0001)), vec3(0.99, 0.99, 0.985)), 0.35);

	float snow = (hash12(floor(FRAGCOORD.xy * 0.5) + TIME * 60.0) - 0.5) * 0.09 * in_bar;
	col += vec3(snow);

	col += vec3(bayer4(FRAGCOORD.xy) * (dither_strength / 64.0));

	float vig = 1.0 - r2 * vignette_strength;
	col *= clamp(vig, 0.88, 1.0);
	col = mix(col, vec3(0.02, 0.02, 0.02), bezel);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
