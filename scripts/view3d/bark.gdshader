shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Rinde: Projektion von zwei Seiten in Baumkoordinaten, unten Moos/Schnee, optional glühende Risse.
uniform sampler2D bark_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform vec3 foot = vec3(0.05, 0.09, 0.04);
uniform float foot_h = 0.7;
uniform float snow = 0.0;
uniform float ember = 0.0;
uniform vec3 ember_col = vec3(2.4, 0.55, 0.06);
uniform float scale = 0.75;
uniform float stiff = 1.0;
uniform float rough = 0.85;
#include "res://scripts/view3d/fade.gdshaderinc"
varying vec3 wpos;
varying vec3 op;
varying vec3 on;
varying vec4 vc;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	vc = COLOR;
	VERTEX = kuerzen(VERTEX, MODEL_MATRIX);
	VERTEX += wind_offset(VERTEX, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, stiff);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && ausgeblendet(wpos, FRAGCOORD.xy)) discard;
	vec3 n = normalize(on);
	vec3 w = pow(abs(n), vec3(3.0));
	w /= w.x + w.y + w.z;
	vec4 a = texture(bark_a, op.zy * vec2(scale, -scale * 0.55)) * w.x + texture(bark_a, op.xy * vec2(scale, -scale * 0.55)) * w.z + texture(bark_a, op.xz * scale) * w.y;
	vec3 nm = texture(bark_n, op.zy * vec2(scale, -scale * 0.55)).rgb * w.x + texture(bark_n, op.xy * vec2(scale, -scale * 0.55)).rgb * w.z + texture(bark_n, op.xz * scale).rgb * w.y;
	vec3 c = HINTED(a.rgb) * tint * mix(0.6, 1.15, a.a);
	float fk = smoothstep(foot_h, 0.0, op.y + (a.a - 0.5) * 0.5);
	c = mix(c, foot * (0.6 + a.a), fk * 0.75);
	float sn = snow * smoothstep(0.35, 0.75, n.y + (a.a - 0.5) * 0.4);
	c = mix(c, vec3(0.78, 0.84, 0.92), sn);
	ALBEDO = OUT(c * (0.85 + 0.3 * vc.b));
	ROUGHNESS = mix(rough, 0.5, sn);
	SPECULAR = 0.25;
	AO = mix(0.45, 1.0, a.a) * mix(0.55, 1.0, smoothstep(0.0, 0.5, op.y));
	AO_LIGHT_AFFECT = 0.4;
	vec2 b = nm.rg - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(b.x * (n.z + n.x), b.y, b.x * (n.x - n.z)), 0.0)).xyz * 1.4);
	if (ember > 0.0) {
		float e = smoothstep(0.30, 0.10, a.a) * smoothstep(1.9, 0.2, op.y) * (0.6 + 0.4 * sin(TIME * 1.7 + op.y * 5.0 + vc.b * 30.0));
		EMISSION = OUT(ember_col * e * ember);
	}
}
