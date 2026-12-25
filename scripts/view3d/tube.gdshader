shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Glasröhre der Hypertube: am Rand dichter und heller, innen ziehen Luftschlieren vorbei (UV.x = Strecke in Kacheln)
uniform float innen = 0.0;       // 1: Kamera sitzt in der Röhre

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rand = pow(f, 2.6);
	float zug = fract(sin(floor(UV.y * 22.0) * 91.7) * 437.5);
	float s = smoothstep(0.80, 1.0, fract(UV.x * 0.11 - TIME * (0.6 + zug) + zug * 7.0)) * step(0.55, zug);
	vec3 c = mix(vec3(0.16, 0.34, 0.40), vec3(0.62, 0.84, 0.90), rand);
	ALBEDO = OUT(c);
	EMISSION = OUT(vec3(0.25, 0.75, 0.85) * s * mix(0.25, 0.9, innen));
	ALPHA = clamp(mix(0.13 + rand * 0.55, 0.05 + rand * 0.10, innen) + s * 0.18, 0.0, 0.85);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
