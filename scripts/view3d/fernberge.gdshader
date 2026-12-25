shader_type spatial;
render_mode cull_back;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Hochgebirge am Horizont der Ich-Ansicht: derselbe Bergkranz wie im Intro, aus der Ferne vereinfacht.
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D berge_n : repeat_disable, filter_linear_mipmap_anisotropic;      // rg = Normale (x, z)
uniform sampler2D berge_m : repeat_disable, filter_linear_mipmap_anisotropic;      // r = Rinnen, g = Verdeckung, b = Höhe / 260
varying vec3 lp;

void vertex() {
	float r = length(VERTEX.xz);
	lp = VERTEX;
	// steigt erst jenseits der geladenen Umgebung aus der Ebene
	VERTEX.y = VERTEX.y * smoothstep(440.0, 640.0, r) - 6.0 * smoothstep(560.0, 430.0, r);
}

void fragment() {
	if (length(lp.xz) < 432.0) discard;
	vec2 p = lp.xz;
	vec2 q = p / 2048.0 + 0.5;
	vec2 e = texture(berge_n, q).rg * 2.0 - 1.0;
	vec3 wn = normalize(vec3(e.x, sqrt(max(1.0 - dot(e, e), 0.02)), e.y));
	vec3 mk = texture(berge_m, q).rgb;
	vec3 mf = texture(macro, p / 61.0).rgb;
	vec3 mg = texture(macro, p / 160.0 + 0.2).rgb;
	vec3 rk = HINTED(texture(rock_a, p * 0.013).rgb);
	float nn = mf.r - 0.5;
	float hh = mk.b * 260.0 + nn * 26.0;
	float band = 0.86 + 0.28 * texture(macro, vec2(p.x * 0.0011, lp.y * 0.021 + mg.r * 0.12)).g;
	vec3 fels = rk * vec3(0.60, 0.57, 0.55) * band;
	vec3 halde = dot(rk, vec3(0.36)) * vec3(0.72, 0.68, 0.60);
	vec3 wiese = mix(vec3(0.085, 0.115, 0.040), vec3(0.150, 0.150, 0.065), smoothstep(30.0, 95.0, hh)) * (0.7 + 0.6 * mg.b);
	wiese = mix(wiese, vec3(0.022, 0.052, 0.040), smoothstep(0.0, 0.16, mg.g - 0.44 + nn * 0.3) * smoothstep(100.0, 60.0, hh));
	float steil = smoothstep(0.86, 0.68, wn.y + nn * 0.16 - mk.b * 0.10);
	vec3 land = mix(wiese, halde, smoothstep(75.0, 125.0, hh) * 0.85);
	land = mix(land, fels, steil);
	land = mix(land, vec3(0.72, 0.75, 0.80), smoothstep(112.0, 146.0, hh) * smoothstep(0.50, 0.75, wn.y));
	ALBEDO = OUT(land * (0.42 + 0.72 * mk.g));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	AO = mk.g;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
