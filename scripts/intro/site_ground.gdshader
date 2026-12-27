shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Boden am Absturzort: Wiese, aufgerissene Schneise, verbrannte Erde – dieselben Bodenschichten wie im Spiel.
// Nach außen Bergkranz mit ausgewaschenen Rinnen (tools/berge): Fels, Geröllhalden, Almwiesen, Wald, etwas Schnee.
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D berge_n : repeat_disable, filter_linear_mipmap_anisotropic;      // rg = Normale (x, z)
uniform sampler2D berge_m : repeat_disable, filter_linear_mipmap_anisotropic;      // r = Rinnen, g = Verdeckung, b = Höhe / 260
uniform sampler2D mitte : repeat_disable, filter_linear;                           // Höhen der Mitte (320 x 320)
uniform vec2 ort = vec2(0.0);       // Lage des Wracks (im Spiel irgendwo auf der Karte)
uniform vec3 ton = vec3(1.0);
uniform int teil = 0;              // 0 Ebene, 1 aufgeworfene Erde am Wrack, 2 Bergkranz
varying vec3 wp;
varying vec3 gn;
varying float hl;
const float WS = 1.75;             // Größe des Wracks
float gouge(vec2 p, float n) { p /= WS; return smoothstep(1.9 + n, 0.7 + n, abs(p.y + sin(p.x * 0.10) * 0.5 * smoothstep(-4.0, -20.0, p.x))) * smoothstep(3.6, 1.5, p.x); }
float hoehe(vec2 p) {
	float h = textureLod(mitte, p / 320.0 + 0.5, 0.0).r;
	vec2 q = p / WS;
	float aus = smoothstep(-62.0, -30.0, q.x);
	h -= gouge(p, 0.0) * 0.34 * smoothstep(-2.8, -5.0, q.x) * aus;
	h += smoothstep(1.5, 2.1, abs(q.y)) * smoothstep(3.3, 2.2, abs(q.y)) * smoothstep(-2.6, -5.0, q.x) * 0.42 * textureLod(macro, p / 7.0, 0.0).b * aus;
	h += (textureLod(macro, p / 19.0, 0.0).r - 0.5) * 0.12 * smoothstep(5.0, 11.0, length(p * vec2(0.7, 1.0)));
	return h;
}
void vertex() {
	if (teil == 0) {
		vec2 p = VERTEX.xz;
		float h = hoehe(p);
		NORMAL = normalize(vec3(h - hoehe(p + vec2(0.5, 0.0)), 0.5, h - hoehe(p + vec2(0.0, 0.5))));
		VERTEX.y += h - smoothstep(124.0, 136.0, length(p)) * 3.0;
	}
	hl = UV2.x;      // Höhe der Aufschüttung über dem Boden
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}
vec4 lin(vec4 c) { return vec4(cs_lin(c.rgb), c.a); }
// Schicht mit versetzten Kacheln, damit sich nichts sichtbar wiederholt
void layer(float l, vec2 uv, vec2 dx, vec2 dy, float k, out vec4 a, out vec4 n) {
	float i = floor(k);
	vec2 oa = sin(vec2(3.0, 7.0) * (i + l * 1.7));
	vec2 ob = sin(vec2(3.0, 7.0) * (i + 1.0 + l * 1.7));
	vec4 a1 = lin(textureGrad(ground_a, vec3(uv + oa, l), dx, dy));
	vec4 a2 = lin(textureGrad(ground_a, vec3(uv + ob, l), dx, dy));
	float t = smoothstep(0.25, 0.75, k - i + (a2.a - a1.a) * 0.35);
	a = mix(a1, a2, t);
	n = mix(textureGrad(ground_n, vec3(uv + oa, l), dx, dy), textureGrad(ground_n, vec3(uv + ob, l), dx, dy), t);
}
float over(inout vec4 a, inout vec4 n, vec4 b, vec4 m, float w) {
	float t = clamp((b.a - a.a + (w * 2.0 - 1.0) * 1.3) * 2.2 + 0.5, 0.0, 1.0);
	a = mix(a, b, t);
	n = mix(n, m, t);
	return t;
}
vec3 tri_rock(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return HINTED(texture(rock_a, p.zy * s).rgb) * w.x + HINTED(texture(rock_a, p.xz * s).rgb) * w.y + HINTED(texture(rock_a, p.xy * s).rgb) * w.z;
}
void fragment() {
	vec2 p = wp.xz - ort;
	float r = length(p);
	vec3 n0 = normalize(gn);
	vec3 m = texture(macro, p / 23.0).rgb;
	vec3 mf = texture(macro, p / 6.1).rgb;
	vec3 mg = texture(macro, p / 97.0 + 0.4).rgb;
	// steile Erdhaufen: von der Seite aufgetragen, damit nichts verzerrt
	vec2 uv = p;
	if (n0.y < 0.80 && teil == 1) uv = abs(n0.x) > abs(n0.z) ? wp.zy : wp.xy;
	uv *= 0.32;
	vec2 dx = dFdx(p) * 0.32, dy = dFdy(p) * 0.32;
	float k = texture(macro, p / 41.0).b * 8.0;
	vec4 a, n, b, bn;
	layer(0.0, uv, dx, dy, k, a, n);
	layer(1.0, uv * 1.07 + 0.3, dx, dy, k + 0.5, b, bn);
	over(a, n, b, bn, smoothstep(0.38, 0.72, m.g * 0.6 + mf.r * 0.4));
	float fern = smoothstep(60.0, 125.0, r);
	float wund = 0.0, burn = 0.0;
	if (r < 125.0) {
		float g = gouge(p, (mf.r - 0.5) * 0.9) * smoothstep(-70.0, -34.0, p.x);
		burn = smoothstep(5.2, 1.4, length(p / WS * vec2(0.72, 1.0)) + (mf.g - 0.5) * 3.4);
		float waste = smoothstep(15.0, 6.0, length(p * vec2(0.62, 1.0)) + (m.r - 0.5) * 16.0 + (mf.b - 0.5) * 5.0);
		waste = max(waste, smoothstep(3.8, 2.4, abs(p.y / WS) + (mf.r - 0.5) * 1.6) * smoothstep(-70.0, -34.0, p.x) * smoothstep(6.0, 0.0, p.x) * 0.85);
		wund = teil == 1 ? 1.0 : clamp(max(max(g, burn * 0.95), waste), 0.0, 1.0);
		if (wund > 0.01) {
			layer(2.0, uv * 0.93, dx, dy, k, b, bn);                          // Erdschollen mit Steinen
			b.rgb = mix(b.rgb, dot(b.rgb, vec3(0.36)) * vec3(1.16, 1.00, 0.81), 0.8) * (0.80 + 0.45 * mf.r);
			vec4 c, cn;
			layer(2.0, uv * 0.47, dx * 5.0, dy * 5.0, k + 0.3, c, cn);        // feine, lockere Erde füllt die Mulden
			c.rgb = dot(c.rgb, vec3(0.34)) * vec3(1.22, 1.03, 0.83) * (0.72 + 0.5 * mf.g);
			cn = vec4(0.5 + (mf.rg - 0.5) * 0.12, 0.93, 1.0);
			float fein = clamp((0.52 - b.a) * 1.6 + smoothstep(0.40, 0.66, mf.b * 0.5 + m.b * 0.5) * 0.9 - 0.30, 0.0, 0.88);
			b.rgb = mix(b.rgb, c.rgb, fein);
			bn = mix(bn, cn, fein);
			layer(4.0, uv * 1.21, dx, dy, k + 0.7, c, cn);                    // einzelne Flecken Geröll
			c.rgb = mix(c.rgb, dot(c.rgb, vec3(0.36)) * vec3(1.10, 1.0, 0.88), 0.7) * 0.85;
			over(b, bn, c, cn, smoothstep(0.60, 0.78, mf.g * 0.6 + m.g * 0.4) * 0.72);
			over(a, n, b, bn, wund);
		}
	}
	if (teil == 1) {
		// aufgeworfene Erde läuft in einzelnen Brocken aus, statt mit harter Kante im Boden zu enden
		float rand = fract(sin(dot(floor(p * 90.0), vec2(127.1, 311.7))) * 43758.5453);
		if (smoothstep(0.0, 0.016, hl) < 0.10 + 0.50 * mf.r + 0.42 * (1.0 - a.a) + 0.16 * (rand - 0.5)) {
			discard;
		}
	}
	vec3 col = a.rgb * (0.70 + 0.58 * mg.b) * mix(0.86, 1.12, m.b);
	float ao = n.a, rough = n.b;
	vec3 nm = vec3(n.rg, 1.0);
	if (fern > 0.0) {
		vec2 q = p / 2048.0 + 0.5;
		vec2 e = texture(berge_n, q).rg * 2.0 - 1.0;
		vec3 wn = normalize(vec3(e.x, sqrt(max(1.0 - dot(e, e), 0.02)), e.y));
		vec3 mk = texture(berge_m, q).rgb;
		vec3 rk = tri_rock(wp, wn, 0.045) * 0.55 + tri_rock(wp, wn, 0.013) * 0.75;
		float nn = texture(macro, p / 61.0).r - 0.5 + (mf.g - 0.5) * 0.6;
		float band = 0.88 + 0.24 * texture(macro, vec2(p.x * 0.0011, wp.y * 0.021 + mg.r * 0.12)).g;      // Gesteinsschichten
		vec3 fels = rk * vec3(0.44, 0.42, 0.41) * band;
		vec3 halde = dot(rk, vec3(0.36)) * vec3(0.54, 0.51, 0.46);
		float hh = mk.b * 260.0 + nn * 22.0;
		vec3 wiese = mix(col, col * vec3(1.05, 0.98, 0.80), smoothstep(40.0, 90.0, hh));
		wiese = mix(wiese, vec3(0.055, 0.080, 0.036) * (0.6 + 0.9 * mf.r), smoothstep(-0.02, 0.16, texture(macro, p / 160.0 + 0.2).g - 0.46 + nn * 0.22) * smoothstep(95.0, 55.0, hh) * smoothstep(0.62, 0.80, wn.y));      // Wald
		float steil = smoothstep(0.86, 0.68, wn.y + nn * 0.16 - mk.b * 0.10);
		vec3 land = mix(wiese, halde, smoothstep(0.45, 0.85, mk.r) * smoothstep(0.96, 0.86, wn.y) * 0.8);
		land = mix(land, halde, smoothstep(75.0, 125.0, hh) * 0.85);
		land = mix(land, fels, steil);
		land = mix(land, vec3(0.70, 0.73, 0.78), smoothstep(138.0, 172.0, hh) * smoothstep(0.55, 0.78, wn.y));
		col = mix(col, land * (0.45 + 0.70 * mk.g), fern);
		ao = mix(ao, mk.g, fern);
		rough = mix(rough, 0.92, fern);
		nm = mix(nm, vec3(0.5, 0.5, 1.0), fern * 0.75);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wn, 0.0)).xyz, fern));
	}
	col *= mix(1.0, 0.24, burn * (0.55 + 0.45 * mf.b));
	ALBEDO = OUT(col * ton);
	ROUGHNESS = rough;
	SPECULAR = 0.3 * (1.0 - fern * 0.7);
	AO = ao;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.2;
}
