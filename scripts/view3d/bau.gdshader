shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/bau_schnitt.gdshaderinc"
// Alle Hallenteile. COLOR.r = Werkstoff (Nummer * 16), COLOR.g = Schattierung; INSTANCE_CUSTOM = Farbe (rgb), Schnitthöhe (a).
uniform sampler2D beton_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D beton_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D schal_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;     // Sichtbeton mit Schalbrettern (Wände)
uniform sampler2D schal_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lack_a : repeat_enable, filter_linear_mipmap_anisotropic;                     // Spuren im Lack: Helligkeit, Rost, Rauheit
uniform sampler2D metall_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
uniform float an = 1.0;                  // Lampen an
uniform vec4 geist = vec4(0.0);          // Vorschau: Farbe und Stärke

varying vec3 wp;
varying vec3 wn;
varying flat vec4 inst;
varying flat float mat_id;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	inst = INSTANCE_CUSTOM;
	mat_id = floor(COLOR.r * 255.0 / 16.0 + 0.5);
}

vec3 tri_a(sampler2D t, vec3 p, vec3 w, float s) {
	return texture(t, p.zy * s).rgb * w.x + texture(t, p.xz * s).rgb * w.y + texture(t, p.xy * s).rgb * w.z;
}

vec3 tri_b(vec3 p, vec3 w, float s) {
	return texture(schal_a, vec2(p.z, -p.y) * s).rgb * w.x + texture(beton_a, p.xz * s).rgb * w.y + texture(schal_a, vec2(p.x, -p.y) * s).rgb * w.z;
}

