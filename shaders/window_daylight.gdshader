shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform sampler2D sky_tex : source_color, filter_nearest, repeat_disable;
uniform float brightness : hint_range(0.5, 6.0) = 1.85;

void fragment() {
	// Flip V if needed so hazy treeline sits at window bottom & bright pale sky at top
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 col = texture(sky_tex, uv).rgb;
	// Subtle antique window frame vignette
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	col *= mix(0.76, 1.0, smoothstep(0.0, 0.12, edge));
	ALBEDO = col * brightness;
}
