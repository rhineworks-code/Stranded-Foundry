shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Lichtkegel in dunstiger Nachtluft: UV.y = 0 an der Lampe, 1 am Boden
uniform vec3 col = vec3(1.0, 0.85, 0.6);
uniform float power = 0.0;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0001, 1.0), 1.6);
	float d = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.35);
	float mote = 0.65 + 0.7 * texture(macro, wp.xz * 0.12 + vec2(TIME * 0.010, wp.y * 0.1 - TIME * 0.006)).r;
	ALBEDO = OUT(col * edge * d * mote * power);
}
