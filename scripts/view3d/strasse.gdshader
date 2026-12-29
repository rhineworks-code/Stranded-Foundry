shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Straßen der Siedlung (strasse3d.gd). UV = Weltlage in Kacheln, UV2 = Lage im Stück (-1.5 … 1.5),
// COLOR.r = Anschlüsse / 15, COLOR.g = 0 Fahrbahn, 0.5 Gehweg, 1 senkrechte Fläche, COLOR.a = Abstand vom Bordstein / 4
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gehweg : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gehweg_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : filter_linear_mipmap, repeat_enable;
uniform float rain_wet = 0.0;

vec3 lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }

// weiche Linie der Breite b um 0; w = Pixelgröße
float strich(float d, float b, float w) { return 1.0 - smoothstep(b * 0.5 - w * 0.5, b * 0.5 + w, abs(d)); }

void fragment() {
	vec2 p = UV2;
	int m = int(COLOR.r * 15.0 + 0.5);
	float w = max(length(fwidth(p)), 0.004);
	vec3 mac = texture(macro, UV / 23.0).rgb;
	vec3 mac2 = texture(macro, UV / 7.0 + 0.3).rgb;
	vec3 c;
	vec3 n;
	float r;
	float ao = 1.0;
	if (COLOR.g < 0.25) {
		vec4 a = texture(asphalt, UV * 0.42);
		vec4 a2 = texture(asphalt, UV.yx * 0.17 + 0.37);
		c = lin(a.rgb) * (0.72 + 0.56 * lin(a2.rgb).g / 0.061 * 0.5) * mix(0.82, 1.22, mac.g);
		n = texture(asphalt_n, UV * 0.42).rgb;
		r = a.a;
		// seitlicher Abstand von der Mittellinie und Weg entlang der Straße
		bool gerade = m == 5 || m == 10;
		bool kurve = m == 3 || m == 6 || m == 12 || m == 9;
		float lat = 0.0;
		float lang = 0.0;
		if (m == 5) { lat = p.y; lang = p.x; }
		if (m == 10) { lat = p.x; lang = p.y; }
		if (kurve) {
			vec2 e = m == 3 ? vec2(1.5, 1.5) : (m == 6 ? vec2(-1.5, 1.5) : (m == 12 ? vec2(-1.5, -1.5) : vec2(1.5, -1.5)));
			vec2 q = p - e;
			lat = length(q) - 1.5;
			lang = atan(abs(q.y), abs(q.x)) * 1.5 - 1.178;
		}
		float farbe = 0.0;
		if (gerade || kurve) {
			float strichel = kurve ? 1.0 - smoothstep(0.30, 0.30 + w, abs(abs(lang) - 0.58) ) : 1.0 - smoothstep(0.42, 0.42 + w, abs(abs(lang) - 0.75));
			farbe = strich(lat, 0.055, w) * strichel;
			// Randlinien und Rinne
			farbe = max(farbe, strich(abs(lat) - 1.02, 0.035, w) * 0.75);
			ao = mix(0.62, 1.0, smoothstep(1.12, 0.98, abs(lat)));
			// Reifenspuren
			float spur = strich(abs(abs(lat) - 0.56) - 0.27, 0.20, 0.16);
			c *= 1.0 - 0.20 * spur * (0.4 + 0.6 * mac2.g);
			r -= 0.06 * spur;
		} else {
			// Kreuzung: Haltelinie auf der rechten Spur jeder Zufahrt
			if ((m & 1) > 0) farbe = max(farbe, strich(p.x - 1.40, 0.09, w) * step(p.y, -0.06) * step(-1.04, p.y));
			if ((m & 4) > 0) farbe = max(farbe, strich(p.x + 1.40, 0.09, w) * step(0.06, p.y) * step(p.y, 1.04));
			if ((m & 2) > 0) farbe = max(farbe, strich(p.y - 1.40, 0.09, w) * step(0.06, p.x) * step(p.x, 1.04));
			if ((m & 8) > 0) farbe = max(farbe, strich(p.y + 1.40, 0.09, w) * step(p.x, -0.06) * step(-1.04, p.x));
			vec2 ec = vec2(1.5) - abs(p);
			ao = mix(0.70, 1.0, smoothstep(0.38, 0.55, length(ec)));
		}
		// Farbe nutzt sich ab
		float ab = smoothstep(0.22, 0.52, a.g * 1.6 + mac2.r * 0.7);
		c = mix(c, vec3(0.62, 0.62, 0.58) * mix(0.75, 1.0, a2.g), farbe * mix(0.45, 0.95, ab));
		r = mix(r, 0.62, farbe);
	} else if (COLOR.g < 0.75) {
		vec4 a = texture(gehweg, UV * 0.55);
		n = texture(gehweg_n, UV * 0.55).rgb;
		float d = COLOR.a * 4.0;
		float bord = 1.0 - smoothstep(0.085, 0.085 + w, d);
		c = lin(a.rgb) * mix(0.80, 1.18, mac.g);
		// Bordstein: heller Granit mit Stößen alle 0.75 Kacheln
		float stoss = min(abs(fract(UV.x / 0.75) - 0.5), abs(fract(UV.y / 0.75) - 0.5));
		vec3 granit = vec3(0.36, 0.355, 0.345) * mix(0.82, 1.12, mac2.b) * mix(0.80, 1.0, texture(asphalt, UV * 1.7).g * 1.6);
		c = mix(c, granit * mix(0.62, 1.0, smoothstep(0.004, 0.020, stoss)), bord);
		c *= mix(0.72, 1.0, smoothstep(0.0, w * 1.5, abs(d - 0.088)));
		n = mix(n, vec3(0.5, 0.5, 1.0), bord * 0.8);
		r = mix(a.a, 0.78, bord);
	} else {
		c = vec3(0.26, 0.255, 0.245) * mix(0.75, 1.1, mac2.g);
		n = vec3(0.5, 0.5, 1.0);
		r = 0.9;
	}
	// Regen: dunkler, glatter, in Senken der Fahrbahn stehen Pfützen
	float nass = rain_wet * (COLOR.g < 0.75 ? 1.0 : 0.6);
	float pf = nass * smoothstep(0.52, 0.62, mac2.g * 0.6 + mac.b * 0.4) * (1.0 - step(0.25, COLOR.g));
	c *= mix(1.0, 0.55, nass);
	r = mix(r, 0.34, nass * 0.8);
	r = mix(r, 0.05, pf);
	n = mix(n, vec3(0.5, 0.5, 1.0), max(pf, nass * 0.4));
	ALBEDO = OUT(c);
	ROUGHNESS = r;
	SPECULAR = mix(0.35, 0.6, nass);
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = COLOR.g < 0.25 ? 0.7 : 1.0;
}
