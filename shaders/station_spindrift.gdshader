shader_type fog;
void fog() {
	vec3 p = WORLD_POSITION;
	vec2 d = p.xz - vec2(-3.4, 7.52);
	float r = length(d);
	float valley = smoothstep(0.0, 18.0, -d.y) *
		(1.0 - smoothstep(0.16, 0.58, abs(d.x - d.y * 0.065) / max(r, 1.0)));
	float rear = smoothstep(0.0, 24.0, d.y);
	float gust = sin(p.x * 0.11 + p.z * 0.065 + TIME * 0.25);
	float billow = sin(p.z * 0.21 - p.x * 0.13 + gust + TIME * 0.13);
	float curls = sin(p.y * 0.72 + 1.8 * gust + billow + TIME * 0.18);
	float top = 5.0 + gust * 5.0 + billow * 2.2 + curls * 1.5;
	float bank = 1.0 - smoothstep(top - 14.0, top + 14.0, p.y);
	float near_fade = smoothstep(7.0, 28.0, r);
	float mist = (0.030 + rear * 0.112) * (1.0 - 0.89 * valley);
	DENSITY = mist * near_fade * bank * (0.83 + billow * 0.17 + curls * 0.19);
	ALBEDO = vec3(0.24, 0.28, 0.34);
	EMISSION = vec3(0.023, 0.033, 0.054) * (1.0 + 0.22 * curls + 0.14 * billow);
}


