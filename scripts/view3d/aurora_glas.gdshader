shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Visier der AURORA im Weltraum (Intro): dunkel getöntes Glas mit Klarlack-Spiegelung.
// Flach gesehen spiegelt es stärker und wird dichter, von vorn sieht man in die Kabine.
uniform vec4 ton : source_color = vec4(0.012, 0.018, 0.028, 1.0);
uniform float dichte = 0.80;
uniform float glanz = 0.30;
varying vec3 nl;
varying vec3 pl;

void vertex() {
	nl = NORMAL;
	pl = VERTEX;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// Blickrichtung im Schiffsraum, damit die Lichtbänder mit dem Rumpf wandern
	vec3 v = normalize((inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 r = reflect(v, normalize(nl));
	float oben = smoothstep(0.05, 0.75, r.y);
	float band = smoothstep(0.10, 0.02, abs(r.y - 0.42 - 0.10 * r.x)) * 0.8 + smoothstep(0.035, 0.0, abs(r.y - 0.60 - 0.10 * r.x)) * 0.5;
	ALBEDO = OUT(HINTED(ton.rgb));
	METALLIC = 0.2;
	SPECULAR = 0.9;
	ROUGHNESS = 0.05;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	ALPHA = clamp(dichte + 0.18 * f + 0.10 * band, 0.0, 0.98);
	// im dunklen Weltraum fehlt der helle Himmel zum Spiegeln: gedachtes Sonnen- und Nebellicht
	EMISSION = OUT(vec3(0.55, 0.68, 0.85) * (0.10 * oben + 0.35 * band) * glanz * (0.25 + 0.75 * f + 0.25 * band));
}
