shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Geborstene Cockpitscheibe: Risse und Einschläge aus dem Bild, Staubschleier im Gegenlicht
uniform sampler2D scheibe : filter_linear_mipmap_anisotropic;
uniform vec3 sonne = vec3(0.9, 0.2, -0.4);
uniform float klar = 0.0;          // 1 = Seitenscheibe ohne Risse
varying vec3 wv;
void vertex() { wv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 t = texture(scheibe, UV).rgb;
	vec3 d = normalize(wv - CAMERA_POSITION_WORLD);
	float s = max(dot(d, normalize(sonne)), 0.0);
	float gegen = 0.10 + 0.55 * pow(s, 3.0) + 1.6 * pow(s, 24.0);
	float riss = t.r * (1.0 - klar);
	float staub = t.g * t.g;
	float ton = (t.b - 0.5) * (1.0 - klar);
	vec3 c = vec3(1.0, 0.86, 0.70) * (gegen * 0.9 + 0.12) * staub + mix(vec3(0.62, 0.70, 0.80), vec3(1.0, 0.88, 0.72), clamp(gegen, 0.0, 1.0)) * riss * (0.45 + 1.5 * gegen);
	float al = clamp(staub * (0.10 + 0.42 * gegen) + riss * 0.72 + max(ton, 0.0) * 0.07 + 0.02, 0.0, 0.92);
	ALBEDO = OUT(c / max(al, 0.05) * 0.55 * al + vec3(0.02, 0.025, 0.03));
	ALPHA = al;
}
