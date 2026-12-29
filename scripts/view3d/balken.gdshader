shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;
// Lebensbalken, der immer zur Kamera zeigt
uniform float anteil = 1.0;
uniform float deck = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 r = vec2(0.018, 0.2);
	bool innen = UV.x > r.x && UV.x < 1.0 - r.x && UV.y > r.y && UV.y < 1.0 - r.y;
	float x = (UV.x - r.x) / (1.0 - 2.0 * r.x);
	vec3 voll = mix(vec3(0.95, 0.12, 0.05), vec3(0.95, 0.55, 0.1), anteil);
	ALBEDO = innen ? (x < anteil ? voll : vec3(0.05, 0.02, 0.02)) : vec3(0.01);
	ALPHA = (innen ? 0.95 : 0.8) * deck;
}
