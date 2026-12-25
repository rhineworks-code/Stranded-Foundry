shader_type spatial;
render_mode cull_back, depth_prepass_alpha;
#include "res://scripts/tiere/tier.gdshaderinc"
// Fellhaare als dünne Schalen über der Haut (als „next_pass“ gestapelt). Die Haare liegen an und zeigen in Strichrichtung.
uniform float lage = 0.5;                // 0 = Haut, 1 = Haarspitzen
uniform float laenge = 0.02;
varying vec4 ruhe;
varying vec3 rn;
varying vec3 kamm;
varying flat float mat_id;

void vertex() {
	ruhe = CUSTOM0;
	rn = CUSTOM1.xyz;
	mat_id = floor(COLOR.b * 16.0);
	float l = laenge * CUSTOM1.w;
	vec3 d = strich3(CUSTOM0.w);
	vec3 t = normalize(d - NORMAL * dot(d, NORMAL) + vec3(1e-4));
	VERTEX += (NORMAL * lage * (1.0 - 0.45 * lage) + t * lage * lage * 1.15) * l;
	kamm = (MODELVIEW_MATRIX * vec4(t, 0.0)).xyz;
}

void fragment() {
	if (mat_id > 0.5) discard;
	vec2 uv = haar_uv(ruhe.xyz, normalize(rn), ruhe.w);
	vec4 h = texture(haar, uv);
	float dicht = h.r * mix(0.80, 1.15, h.b);
	if (dicht < lage * 0.90 + 0.05) discard;
	float mf = texture(macro, uv * 0.35 + 0.37).g;
	float rand = (h.g - 0.5) * 0.62 + (h.b - 0.5) * 0.55 + (mf - 0.5) * 0.3;
	float hell = smoothstep(0.22, 0.78, COLOR.r + rand);
	float dunkel = smoothstep(0.22, 0.78, COLOR.g + rand);
	vec3 col = mix(HINTED(ton_oben.rgb), HINTED(ton_unten.rgb), hell);
	col = mix(col, HINTED(ton_zeich.rgb), dunkel);
	// Haarwurzeln dunkel, einzelne Haare verschieden getönt
	col *= mix(0.42, 1.08, smoothstep(0.0, 0.75, lage)) * mix(0.74, 1.26, h.g) * mix(0.84, 1.14, h.b) * mix(0.60, 1.0, COLOR.a);
	float lt = smoothstep(0.45, 0.75, min(COLOR.r, COLOR.g) + rand * 0.35);
	col = mix(col, HINTED(ton_glut.rgb) * 0.30, lt);
	EMISSION = OUT(HINTED(ton_glut.rgb) * lt * glut * mix(0.35, 1.1, lage));
	col = mix(col, vec3(1.0, 0.25, 0.15), treffer * 0.6);
	vec3 quer = normalize(cross(NORMAL, normalize(kamm)));
	NORMAL = normalize(NORMAL + quer * (h.g - 0.5) * 0.55 + normalize(kamm) * 0.22);
	ALBEDO = OUT(col);
	ROUGHNESS = 0.62;
	SPECULAR = 0.22;
	RIM = 0.22;
	RIM_TINT = 0.7;
}
