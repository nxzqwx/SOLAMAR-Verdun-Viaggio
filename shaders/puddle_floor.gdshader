shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float dry_normal_scale : hint_range(0.0, 2.5) = 1.25;
uniform float puddle_boost : hint_range(0.0, 2.0) = 0.88;
uniform float puddle_threshold : hint_range(0.0, 1.0) = 0.56;
uniform float rim_width : hint_range(0.02, 0.4) = 0.22;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	vec2 uv = UV * uv_scale;
	// Crisp low-res Nearest cobblestone pixels + high-res 512px 3D stone bevel normal & per-stone roughness!
	vec3 dry_albedo = texture(albedo_tex, uv).rgb;
	vec3 macro_n = texture(normal_tex, uv).rgb;
	float stone_rough = texture(roughness_tex, uv).r; // 0.22 damp stone crowns .. 0.92 mossy crevices

	float n_org = vnoise(world_pos.xz * 1.45) * 0.65 + vnoise(world_pos.xz * 3.9) * 0.35;
	// Mortar crevices stay matte & dark; raised damp stone crowns catch glistening candle & window specular!
	float is_mortar = smoothstep(0.65, 0.88, stone_rough);
	float wet_signal = COLOR.r * puddle_boost + (n_org - 0.48) * 0.32;

	float damp_mask = smoothstep(puddle_threshold - rim_width, puddle_threshold + 0.04, wet_signal);
	float puddle_core = smoothstep(puddle_threshold + 0.06, puddle_threshold + rim_width, wet_signal) * (1.0 - is_mortar * 0.45);

	// Rich damp stone darkening without turning the whole floor into a clipped chrome sheet
	vec3 col = dry_albedo * mix(1.0, 0.72, damp_mask) * mix(1.0, 0.78, puddle_core);

	// Silky wet stone sheen matching refs/03_lobby_atrium.jpeg (broken cobble highlights, ZERO silver puddle sheet!)
	float dry_r = mix(0.60, 0.92, stone_rough);
	float damp_r = mix(0.32, 0.85, stone_rough);
	float rough = mix(dry_r, damp_r, damp_mask);
	rough = mix(rough, 0.28, puddle_core);

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.34, 0.48, damp_mask);

	NORMAL_MAP = macro_n;
	NORMAL_MAP_DEPTH = mix(dry_normal_scale, 0.55, puddle_core);
}
