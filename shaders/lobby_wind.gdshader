shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float age;
uniform float intensity;
varying float opacity;
varying float grain;

void vertex() {
	float id = float(INSTANCE_ID);
	bool snow = id >= 10.0;
	vec3 seed = fract(vec3(0.61803,0.41421,0.73205) * (id+1.0));
	float delay = snow ? seed.x * 2.45 : floor(id / 3.0) * 0.62 + seed.x * 0.17;
	float speed = (1.05 + seed.z * 0.49) * (0.82 + intensity * 0.18);
	float tip = (age - delay) * speed;
	float trail = snow ? 0.008 + seed.z * 0.026 : 0.37 + seed.y * 0.28;
	float u = tip - (1.0 - UV.x) * trail;
	float t = clamp(u,0.0,1.0);
	float phase = seed.y * 6.283;
	float fan = smoothstep(0.0,0.58,t);
	float curl = sin(t * 8.6 - age * 2.1 + phase);
	// The draft passes under the pendant, fans out and loses lift over the counter.
	vec3 p = vec3(2.56,1.71,0.628);
	p.z -= 3.16*t;
	p.x += 0.56*sin(3.9*t) + fan*(seed.z - 0.5)*0.82;
	p.y += 0.33*sin(t*4.4) + (seed.x-0.5)*(0.38 + fan*0.52);
	p.y += (0.035+0.12*fan)*curl;
	if (snow) {
		p.y -= t*t*0.54;
	}
	float width = snow ? 0.004 + seed.x*0.009 : 0.04 + seed.z*0.068;
	p.y += (UV.y-0.5)*width;
	VERTEX = p;
	grain = snow ? 1.0 : 0.0;
	opacity = smoothstep(0.45,1.25,distance(CAMERA_POSITION_WORLD,p))*intensity*smoothstep(0.0,0.085,u)*(1.0-smoothstep(0.51,0.87,u));
}
void fragment() {
	float edge = abs(UV.y*2.0-1.0);
	float tail = max(0.0,sin(UV.x*3.141593));
	float core = 1.0-smoothstep(0.0,0.14*tail+0.018,edge);
	float veil = (1.0-smoothstep(0.0,1.0,edge))*0.06;
	float alpha = mix(veil+core*0.12,0.85*(1.0-smoothstep(0.2,1.0,edge)),grain);
	ALBEDO = vec3(0.72,0.84,0.96);
	ALPHA = alpha * tail * opacity;
}

