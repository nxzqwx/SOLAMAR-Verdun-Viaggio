shader_type spatial;
render_mode cull_disabled;
uniform sampler2D paper : source_color, filter_nearest_mipmap;
uniform bool punched = false;
uniform float reflectance = 1.;
varying vec2 sheet;
void vertex() {
	sheet = VERTEX.xy;
}
void fragment() {
	// Press axis relative to the centre of the ticket in its insertion pose.
	vec2 cut = sheet-vec2(-.029,.064);
	if (punched && (length(cut)<.006 || length(cut-vec2(.005,-.004))<.0026)) {
		discard;
	}
	// Match the hinge where the passenger folded the ticket in the cabin.
	float fold = sheet.y-.024;
	float dogear = sheet.y-.68*sheet.x+.062;
	float seam = min(abs(fold),abs(dogear));
	float dye = .73+.17*exp(-seam*650.)-.42*exp(-abs(seam-.0011)*1600.);
	ALBEDO = texture(paper,UV).rgb*dye*reflectance;
	ROUGHNESS = 0.9;
}
