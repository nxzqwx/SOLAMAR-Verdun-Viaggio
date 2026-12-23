shader_type spatial;
render_mode cull_disabled;
uniform sampler2D art : source_color, filter_nearest_mipmap;
uniform bool top;
varying float height;
void vertex() {
	height = VERTEX.y;
}
void fragment() {
	if ((height > 0.024) != top) { discard; }
	ALBEDO = texture(art, UV).rgb;
	ROUGHNESS = 0.88;
}
