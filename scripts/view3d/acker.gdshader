shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Getreide auf dem Acker (pack10.gd). COLOR.r = Zufall, COLOR.g = Höhe am Halm 0..1, COLOR.b = 1 bei der Ähre
uniform float wuchs = 0.8;         // 0 = gerade gesät, 1 = reif

varying vec3 c;
varying float hoch;

void vertex() {
	float w = clamp(wuchs * 1.12 - COLOR.r * 0.12, 0.0, 1.0);
	float ae = COLOR.b * smoothstep(0.50, 0.75, w);
	vec3 fuss = vec3(UV2.x, 0.0, UV2.y);                 // Fuß des Halms (Modellraum)
	float h = mix(0.10, 1.0, smoothstep(0.0, 0.82, w));
	vec3 q = VERTEX;
	q.y *= h;
	if (COLOR.b > 0.5) q = mix(vec3(fuss.x + (q.x - fuss.x) * 0.2, q.y, fuss.z + (q.z - fuss.z) * 0.2), q, ae);
	// reifes Korn neigt sich, Böen laufen als Wellen über das Feld
	vec3 wp = (MODEL_MATRIX * vec4(q, 1.0)).xyz;
	float boe = sin(wp.x * 1.3 + wp.z * 0.7 - TIME * 1.7) * 0.5 + sin(wp.x * 2.9 - wp.z * 1.9 - TIME * 2.6) * 0.25;
	float g = COLOR.g * COLOR.g * h;
	q.x += (boe * 0.055 + 0.05 * ae) * g;
	q.z += boe * 0.030 * g;
	VERTEX = q;
	hoch = COLOR.g;
	vec3 jung = mix(vec3(0.055, 0.150, 0.022), vec3(0.120, 0.230, 0.040), COLOR.g);
	vec3 reif = mix(vec3(0.300, 0.190, 0.060), vec3(0.560, 0.370, 0.115), COLOR.g);
	c = mix(jung, reif, smoothstep(0.62, 0.96, w)) * mix(0.80, 1.18, COLOR.r);
	c = mix(c, vec3(0.640, 0.430, 0.140) * mix(0.85, 1.15, COLOR.r), COLOR.b * smoothstep(0.70, 0.95, w));
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + NORMAL * 0.35);
	ALBEDO = OUT(c * mix(0.35, 1.05, smoothstep(0.0, 0.7, hoch)));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.45;
	AO = mix(0.45, 1.0, hoch);
	AO_LIGHT_AFFECT = 0.5;
}
