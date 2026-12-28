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
uniform float schnee = 0.0;
uniform float kohle = 0.0;                // verkohltes Holz mit Glut in den Rissen
uniform float night = 0.0;
uniform bool fels = false;
uniform bool klippe = false;               // Instanzfarbe = Gesteinston der Landschaft, a = Bewuchs: 0.5 Moos, 1 Schnee
uniform float ton_zufall = 0.0;           // Helligkeit je Säule (COLOR.r) statt Vertexfarbe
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
	if (kohle > 0.0) {
		float l = dot(c, vec3(0.4));
		c = mix(c, l * vec3(0.20, 0.185, 0.18) + 0.004, kohle);
		float riss = smoothstep(0.085, 0.030, l) * smoothstep(0.50, 0.72, texture(macro, op.xz * 0.35 + op.y * 0.16).r) * smoothstep(3.4, 0.4, op.y);
		EMISSION = OUT(vec3(2.2, 0.42, 0.04) * riss * (0.55 + 0.45 * sin(TIME * 1.3 + op.y * 4.0 + vc.b * 30.0)) * (0.45 + 0.55 * night));
	}
	if (schnee > 0.0) {
		float s = schnee * smoothstep(0.25, 0.65, on.y + (fl - 0.5) * 0.7 + fein * 0.10);
		c = mix(c * vec3(0.85, 0.93, 1.03), vec3(0.74, 0.81, 0.90), s);
	}
	if (klippe) {
		c = mix(c, dot(c, vec3(0.4)) * vc.rgb, 0.80) * mix(0.80, 1.15, fl);
		float oben = smoothstep(0.45, 0.80, on.y + (fl - 0.5) * 0.8 + (fein - 0.5) * 0.25);
		if (vc.a > 0.75) {
			c = mix(c, vec3(0.72, 0.78, 0.86), oben);
		} else if (vc.a > 0.25) {
			c = mix(c, moos * (0.6 + fein * 1.6), oben * 0.80);
		}
	} else if (fels) {
		c *= ton_zufall > 0.0 ? vec3(1.0 - ton_zufall * vc.r) * (0.55 + 0.9 * fl) : vc.rgb;
	}
	ALBEDO = OUT(c);
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = clamp(mix(n.b, 0.95, m), 0.35, 1.0);
	SPECULAR = 0.3;
	float ao = fels ? 1.0 : vc.r;
	AO = mix(0.45, 1.0, ao) * (fels ? 1.0 : mix(0.75, 1.0, smoothstep(0.0, 0.5, op.y)));
	AO_LIGHT_AFFECT = 0.35;
}
