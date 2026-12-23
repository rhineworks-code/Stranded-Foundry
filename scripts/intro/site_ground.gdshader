shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Boden am Absturzort: Wiese, aufgerissene Schneise, verbrannte Erde – dieselben Bodenschichten wie im Spiel
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D macro : repeat_enable, filter_linear;
varying vec3 wp;
float gouge(vec2 p, float n) { return smoothstep(1.9 + n, 0.7 + n, abs(p.y + sin(p.x * 0.10) * 0.5 * smoothstep(-4.0, -20.0, p.x))) * smoothstep(3.6, 1.5, p.x); }
void vertex() {
	vec2 p = VERTEX.xz;
	float r = length(p);
	float hill = textureLod(macro, p / 210.0 + 0.31, 0.0).r * 0.75 + textureLod(macro, p / 70.0, 0.0).g * 0.25;
	VERTEX.y += smoothstep(26.0, 150.0, r) * (hill * 46.0 - 6.0);
	float g = gouge(p, 0.0);
	VERTEX.y -= g * 0.20 * smoothstep(-1.5, -4.0, p.x);
	VERTEX.y += smoothstep(1.6, 2.1, abs(p.y)) * smoothstep(3.1, 2.2, abs(p.y)) * smoothstep(1.0, -4.0, p.x) * 0.20 * textureLod(macro, p / 3.0, 0.0).b;
	wp = VERTEX;
}
void fragment() {
	vec2 p = wp.xz;
	vec2 uv = p * 0.32;
	vec3 m = texture(macro, p / 21.0).rgb;
	vec3 mf = texture(macro, p / 5.0).rgb;
	vec4 a = texture(ground_a, vec3(uv, 0.0)); vec4 n = texture(ground_n, vec3(uv, 0.0));
	vec4 b = texture(ground_a, vec3(uv * 1.07 + 0.3, 1.0)); vec4 bn = texture(ground_n, vec3(uv * 1.07 + 0.3, 1.0));
	float w = smoothstep(0.35, 0.75, m.g);
	a = mix(a, b, w); n = mix(n, bn, w);
	float g = gouge(p, (mf.r - 0.5) * 0.9);
	float burn = smoothstep(5.6, 1.5, length(p * vec2(0.72, 1.0)) + (mf.g - 0.5) * 3.0);
	b = texture(ground_a, vec3(uv * 0.93, 2.0)); bn = texture(ground_n, vec3(uv * 0.93, 2.0));
	float waste = smoothstep(46.0, 24.0, length(p) + (m.r - 0.5) * 30.0) * (0.72 + 0.4 * mf.b);      // rostrote Ödnis rund um die Absturzstelle
	w = clamp((b.a - a.a + (max(max(g, burn * 0.9), min(waste, 1.0)) * 2.0 - 1.0) * 1.3) * 2.2 + 0.5, 0.0, 1.0);
	a = mix(a, b, w); n = mix(n, bn, w);
	vec3 col = cs_lin(a.rgb) * (0.72 + 0.55 * m.b);
	col = mix(col, dot(col, vec3(0.4)) * vec3(2.9, 1.32, 0.74), max(w, waste * 0.6));
	col *= mix(1.0, 0.16, burn);
	ALBEDO = OUT(col);
	ROUGHNESS = n.b;
	SPECULAR = 0.3;
	AO = n.a;
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.2;
}
