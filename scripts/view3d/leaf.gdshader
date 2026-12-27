shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Zweige aus Blattkarten. COLOR.r = Verschattung in der Krone, COLOR.g = Zufall, COLOR.b = Instanzton.
// Ast- und Blattbewegung aus dem Windfeld, dazu Flattern an den Blattspitzen.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec3 tint = vec3(1.0);
uniform vec3 alt = vec3(1.0);              // Farbabweichung einzelner Zweige
uniform vec3 through = vec3(0.45, 0.60, 0.22);
uniform float glow = 0.0;
uniform float stiff = 1.0;
uniform float flutter = 1.0;
uniform float druck = 0.0;                 // Unterholz weicht der Figur aus
#include "res://scripts/view3d/fade.gdshaderinc"
varying vec3 wpos;
varying vec4 vc;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float tipk = 1.0 - UV.y;
	vec3 o = wind_offset(VERTEX, origin, stiff);
	o += NORMAL * sin(TIME * 5.3 + VERTEX.x * 7.0 + VERTEX.y * 9.0 + VERTEX.z * 5.0) * 0.020 * tipk * flutter * min(wind, 2.0);
	o.y += sin(TIME * 3.1 + VERTEX.z * 6.0 + COLOR.g * 20.0) * 0.022 * tipk * flutter * wind;
	VERTEX += o;
	if (druck > 0.0) {
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 weg = w0.xz - player_pos.xz;
		float nah = 1.0 - smoothstep(0.10, 0.75, length(weg));
		nah *= smoothstep(0.02, 0.30, VERTEX.y) * step(abs(w0.y - player_pos.y), 1.6);
		vec3 stoss = vec3(normalize(weg + vec2(0.001)) * nah * druck, -nah * druck * 0.75).xzy;
		VERTEX += (inverse(mat3(MODEL_MATRIX)) * stoss);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	vec3 c = HINTED(t.rgb);
	float a = t.a;
	if (!IN_SHADOW_PASS && ausgeblendet(wpos, FRAGCOORD.xy)) a = 0.0;
	float ao = vc.r;
	c *= mix(vec3(1.0), alt, vc.g) * tint * mix(0.30, 1.12, ao) * (0.85 + 0.3 * vc.b);
	ALBEDO = OUT(c);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, ao);
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = c * through * 2.2 * ao;
	if (glow > 0.0) EMISSION = OUT(HINTED(texture(glow_tex, UV).rgb) * glow);
	// Zwischen entgegengesetzten Normalen einer Blattkarte kann sich alles aufheben: ohne Richtung würde der Punkt grell aufblitzen
	if (!(dot(NORMAL, NORMAL) > 0.0)) NORMAL = VIEW;
	if (!FRONT_FACING) NORMAL = normalize(mix(NORMAL, -NORMAL, 0.35));
}
