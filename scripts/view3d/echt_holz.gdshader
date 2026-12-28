shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Gescannte Stämme, Äste und Felsen (mit eigener UV); unten Moos, je nach Landschaft Schnee auf der Oberseite.
uniform sampler2D farbe_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec3 ton = vec3(1.0);
uniform vec3 moos = vec3(0.045, 0.070, 0.018);
uniform float moos_h = 0.9;
uniform float moos_k = 0.6;
uniform float stiff = 1.0;
uniform bool fels = false;
#include "res://scripts/view3d/fade.gdshaderinc"
varying vec3 wpos;
varying vec3 op;
varying vec3 on;
varying vec4 vc;

void vertex() {
	op = VERTEX;
	on = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR;
	if (!fels) {
		VERTEX += wind_offset(VERTEX, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, stiff);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && !fels && ausgeblendet(wpos, FRAGCOORD.xy)) discard;
	vec3 c = HINTED(texture(farbe_t, UV).rgb) * ton;
	vec3 n = texture(normal_t, UV).rgb;
	float fl = texture(macro, wpos.xz * 0.31 + wpos.y * 0.23).g;
	float fein = dot(c, vec3(0.4)) * 2.0;
	float m = moos_k * smoothstep(moos_h, 0.0, op.y + (fl - 0.5) * 1.6) * smoothstep(0.35, 0.65, fl + on.y * 0.25);
	c = mix(c, moos * (0.55 + fein), m);
	if (fels) {
		c *= vc.rgb;
	}
	ALBEDO = OUT(c);
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = clamp(mix(n.b, 0.95, m), 0.35, 1.0);
	SPECULAR = 0.3;
	float ao = fels ? 1.0 : vc.r;
	AO = ao * (fels ? 1.0 : mix(0.6, 1.0, smoothstep(0.0, 0.5, op.y)));
	AO_LIGHT_AFFECT = 0.35;
}
