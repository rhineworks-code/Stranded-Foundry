shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// Energiefeld im Teleportring: drehende Schlieren, heller Rand, Lichtblitz beim Durchgang.

uniform float an = 0.0;                                      // 0 = kein Strom, 1 = verbunden und versorgt
uniform float blitz = 0.0;                                   // 1 direkt nach einem Durchgang
uniform vec3 ton : source_color = vec3(0.15, 0.75, 1.0);

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rausch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float w = atan(q.y, q.x);
	float t = TIME * 1.6;
	// Spirale: Winkel läuft nach innen schneller mit
	float s = w + 2.6 * (1.0 - r) + t;
	vec2 c = vec2(cos(s), sin(s)) * r;
	float n = rausch(c * 3.2 + vec2(0.0, t * 0.5)) * 0.62 + rausch(c * 7.5 - vec2(t * 0.7, 0.0)) * 0.38;
	float rand = smoothstep(0.55, 0.97, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float feld = smoothstep(0.42, 0.85, n) * (1.0 - smoothstep(0.93, 1.0, r));
	float kern = exp(-r * r * 7.0);
	float k = feld * 0.85 + rand * 0.9 + kern * (0.15 + blitz * 1.4);
	// dunkler Grund, damit das Feld auch im Sonnenlicht vor hellem Gras gut zu sehen ist
	vec3 grund = ton * 0.10;
	vec3 hell = mix(ton, vec3(1.0), clamp(kern * blitz + rand * 0.25 + feld * 0.2, 0.0, 1.0)) * (1.1 + blitz * 0.8);
	ALBEDO = mix(grund, hell, clamp(k, 0.0, 1.0));
	ALPHA = clamp(0.62 + k * 0.4, 0.0, 0.96) * an;
}
