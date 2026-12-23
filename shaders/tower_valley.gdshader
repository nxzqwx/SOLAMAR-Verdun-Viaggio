shader_type fog;
uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
void fog(){
	vec3 p = WORLD_POSITION;
	vec2 uv = p.xz * vec2(.003,.005);
	float billow = textureLod(cloud_map,uv+vec2(TIME*.013,0.),1.).r;
	float small = textureLod(cloud_map,uv*2.7+vec2(TIME*.032,.12),1.).r;
	float bank = 1.-smoothstep(-10.,-3.,p.y - (billow-.5)*5.-(small-.5)*2.);
	DENSITY = bank*(.1+.35*billow*billow);
	ALBEDO = vec3(.52,.61,.74);
	EMISSION = vec3(.018,.026,.043)*(.58+billow*.64);
}
