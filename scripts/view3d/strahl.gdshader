shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Lichtsäule über einem Kartenmarker: unten kräftig, nach oben auslaufend
uniform vec3 ton : source_color = vec3(1.0, 0.7, 0.2);
varying float h;
void vertex() {
	h = VERTEX.y / 16.0 + 0.5;
	// aus der Ferne mindestens gut sichtbar breit
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX.xz *= clamp(d * 0.035, 1.0, 6.0);
}
void fragment() {
	float f = clamp(abs(dot(normalize(NORMAL + vec3(0.0, 0.0, 1e-5)), normalize(VIEW))), 0.0, 1.0);
	float k = clamp(1.0 - h, 0.0, 1.0);
	ALBEDO = OUT(ton * 1.25);
	ALPHA = clamp(f * f * k * k * 0.60, 0.0, 1.0);
}
