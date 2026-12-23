shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Felsblöcke der Klippen: derselbe Stein wie der Hang dahinter (Projektion in Weltkoordinaten),
// oben Bewuchs oder Schnee. COLOR = Gesteinston, COLOR.a = Bewuchs: 0 keiner, 0.5 Moos, 1 Schnee.
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
varying vec4 tint;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float s = 0.21;
	vec3 r1 = HINTED(texture(rock_a, wp.zy * s).rgb) * w.x + HINTED(texture(rock_a, wp.xz * s).rgb) * w.y + HINTED(texture(rock_a, wp.xy * s).rgb) * w.z;
	float s2 = 0.8;
	vec4 g2 = texture(ground_a, vec3(wp.zy * s2, 5.0)) * w.x + texture(ground_a, vec3(wp.xz * s2, 5.0)) * w.y + texture(ground_a, vec3(wp.xy * s2, 5.0)) * w.z;
	vec3 mac = texture(macro, wp.xz / 43.0).rgb;
	float band = texture(macro, vec2((wp.y + wp.x * 0.05 - wp.z * 0.04 + mac.r * 1.5) * 0.13, 0.37)).g;
	float l1 = dot(r1, vec3(0.333));
	vec3 col = (r1 * 0.65 + cs_lin(g2.rgb) * 0.75) * mix(vec3(0.72, 0.68, 0.66), vec3(1.18, 1.10, 1.0), smoothstep(0.3, 0.7, band)) * mix(0.55, 1.2, smoothstep(0.02, 0.30, l1));
	col = mix(col, dot(col, vec3(0.4)) * tint.rgb, 0.85);
	float topk = smoothstep(0.55, 0.85, n.y + (g2.a - 0.5) * 0.4);
	vec4 gs = texture(ground_a, vec3(wp.xz * 0.32, 0.0));
	if (tint.a > 0.75) { col = mix(col, vec3(0.78, 0.83, 0.90), topk); }
	else if (tint.a > 0.25) { col = mix(col, cs_lin(gs.rgb) * 0.9, topk * 0.8); }
	vec2 b = (texture(rock_n, wp.zy * s).rg - 0.5) * w.x + (texture(rock_n, wp.xy * s).rg - 0.5) * w.z + (texture(rock_n, wp.xz * s).rg - 0.5) * w.y;
	vec3 nn = normalize(n + vec3(b.x * w.z, b.y * (1.0 - w.y), b.x * w.x) * 1.4 + (g2.a - 0.5) * 0.25);
	ALBEDO = OUT(col);
	ROUGHNESS = mix(0.88, 0.5, topk * step(0.75, tint.a));
	SPECULAR = 0.3;
	AO = mix(0.5, 1.0, g2.a);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
