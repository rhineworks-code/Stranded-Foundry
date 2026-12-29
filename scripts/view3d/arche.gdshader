shader_type spatial;
// Fensterbänder der Arche. UV.x = Länge in Kacheln, UV.y = 0 … 1 über die Höhe des Bands
uniform float an = 0.0;            // wie dunkel es draußen ist
uniform float breite = 0.46;
uniform float saat = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float x = UV.x / breite;
	float z = floor(x);
	float f = abs(fract(x) - 0.5);
	float w = max(fwidth(x), 0.004);
	float h = max(fwidth(UV.y), 0.004);
	float v = abs(UV.y - 0.5);
	// abgerundete Scheibe im dunklen Rahmen
	vec2 q = max(vec2(f - 0.26, (v - 0.24) * 0.9), 0.0);
	float d = length(q) - 0.12;
	float s = 1.0 - smoothstep(-w - h, w + h, d);
	float r = hash(vec2(z, saat));
	float hell = step(r, 0.72) * (0.55 + 0.75 * hash(vec2(z, saat + 3.0)));
	vec3 warm = mix(vec3(1.0, 0.62, 0.26), vec3(1.0, 0.82, 0.56), hash(vec2(z, saat + 7.0)));
	ALBEDO = mix(vec3(0.045, 0.05, 0.056), vec3(0.018, 0.028, 0.038), s);
	METALLIC = mix(0.5, 0.35, s);
	ROUGHNESS = mix(0.45, 0.07, s);
	EMISSION = warm * hell * s * an * 1.15;
}
