shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "colorspace.gdshaderinc"
// Haare, Brauen und Wimpern: ausgestanzt, damit sie sich nicht gegenseitig durchscheinen
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 ton = vec3(1.0);

void fragment() {
	vec4 t = texture(farbe, UV);
	float haar = 1.0 - step(0.8125, UV.x);
	ALBEDO = OUT(HINTED(t.rgb) * mix(vec3(0.5), ton, haar));
	ALPHA = clamp((t.a - 0.12) * 1.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = mix(0.30, 0.45, haar);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
