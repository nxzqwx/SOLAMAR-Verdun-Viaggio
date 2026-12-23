shader_type sky;
uniform bool dawn = false;
uniform bool trail_moonlight = false;
uniform sampler2D storm : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
	float heading = atan(EYEDIR.x, -EYEDIR.z) / 6.283185;
	float altitude = asin(clamp(EYEDIR.y, 0.0, 1.0));
	// Preserve the low cloud framing. Compress the upper hemisphere before the pole.
	float v = 0.401 - min(altitude, 0.36) * 0.61
		- 0.173 * (1.0 - exp(-max(altitude - 0.36, 0.0) * 3.526));
	float luma = textureLod(storm, vec2(heading + 0.745, v), 0.5).r;
	float light = smoothstep(0.065, 0.42, luma);
	vec3 sky = mix(vec3(0.009, 0.016, 0.029), vec3(0.049, 0.079, 0.119), light);
	vec3 horizon = vec3(0.032, 0.053, 0.077);
	sky = mix(sky, vec3(0.013, 0.023, 0.038), smoothstep(0.86, 1.55, altitude));
	COLOR = mix(horizon, sky, smoothstep(0.0, 0.21, altitude));
	if (trail_moonlight && !dawn) {
		// Diffuse light through the high clouds behind the service ridge.
		float glow = max(dot(EYEDIR,normalize(vec3(.18,.58,-1.))),0.);
		COLOR += vec3(.064,.112,.173) * pow(glow,7.) * (.63+.37*light);
	}
	if (dawn) {
		float y = EYEDIR.y;
		vec3 haze = mix(vec3(.26,.185,.32),vec3(.85,.366,.38),smoothstep(-.17,.015,y));
		vec3 upper = mix(vec3(.145,.118,.254),vec3(.035,.068,.15),smoothstep(.08,.58,y));
		vec3 clouds = mix(vec3(.087,.073,.15),vec3(.47,.32,.428),light);
		COLOR = mix(haze,upper,smoothstep(.012,.205,y+.05*light));
		COLOR = mix(COLOR,clouds,.46*light*smoothstep(.025,.16,y));
	}
}
