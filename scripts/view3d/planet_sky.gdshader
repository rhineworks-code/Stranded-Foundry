shader_type sky;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Himmel des Planeten: Verlauf, Sonne, Ringplanet, Mond, Sterne, Wolkenschleier und Polarlicht.
uniform vec3 top = vec3(0.10, 0.20, 0.45);
uniform vec3 horizon = vec3(0.45, 0.52, 0.60);
uniform vec3 ground = vec3(0.05, 0.045, 0.035);
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.4);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform float day = 1.0;
uniform float dusk = 0.0;
uniform float cover = 0.0;         // Bewölkung
uniform float aurora = 0.0;
uniform float t = 0.0;
uniform vec3 planet_dir = vec3(-0.6180, 0.3987, -0.6778);
uniform float planet_r = 0.17;
uniform float planet_k = 1.0;       // Sichtbarkeit am Tag
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

float h13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }

vec3 stars(vec3 d, float n, float thr, float size) {
	vec3 a = abs(d);
	float m = max(a.x, max(a.y, a.z));
	float face = m == a.x ? 0.0 : (m == a.y ? 1.0 : 2.0);
	vec2 uv = (face == 0.0 ? d.yz : (face == 1.0 ? d.xz : d.xy)) / m;
	vec2 g = uv * n;
	vec2 c = floor(g);
	float r = h13(vec3(c, face * 17.0 + n));
	if (r < thr) return vec3(0.0);
	vec2 o = vec2(h13(vec3(c, face + 41.0)), h13(vec3(c, face + 83.0))) * 0.6 + 0.2;
	float px = max(length(fwidth(d)) * n, 0.0001);
	float dist = length(fract(g) - o);
	float s = max(size, 0.8 * px);
	float b = exp(-dist * dist / (s * s)) * min(1.0, size * size / (s * s) * 3.0);
	float tw = 0.75 + 0.25 * sin(t * 2.3 + r * 900.0);
	return mix(vec3(1.0, 0.82, 0.62), vec3(0.70, 0.84, 1.0), h13(vec3(c, 7.0))) * b * tw;
}

