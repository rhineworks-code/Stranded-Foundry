shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Triebwerke, Fahrwerk, Spanten, Kabel: Farbe je Punkt (a = Metall), Rauheit in UV.x, Umgebungsschatten in UV.y
uniform float glut = 0.0;                  // Nachglühen der Glocken
uniform float staub = 0.0;
uniform vec3 staub_farbe : source_color = vec3(0.42, 0.26, 0.18);
uniform mat4 luke = mat4(1.0);             // Wrackraum -> Raum des Notausstiegs (tools/aurora/luke.py)
uniform int luke_art = 0;                  // 1: Öffnung ausschneiden, 2: nur die Luke selbst zeichnen
uniform float luke_rand = 0.0;

float luke_abstand(vec3 q) {
	vec2 h = abs(q.xy) - vec2(0.040, 0.065);
	return length(max(h, vec2(0.0))) + min(max(h.x, h.y), 0.0) - 0.035;
}
varying vec3 WP;
varying vec3 OP;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	OP = VERTEX;
	WP = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (luke_art > 0) {
		vec3 lq = (luke * vec4(OP, 1.0)).xyz;
		float ld = luke_abstand(lq);
		if ((luke_art == 1 && ld < luke_rand && abs(lq.z) < 0.175) || (luke_art == 2 && ld > 0.0)) {
			discard;
		}
	}
	vec3 col = COLOR.rgb;
	float n = vnoise(OP * 26.0) * 0.6 + vnoise(OP * 90.0) * 0.4;
	float rough = clamp(UV.x + (n - 0.5) * 0.22, 0.06, 1.0);
	float metal = COLOR.a;
	float ao = clamp(UV.y * 1.25, 0.05, 1.0);
	col *= mix(0.78, 1.12, n) * mix(0.45, 1.0, smoothstep(0.0, 0.6, ao));
	if (staub > 0.001) {
		float k = smoothstep(0.30, 0.0, WP.y + (n - 0.5) * 0.3) * 0.8 * staub;
		col = mix(col, HINTED(staub_farbe) * 0.8, k);
		rough = mix(rough, 0.95, k);
		metal *= 1.0 - k;
	}
	ALBEDO = OUT(col);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = OUT(vec3(1.0, 0.28, 0.06) * glut * smoothstep(-2.50, -2.62, OP.x) * smoothstep(-2.95, -2.6, OP.x));
}
