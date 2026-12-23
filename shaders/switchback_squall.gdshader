shader_type fog;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float wind_offset;
uniform float gust;
uniform float tread_height;

void fog() {
	// Keep the air continuous at eye height. Only shallow drifts cross the tread.
	vec3 p = WORLD_POSITION;
	float low = 1.0 - smoothstep(.08, 1.05, p.y - tread_height);
	vec2 uv = vec2(p.x - wind_offset, p.z);
	float drift = textureLod(clouds, uv * vec2(.021, .047), 2.0).r;
	float edge = 1.0 - smoothstep(10.0, 15.0, length(OBJECT_POSITION - p));
	DENSITY = edge * (.045 + .031 * gust + low * (.037 + .066 * drift));
	ALBEDO = vec3(.72,.81,.94);
	// Keep the fog tint stable. Gusts change density, not the packed emission channels.
	EMISSION = vec3(.069,.097,.144);
}
