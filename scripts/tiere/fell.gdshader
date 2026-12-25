shader_type spatial;
render_mode cull_back, depth_prepass_alpha;
#include "res://scripts/tiere/tier.gdshaderinc"
// Fellhaare als dünne Schalen über der Haut (als „next_pass“ gestapelt)
uniform float lage = 0.5;                // 0 = Haut, 1 = Haarspitzen
uniform float laenge = 0.02;
varying vec3 ruhe;
varying vec3 rn;
varying flat float mat_id;

void vertex() {
	ruhe = CUSTOM0.xyz;
	rn = CUSTOM1.xyz;
	mat_id = floor(COLOR.b * 16.0);
	// Haare liegen nach hinten und unten an
	float l = laenge * CUSTOM1.w;
	vec3 strich = normalize(NORMAL + vec3(-0.75, -0.35, 0.0) * lage);
	VERTEX += strich * l * lage;
}

void fragment() {
	if (mat_id > 0.5) discard;
	vec3 n = abs(normalize(rn));
	vec2 uv = n.x > n.y && n.x > n.z ? ruhe.yz : (n.y > n.z ? ruhe.xz : ruhe.xy);
	vec4 h = texture(haar, uv * 6.5);
	if (h.r < lage * 0.96 + 0.03) discard;
	float mf = texture(macro, uv * 4.3 + 0.37).g;
	float ma = texture(macro, uv * 0.9).r;
	float rand = (mf - 0.5) * 0.55 + (h.g - 0.5) * 0.5;
	float hell = smoothstep(0.28, 0.72, COLOR.r + rand * 0.7);
	float dunkel = smoothstep(0.30, 0.70, COLOR.g + rand * 0.7);
	vec3 col = mix(HINTED(ton_oben.rgb), HINTED(ton_unten.rgb), hell);
	col = mix(col, HINTED(ton_zeich.rgb), dunkel);
	col *= mix(0.72, 1.22, ma) * mix(0.70, 1.30, h.g) * mix(0.62, 1.16, lage) * mix(0.6, 1.0, COLOR.a);
	col = mix(col, vec3(1.0, 0.25, 0.15), treffer * 0.6);
	float lt = smoothstep(0.45, 0.75, min(COLOR.r, COLOR.g) + rand * 0.35);
	col = mix(col, HINTED(ton_glut.rgb) * 0.30, lt);
	EMISSION = OUT(HINTED(ton_glut.rgb) * lt * glut * mix(0.35, 1.1, lage));
	ALBEDO = OUT(col);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	RIM = 0.45;
	RIM_TINT = 0.5;
}
