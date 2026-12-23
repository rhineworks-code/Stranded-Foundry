shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled, fog_disabled;
// Figur hinter einem Hügel, Felsen oder Gebäude: nur dort als heller Umriss sichtbar, wo etwas deutlich davor steht
uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ton : source_color = vec3(0.45, 0.90, 1.0);
uniform float abstand = 0.45;

void fragment() {
	float d = texture(tiefe, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 q = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float davor = VERTEX.z - q.z / q.w;          // negativ: das Bild ist an dieser Stelle näher als die Figur
	if (-davor < abstand) {
		discard;
	}
	float rand = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	ALBEDO = ton;
	ALPHA = 0.16 + 0.62 * pow(rand, 1.6);
}
