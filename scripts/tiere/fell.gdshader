shader_type spatial;
render_mode cull_back, depth_prepass_alpha, diffuse_lambert_wrap;
#include "res://scripts/tiere/tier.gdshaderinc"
// Fellhaare als dünne Schalen über der Haut (als „next_pass“ gestapelt). Die Haare liegen an und zeigen in Strichrichtung.
uniform float lage = 0.5;                // 0 = Haut, 1 = Haarspitzen
uniform float laenge = 0.02;
varying vec4 ruhe;
varying vec4 rn;
varying vec3 kamm;
varying flat float mat_id;

void vertex() {
	ruhe = CUSTOM0;
	rn = CUSTOM1;
	mat_id = floor(COLOR.b * 16.0);
	float l = laenge * CUSTOM1.w;
	vec3 d = strich3(CUSTOM0.w);
	vec3 t = normalize(d - NORMAL * dot(d, NORMAL) + vec3(1e-4));
	VERTEX += (NORMAL * lage * (1.0 - 0.42 * lage) + t * lage * lage * 1.15) * l;
	kamm = (MODELVIEW_MATRIX * vec4(t, 0.0)).xyz;
}

void fragment() {
	if (mat_id > 0.5 || rn.w < 0.03) discard;
	vec3 n = normalize(rn.xyz);
	vec2 uv = haar_uv(ruhe.xyz, n, ruhe.w);
	vec4 h = texture(haar, uv);
	// aus der Ferne verschwimmen die Haare im Mittelwert: dann entscheiden die Büschel, der Pelz bleibt dicht
	float dicht = h.r * mix(0.72, 1.28, h.b);
	if (dicht < lage * 0.88 + 0.04) discard;
	float rand = ((h.g - 0.5) * 0.55 + (h.b - 0.5) * 0.45) * smoothstep(0.04, 0.55, rn.w);
	float hell = smoothstep(0.18, 0.82, COLOR.r + rand);
	float dunkel = smoothstep(0.18, 0.82, COLOR.g + rand);
	vec3 col = mix(HINTED(ton_oben.rgb), HINTED(ton_unten.rgb), hell);
	col = mix(col, HINTED(ton_zeich.rgb), dunkel);
	// Haarwurzeln dunkel, Spitzen hell, einzelne Haare leicht verschieden getönt
	col *= mix(0.50, 1.12, smoothstep(0.0, 0.85, lage)) * mix(0.86, 1.14, h.g) * mix(0.88, 1.12, h.b) * mix(0.60, 1.0, COLOR.a);
	vec2 lz = leuchten(ruhe.xyz, n);
	col = mix(col, HINTED(ton_glut.rgb) * 0.45, lz.x * 0.85);
	EMISSION = OUT(HINTED(ton_glut.rgb) * (lz.x * mix(0.55, 1.15, lage) * mix(0.75, 1.15, h.b) + lz.y * 0.19) * glut * lz_puls(ruhe.xyz));
	col = mix(col, vec3(1.0, 0.25, 0.15), treffer * 0.6);
	vec3 k = normalize(kamm);
	vec3 quer = normalize(cross(NORMAL, k));
	NORMAL = normalize(NORMAL + quer * (h.g - 0.5) * 0.45 + quer * (h.b - 0.5) * 0.25 + k * 0.18);
	ALBEDO = OUT(col);
	ROUGHNESS = 0.72;
	SPECULAR = 0.18;
	BACKLIGHT = OUT(col * 0.28 * lage);
	RIM = 0.18;
	RIM_TINT = 0.75;
}