// Kugel am Himmel: rgb = Farbe, a = Deckung
vec4 ball(vec3 d, vec3 c, float r, vec3 col, float bands) {
	float cd = dot(d, c);
	if (cd < 0.0) return vec4(0.0);
	vec3 u = normalize(cross(c, vec3(0.21, 1.0, 0.13)));
	vec3 v = cross(u, c);
	vec2 p = vec2(dot(d, u), dot(d, v)) / r;
	float l = length(p);
	float px = fwidth(l) + 0.001;
	float a = smoothstep(1.0 + px, 1.0 - px, l);
	vec3 n = vec3(p, sqrt(max(1.0 - l * l, 0.0)));
	vec3 ld = vec3(dot(sun_dir, u), dot(sun_dir, v), -dot(sun_dir, c));
	float li = smoothstep(-0.12, 0.45, dot(n, normalize(ld + vec3(0.0, 0.0, 0.35))));
	vec2 q = vec2(p.x + p.y * 0.32, p.y - p.x * 0.32);
	float tx = mix(texture(noise_tex, q * 0.35 + 0.2).r, texture(noise_tex, vec2(q.x * 0.05, q.y * 0.62 + texture(noise_tex, q * 0.2).g * 0.05)).g, bands);
	return vec4(col * mix(0.55, 1.3, tx) * li, a);
}

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	float sd = max(dot(d, sun_dir), 0.0);
	vec3 hz = mix(horizon, vec3(1.05, 0.42, 0.16), dusk * 0.85 * pow(max(dot(normalize(d.xz + 1e-4), normalize(sun_dir.xz + 1e-4)) * 0.5 + 0.5, 0.0), 2.0));
	vec3 col = mix(hz, top, pow(max(1.0 - exp(-y * 4.2), 0.0), 0.75));
	col += mix(vec3(0.5, 0.25, 0.35) * 0.25, vec3(0.0), smoothstep(0.0, 0.35, y)) * dusk;
	float clear = 1.0 - cover;
	if (!AT_CUBEMAP_PASS && d.y > -0.02) {
		float night = 1.0 - day;
		if (night > 0.02) {
			vec3 st = stars(d, 170.0, 0.965, 0.075) * 0.9 + stars(d, 46.0, 0.972, 0.05) * 2.2 + stars(d, 420.0, 0.955, 0.09) * 0.35;
			// Band der Galaxie
			float gd = dot(d, normalize(vec3(0.55, 0.35, -0.75))) * 3.2;
			float gb = exp(-gd * gd);
			float gn = texture(noise_tex, d.xz * 0.9 + d.y * 0.4).r * 0.6 + texture(noise_tex, d.zy * 2.1).g * 0.4;
			st += vec3(0.20, 0.17, 0.30) * gb * smoothstep(0.30, 0.75, gn) * 0.55 + vec3(0.30, 0.20, 0.16) * gb * smoothstep(0.55, 0.85, gn) * 0.25;
			col += st * night * night * clear * smoothstep(-0.01, 0.14, d.y);
		}
		// Ringplanet und Mond: tagsüber blass, nachts hell
		vec3 pc = normalize(planet_dir);
		vec4 pl = ball(d, pc, planet_r, vec3(0.86, 0.58, 0.40), 1.0);
		vec3 u = normalize(cross(pc, vec3(0.30, 1.0, 0.1)));
		vec3 v = cross(u, pc);
		vec2 rp = vec2(dot(d, u), dot(d, v) * 3.9) / planet_r;
		float rl = length(rp);
		float ring = smoothstep(1.28, 1.34, rl) * smoothstep(2.25, 2.15, rl) * (0.45 + 0.55 * texture(noise_tex, vec2(rl * 0.9, 0.5)).r) * step(0.0, dot(d, pc));
		ring *= (rp.y < 0.0 || pl.a < 0.5) ? 1.0 : 0.0;
		vec4 mo = ball(d, normalize(vec3(0.45, 0.62, 0.55)), 0.042, vec3(0.78, 0.80, 0.86), 0.0);
		float vis = clear * min(mix(0.95, 0.20, day) * planet_k, 0.95) * smoothstep(0.0, 0.12, d.y);
		col = mix(col, col * 0.35 + pl.rgb * mix(0.75, 0.9, day), pl.a * vis);
		col = mix(col, col * 0.5 + vec3(0.80, 0.66, 0.52) * 0.6, ring * vis * 0.75);
		col = mix(col, mo.rgb, mo.a * vis);
		// Polarlicht: wehende Vorhänge
		if (aurora > 0.01 && d.y > 0.03) {
			vec3 au = vec3(0.0);
			for (int i = 0; i < 14; i++) {
				float hh = 0.9 + float(i) * 0.075;
				vec2 p = d.xz / (d.y + 0.12) * hh * 0.42;
				float w = texture(noise_tex, p * 0.10 + vec2(t * 0.0016, t * 0.0009)).r;
				float c = texture(noise_tex, vec2(p.x * 0.16 + w * 0.55 + t * 0.0022, p.y * 0.055 - t * 0.0011)).g;
				float line = smoothstep(0.055, 0.0, abs(c - 0.5)) * smoothstep(0.35, 0.60, w);
				float ray = 0.55 + 0.45 * texture(noise_tex, vec2(p.x * 1.6 + p.y * 0.6 + t * 0.01, 0.3)).b;
				float f = float(i) / 14.0;
				au += mix(vec3(0.10, 1.00, 0.48), vec3(0.55, 0.18, 0.95), f * f * 1.2) * line * ray * (1.0 - f) * 0.16;
			}
			col += au * aurora * (1.0 - day) * clear * smoothstep(0.03, 0.22, d.y);
		}
	}
	// Schleierwolken
	if (d.y > 0.01) {
		vec2 cu = d.xz / (d.y + 0.14) * 0.09;
		float c = texture(noise_tex, cu * vec2(0.8, 1.5) + vec2(t * 0.0012, 0.27)).r * 0.55 + texture(noise_tex, cu * vec2(2.5, 3.9) + vec2(0.4 - t * 0.0016, 0.1)).g * 0.45;
		float k = smoothstep(mix(0.50, 0.18, cover), mix(0.82, 0.55, cover), c) * smoothstep(0.01, 0.18, d.y);
		vec3 cc = mix(vec3(0.045, 0.055, 0.09), vec3(0.86, 0.88, 0.92), day) * mix(1.0, 0.42, cover);
		cc = mix(cc, vec3(1.0, 0.45, 0.25), dusk * 0.7 * (0.4 + 0.6 * sd));
		col = mix(col, cc, k * mix(0.55, 0.97, cover));
	}
	col += sun_col * (pow(sd, 24.0) * 0.10 + pow(sd, 380.0) * 0.6 + smoothstep(0.9993, 0.9997, sd) * 14.0) * day * clear;
	if (d.y < 0.0) col = mix(horizon * 0.85, ground, smoothstep(0.0, -0.25, d.y));
	COLOR = OUT(col);
}
