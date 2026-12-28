shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Eiskristalle: klares, tiefblaues Eis mit Rissen in mehreren Tiefen, Luftblasen, Reif an den Kanten und Schnee obenauf.
// UV = Lage auf der Fläche (Kacheln), UV2 = (quer 0..1, Höhe 0..1), COLOR.r = Zufall je Kristall
uniform sampler2D risse : repeat_enable, filter_linear_mipmap_anisotropic;       // R Blasen, G Sprünge, B feine Risse (BGR gespeichert)
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec3 tief = vec3(0.012, 0.075, 0.125);
uniform vec3 flach = vec3(0.20, 0.42, 0.52);
uniform vec3 streu = vec3(0.10, 0.30, 0.38);      // im Kristall gestreutes Sonnenlicht
uniform vec3 leuchten = vec3(0.015, 0.11, 0.16);
uniform float riss_k = 1.0;
uniform float reif_k = 1.0;                       // 0 = Edelkristall ohne Reif und Schnee
uniform float kachel = 0.62;
uniform float night = 0.0;
varying vec3 on;
varying vec3 op;
varying vec3 vc;
void vertex() {
	on = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	op = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR.rgb;
}
void fragment() {
	vec3 v = normalize(VIEW);
	float nv = clamp(dot(NORMAL, v), 0.0, 1.0);
	// gebrochener Sehstrahl im Eis: verschiebt die tieferen Schichten
	vec3 r = refract(-v, NORMAL, 0.76);
	vec2 vers = vec2(dot(r, TANGENT), dot(r, BINORMAL)) / max(0.25, -dot(r, NORMAL));
	vec2 uv = UV * kachel + vc.r * 7.3;
	vec3 a = texture(risse, uv).rgb;
	vec3 b = texture(risse, uv * 0.83 + vers * 0.075 + 0.31).rgb;
	vec3 c = texture(risse, uv * 0.61 + vers * 0.20 + 0.67).rgb;
	float fl = texture(macro, UV * kachel * 0.37 + vc.r).g;
	float wolke = texture(macro, UV * kachel * 0.9 + vers * 0.10 + vc.r * 3.0).b;
	// Dicke: am Rand und oben dünner
	float quer = 1.0 - abs(UV2.x - 0.5) * 2.0;
	float dick = smoothstep(0.0, 0.65, quer) * mix(1.0, 0.45, UV2.y) * (0.65 + 0.7 * fl);
	vec3 k = mix(flach, tief, clamp(dick, 0.0, 1.0));
	k = mix(k, k * 1.7 + vec3(0.03, 0.05, 0.055), smoothstep(0.45, 0.8, wolke) * 0.6);
	float spr = a.g * 0.55 + b.g * 0.50 + c.g * 0.34;
	vec3 hell = mix(flach * 1.6 + 0.10, vec3(0.42, 0.60, 0.68), reif_k);
	k += hell * spr * (0.35 + 0.65 * nv) * riss_k;
	k += hell * 0.6 * riss_k * (a.b * 0.35 + b.b * 0.40 + (b.r * 0.5 + c.r * 0.35));
	// Reif: Kanten, Fuß, Schattenflecken; Schnee auf allem, was nach oben zeigt
	float reif = smoothstep(0.17, 0.0, quer + (fl - 0.5) * 0.20) * 0.65;
	reif = max(reif, smoothstep(0.30, 0.0, UV2.y + (fl - 0.5) * 0.45));
	reif = max(reif, smoothstep(0.62, 0.80, fl) * 0.45);
	reif = max(reif, smoothstep(0.42, 0.70, on.y + (fl - 0.5) * 0.6));
	reif = clamp(reif + a.g * 0.25, 0.0, 1.0) * reif_k;
	k = mix(k, vec3(0.70, 0.78, 0.86) * (0.82 + 0.3 * fl), reif * 0.92);
	ALBEDO = OUT(k);
	vec2 h = vec2(texture(macro, UV * 0.9 + 0.01).r - texture(macro, UV * 0.9 - 0.01).r, texture(macro, UV * 0.9 + vec2(0.01, -0.01)).r - texture(macro, UV * 0.9 + vec2(-0.01, 0.01)).r);
	NORMAL = normalize(NORMAL + (TANGENT * h.x + BINORMAL * h.y) * 0.9 - TANGENT * (UV2.x - 0.5) * 0.10);
	ROUGHNESS = mix(0.09 + 0.12 * fl, 0.85, reif);
	SPECULAR = mix(0.55, 0.25, reif);
	// Licht, das im Eis gestreut wird
	BACKLIGHT = mix(streu, vec3(0.3), reif) * (0.4 + 0.6 * UV2.y);
	EMISSION = OUT(leuchten * mix(1.0, 0.45 + 1.1 * (1.0 - dick) + spr * 0.7, 1.0 - reif_k) * (0.18 + 0.55 * night) * (1.0 - reif) * (0.35 + 0.65 * UV2.y));
}
