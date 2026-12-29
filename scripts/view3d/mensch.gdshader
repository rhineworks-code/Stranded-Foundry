shader_type spatial;
render_mode cull_disabled;
#include "colorspace.gdshaderinc"
// Haut, Kleidung, Schuhe und Augen aus einem Blatt (tools/leute/leute.py): links die Haut, rechts oben die Kleidung.
// Im Feld der Kleidung sagt das Alpha, wo das Oberteil liegt – nur das wird umgefärbt
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normale : hint_normal, filter_linear_mipmap_anisotropic;
uniform float dreh = 0.0;          // Farbdrehung des Oberteils
uniform float dunkel = 1.0;        // Hose und Jacke heller oder dunkler

vec3 farbton(vec3 c, float w) {
	const vec3 k = vec3(0.57735);
	float a = w * 6.2831853;
	return max(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), vec3(0.0));
}

void fragment() {
	vec4 t = texture(farbe, UV);
	vec3 c = HINTED(t.rgb);
	float haut = 1.0 - step(0.5, UV.x);
	float kleid = step(0.5, UV.x) * (1.0 - step(0.5625, UV.y));
	float auge = step(0.8125, UV.x) * step(0.8125, UV.y);
	c = mix(c, mix(c * dunkel, farbton(c, dreh), clamp((t.a - 0.05) * 1.1, 0.0, 1.0)), kleid);
	ALBEDO = OUT(c);
	ROUGHNESS = mix(mix(0.92, 0.58, haut), 0.10, auge);
	SPECULAR = mix(mix(0.25, 0.42, haut), 0.6, auge);
	NORMAL_MAP = texture(normale, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	// Haut lässt etwas Licht durch
	BACKLIGHT = vec3(0.10, 0.035, 0.02) * haut;
}
