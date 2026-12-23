shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

uniform vec3 shallow_color : source_color = vec3(0.07, 0.38, 0.45);
uniform vec3 deep_color : source_color = vec3(0.012, 0.085, 0.125);
uniform vec3 caustic_tint : source_color = vec3(0.64, 0.96, 0.98);
uniform float absorption : hint_range(0.2, 5.0) = 1.65;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.012;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.048;
uniform float ripple_speed : hint_range(0.0, 2.0) = 0.26;
uniform float caustic_strength : hint_range(0.0, 2.0) = 0.42;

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

float caustic_pattern(vec2 p, float t) {
	float n1 = vnoise(p * 2.2 + vec2(t * 0.24, -t * 0.16));
	float n2 = vnoise(p * 3.4 + vec2(-t * 0.20, t * 0.25) + n1 * 1.15);
	float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
	return pow(clamp(ridge, 0.0, 1.0), 3.5);
}

float water_height(vec2 p, float t) {
	// Anisotropic gentle ripples stretching horizontally for crisp wavy vertical window reflections!
	vec2 rp = vec2(p.x * 0.85, p.y * 1.45);
	float h = 0.0;
	h += vnoise(rp * 2.4 + vec2(t * 0.30, t * 0.14)) * 0.55;
	h += vnoise(rp * 5.8 + vec2(-t * 0.24, t * 0.36)) * 0.30;
	h += vnoise(rp * 11.2 + vec2(t * 0.40, -t * 0.28)) * 0.15;
	return h;
}

void vertex() {
	NORMAL = vec3(0.0, 1.0, 0.0);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * ripple_speed;
	vec2 wp = world_pos.xz;

	// Crisp gentle wavy surface normal -> authentic vertical reflections of columns & bright left windows!
	float eps = 0.05;
	float h0 = water_height(wp, t);
	float hx = water_height(wp + vec2(eps, 0.0), t);
	float hz = water_height(wp + vec2(0.0, eps), t);
	vec3 wave_n = normalize(vec3((h0 - hx) * ripple_strength * 12.0, 1.0, (h0 - hz) * ripple_strength * 12.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_n, 0.0)).xyz);

	float depth_raw = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float scene_depth = -view_scene.z;
	float frag_depth = -VERTEX.z;
	float water_depth = clamp(scene_depth - frag_depth, 0.0, 2.5);

	vec2 refr_uv = clamp(SCREEN_UV + wave_n.xz * refraction_strength * clamp(water_depth, 0.0, 1.0), vec2(0.002), vec2(0.998));
	vec3 behind_col = texture(SCREEN_TEXTURE, refr_uv).rgb;

	float absorb = 1.0 - exp(-water_depth * absorption);
	vec3 water_tint = mix(shallow_color, deep_color, smoothstep(0.08, 1.10, water_depth));

	// Caustics respond to real light hitting the submerged mosaic floor (bright inside window patches, quiet in shadow!)
	float behind_lum = dot(behind_col, vec3(0.299, 0.587, 0.114));
	float c1 = caustic_pattern(wp * 0.9, t);
	float c2 = caustic_pattern(wp * 1.25 + vec2(2.7, 1.4), -t * 0.78);
	float caustic = (c1 + c2) * 0.5 * caustic_strength * smoothstep(0.03, 0.30, water_depth) * smoothstep(0.04, 0.35, behind_lum);

	// Rich cool turquoise-teal pool where sunlit mosaic patches glow cleanly through the water!
	vec3 sub_col = behind_col * mix(vec3(1.0), vec3(0.36, 0.86, 0.94), absorb * 0.88);
	sub_col = mix(sub_col, water_tint, clamp(absorb * 0.40, 0.0, 0.52));
	sub_col += caustic_tint * caustic * 0.26;

	// Fresnel drives crisp wavy reflections of West windows & columns without harsh white clipping
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.03 + 0.54 * pow(1.0 - ndotv, 4.2);

	ALBEDO = mix(sub_col, deep_color * 0.62, fresnel * 0.50);
	ROUGHNESS = 0.065;
	METALLIC = 0.0;
	SPECULAR = 0.62;
	ALPHA = 1.0;
}