void fragment() {
	if (weggeschnitten(wp, inst.a, FRAGCOORD.xy)) discard;
	if (geist.a > 0.0 && schnitt_rauschen(FRAGCOORD.xy) < 0.30) discard;
	int m = int(mat_id + 0.5);
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n) + 0.001, vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 uv = w.y > 0.5 ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
	vec3 mac = tri_a(macro, wp, w, 0.043);
	vec3 mf = tri_a(macro, wp, w, 0.41);
	vec3 paint = inst.rgb;
	vec3 col = vec3(0.5);
	float rough = 0.6;
	float met = 0.0;
	float spec = 0.4;
	vec3 em = vec3(0.0);
	vec2 b = vec2(0.0);           // Unebenheit in uv
	vec2 mn = texture(metall_n, uv * 0.6).rg - 0.5;
	vec3 lack = texture(lack_a, vec2(uv.x, -uv.y) * 0.33).rgb;      // R Helligkeit * 0.5, G Rost, B Rauheit
	// Schmutz: unten an Wänden und in der Fläche
	float dreck = smoothstep(0.42, 0.78, mac.r * 0.6 + mf.g * 0.5);
	float lauf = texture(macro, vec2(uv.x * 0.9, uv.y * 0.07)).b * (1.0 - w.y);
	if (m == 0) {
		vec3 t = HINTED(tri_b(wp, w, 0.30));
		col = t * vec3(0.80, 0.79, 0.77) * mix(0.78, 1.16, mac.g);
		col *= mix(1.0, 0.78, smoothstep(0.5, 0.85, lauf) * 0.7);
		rough = 0.88;
		b = ((w.y > 0.5 ? texture(beton_n, uv * 0.30).rg : texture(schal_n, vec2(uv.x, -uv.y) * 0.30).rg) - 0.5) * vec2(1.1);
		if (w.y <= 0.5) b.y = -b.y;
	} else if (m == 1) {
		col = cs_lin(paint) * mix(0.90, 1.06, mac.g) * (lack.r * 2.0);
		col = mix(col, vec3(0.16, 0.055, 0.020), lack.g * 0.75);
		col = mix(col, col * vec3(0.55, 0.50, 0.45), dreck * 0.30 + smoothstep(0.55, 0.9, lauf) * 0.22);
		rough = clamp(mix(0.38, 0.62, mf.r * 0.6 + dreck * 0.4) + (lack.b - 0.5) * 0.9 + lack.g * 0.3, 0.2, 1.0);
		b = mn * 0.8;
		spec = 0.5;
	} else if (m == 2) {
		col = vec3(0.055, 0.060, 0.068) * mix(0.8, 1.3, mf.g);
		rough = mix(0.42, 0.66, mf.r);
		met = 0.55;
		b = mn * 0.6;
	} else if (m == 3) {
		col = vec3(0.46, 0.48, 0.50) * mix(0.75, 1.15, mf.g) * mix(0.9, 1.05, mac.r) * mix(1.0, lack.r * 2.0, 0.8);
		col = mix(col, vec3(0.13, 0.055, 0.025), lack.g * 0.5);
		rough = clamp(mix(0.34, 0.58, mf.r) + (lack.b - 0.5) * 0.9, 0.15, 1.0);
		met = 0.75;
		b = mn * 0.5;
	} else if (m == 4) {
		col = vec3(0.022);
		rough = 0.82;
	} else if (m == 5) {
		col = vec3(0.9, 0.88, 0.82);
		em = vec3(1.0, 0.90, 0.74) * an * mix(1.6, 4.0, night);
	} else if (m == 6) {
		float s = step(0.5, fract((uv.x + uv.y) * 2.6));
		col = mix(vec3(0.028, 0.028, 0.030), vec3(0.78, 0.50, 0.035), s) * mix(0.75, 1.08, mf.g);
		rough = 0.55;
	} else if (m == 7) {
		col = vec3(0.62, 0.64, 0.65) * mix(0.92, 1.05, mac.g);
		rough = 0.55;
		b = mn * 0.25;
	} else if (m == 8) {
		// Riffelblech: Tränen abwechselnd schräg
		vec2 q = uv * 8.0;
		vec2 z = floor(q);
		vec2 f = fract(q) - 0.5;
		float s = mod(z.x + z.y, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 r = vec2(f.x + f.y * s, f.y - f.x * s) * 0.7071;
		float dd = length(r * vec2(1.0, 3.4));
		float fern = clamp(1.0 - fwidth(q.x) * 0.9, 0.0, 1.0);
		float trn = smoothstep(0.42, 0.30, dd) * fern;
		b = mn * 0.4 + vec2(r.x + r.y, r.y - r.x) * smoothstep(0.44, 0.34, dd) * smoothstep(0.18, 0.36, dd) * 1.6 * fern;
		col = mix(vec3(0.17, 0.18, 0.19), vec3(0.42, 0.43, 0.44), trn) * mix(0.75, 1.1, mf.g);
		rough = mix(0.56, 0.36, trn);
		met = 0.7;
	} else if (m == 9) {
		col = vec3(0.050, 0.051, 0.053) * mix(0.7, 1.5, texture(macro, uv * 1.9).g) * mix(0.8, 1.2, mac.g);
		rough = 0.93;
		b = (texture(beton_n, uv * 1.1).rg - 0.5) * 0.9;
	} else if (m == 10) {
		col = vec3(0.036, 0.038, 0.041) * mix(0.8, 1.4, mf.g) * mix(0.8, 1.2, mac.g);
		rough = 0.92;
		b = (texture(beton_n, uv * 0.9).rg - 0.5) * 0.8;
	} else if (m == 11) {
		// Gitterrost: Löcher aus der Nähe, aus der Ferne eine halbdichte Fläche
		vec2 q = uv * vec2(12.0, 6.0);
		vec2 fw = fwidth(q);
		vec2 g = abs(fract(q) - 0.5);
		float steg = max(smoothstep(0.36 - fw.x, 0.36 + fw.x, g.x), smoothstep(0.42 - fw.y, 0.42 + fw.y, g.y));
		float fern = smoothstep(0.35, 0.8, max(fw.x, fw.y));
		float dicht = mix(steg, 0.55, fern);
		if (dicht < schnitt_rauschen(FRAGCOORD.xy) * 0.9 + 0.05) discard;
		col = vec3(0.30, 0.31, 0.32) * mix(0.8, 1.1, mf.g);
		rough = 0.5;
		met = 0.7;
	} else if (m == 12) {
		col = vec3(0.1, 0.5, 0.55);
		em = vec3(0.16, 0.85, 1.0) * mix(1.4, 2.6, night);
	} else {
		float ma = texture(macro, vec2(uv.x * 0.35, uv.y * 3.2)).g;
		col = mix(vec3(0.20, 0.115, 0.055), vec3(0.42, 0.27, 0.14), ma) * mix(0.8, 1.1, mf.r);
		rough = 0.8;
	}
	col *= COLOR.g;
	if (!FRONT_FACING) {
		// Blick in ein aufgeschnittenes Teil: dunkle Schnittfläche
		col = vec3(0.018, 0.020, 0.024);
		em = vec3(0.0);
		met = 0.0;
		rough = 1.0;
		b = vec2(0.0);
		n = -n;
	}
	vec3 bump = w.y > 0.5 ? vec3(b.x, 0.0, b.y) : (w.x > w.z ? vec3(0.0, b.y, b.x) : vec3(b.x, b.y, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump), 0.0)).xyz);
	col = mix(col, geist.rgb, geist.a);
	ALBEDO = OUT(col);
	ROUGHNESS = rough;
	METALLIC = met;
	SPECULAR = spec;
	EMISSION = OUT(em + geist.rgb * geist.a * 0.5);
	AO = mix(0.75, 1.0, COLOR.g);
	AO_LIGHT_AFFECT = 0.2;
}
