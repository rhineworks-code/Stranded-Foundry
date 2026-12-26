// Tiere: gemeinsame Teile für Haut und Fell
#include "res://scripts/view3d/colorspace.gdshaderinc"
uniform sampler2D haut_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D haar : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec4 ton_oben : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform vec4 ton_unten : source_color = vec4(0.9, 0.85, 0.75, 1.0);
uniform vec4 ton_zeich : source_color = vec4(0.1, 0.08, 0.07, 1.0);
uniform vec4 ton_horn : source_color = vec4(0.2, 0.17, 0.15, 1.0);
uniform vec4 ton_panzer : source_color = vec4(0.5, 0.3, 0.15, 1.0);
uniform vec4 ton_feder : source_color = vec4(0.8, 0.85, 0.9, 1.0);
uniform vec4 ton_auge : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 ton_glut : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float glut = 1.0;                // Stärke der leuchtenden Stellen
uniform float fell = 1.0;                // 1 = Fell, 0 = Schuppen
uniform float korn = 5.0;                // Größe der Oberflächenstruktur
uniform float rau = 0.8;
uniform float schein = 0.011;             // wie weit das Leuchten ins Fell ringsum ausstrahlt
uniform int muster = 0;                  // Leuchtzeichnung auf dem Rücken, siehe leuchte()
instance uniform float treffer = 0.0;    // Aufleuchten bei einem Treffer
instance uniform float wach = 1.0;       // Helligkeit der Leuchtzeichnung: schlafend dunkler, vor Freude heller
instance uniform float saat = 0.0;       // jedes Tier pulsiert in eigenem Takt
uniform float schleim = 0.0;              // durchscheinende, weiche Haut
uniform float haarm = 1.0;                // Feinheit der Haare

// Strichrichtung des Fells im Ruheraum: st = 0 nach hinten, 1 nach unten (Beine), -1 nach oben hinten (Schwanz)
vec3 strich3(float st) {
	return normalize(vec3(-1.0 + 0.88 * abs(st), -0.30 * (1.0 - abs(st)) - st, 0.0));
}

// Koordinaten längs (x) und quer (y) zum Haar. An den Übergängen mischen sich die Richtungen in weichen Wirbeln.
vec2 haar_uv(vec3 p, vec3 n, float st) {
	float z = 0.5 + 0.5 * sin(p.x * 71.0 + 2.0 * sin(p.y * 47.0)) * sin(p.y * 63.0 + p.z * 59.0 + 2.0 * sin(p.x * 39.0));
	vec3 a = abs(n) + vec3(0.0, z * 0.16, (1.0 - z) * 0.16);
	float s = st + (z - 0.5) * 0.7;
	vec3 d = s > 0.5 ? vec3(-0.12, -1.0, 0.0) : (s < -0.5 ? vec3(-0.30, 1.0, 0.0) : vec3(-1.0, -0.30, 0.0));
	vec2 q = p.xy;
	vec2 c = d.xy;
	if (a.x > a.y && a.x > a.z) { q = p.zy; c = vec2(0.10 * sign(p.z), d.y < 0.0 ? -1.0 : 1.0); }
	else if (a.y > a.z) { q = p.xz; c = vec2(-1.0, 0.12 * sign(p.z)); }
	c = normalize(c);
	return vec2(dot(q, c), dot(q, vec2(-c.y, c.x))) * vec2(5.0, 4.4) * haarm;
}

// ---------------------------------------------------------------- Leuchtzeichnung
// Abstände in Kacheln: negativ = in der leuchtenden Fläche. So bleibt der Rand in jeder Entfernung scharf und bekommt einen Schein.
float lz_linse(vec2 p, vec2 m, vec2 r, float w) {
	p -= m;
	float c = cos(w), s = sin(w);
	p = vec2(c * p.x + s * p.y, -s * p.x + c * p.y) / r;
	return (length(p) - 1.0) * min(r.x, r.y);
}

vec2 lz_zufall(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Risse: Abstand zur nächsten Zellgrenze (Zellen je Kachel = f)
float lz_risse(vec2 p, float f) {
	p *= f;
	p += 0.22 * vec2(sin(p.y * 2.3 + 1.0), sin(p.x * 2.1));
	vec2 g = floor(p), h = p - g;
	vec2 mb = vec2(0.0), mg = vec2(0.0);
	float d1 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 r = o + lz_zufall(g + o) * 0.8 + 0.1 - h;
		float d = dot(r, r);
		if (d < d1) { d1 = d; mb = r; mg = o; }
	}
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = mg + vec2(float(x), float(y));
		vec2 r = o + lz_zufall(g + o) * 0.8 + 0.1 - h;
		if (dot(mb - r, mb - r) > 0.0001) d2 = min(d2, dot(0.5 * (mb + r), normalize(r - mb)));
	}
	return d2 / f;
}

// Reihe von Linsen mit Abstand a längs x, zwischen x0 und x1; zu den Enden kleiner
float lz_reihe(vec2 p, float x0, float x1, float a, float y, vec2 r, float w) {
	float i = clamp(round((p.x - x0) / a), 0.0, floor((x1 - x0) / a + 0.5));
	float u = i * a / max(x1 - x0, 0.001);
	float k = 0.55 + 0.45 * sin(3.14159 * clamp(u * 0.86 + 0.10, 0.0, 1.0));
	return lz_linse(p, vec2(x0 + i * a, y), r * k, w);
}

// Abstand zur Leuchtzeichnung; w = Ruhelage, n = Normale in Ruhe
float leuchte(vec3 p, vec3 n) {
	float az = abs(p.z);
	float d = 1.0;
	float oben = smoothstep(-0.05, 0.40, n.y);
	if (muster == 1) {                   // Rako: Blütenreihe am Rückgrat, geschwungene Blätter daneben, Ringe um die Rute
		d = lz_reihe(vec2(p.x, az), -0.250, 0.150, 0.050, 0.0, vec2(0.0195, 0.0070), 0.0);
		d = min(d, lz_reihe(vec2(p.x, az), -0.225, 0.125, 0.050, 0.030, vec2(0.0205, 0.0062), 0.42));
		d = min(d, lz_reihe(vec2(p.x, az), -0.200, 0.100, 0.050, 0.055, vec2(0.0135, 0.0046), 0.62));
		if (p.x < -0.27) d = min(d, abs(fract((p.x + 0.02 * n.y) / 0.052) - 0.5) * 0.052 - 0.0085 * smoothstep(-0.20, 0.75, n.y));
		if (p.y < 0.27) d = 1.0;
		if (p.x > 0.17) d = min(d, lz_linse(vec2(p.x, az), vec2(0.305, 0.0), vec2(0.016, 0.0055), 0.0));
	} else if (muster == 2) {            // Dornrücken: Glut zwischen den Platten
		d = lz_risse(vec2(p.x * 0.9 + 3.0, atan(p.z, p.y - 0.25) * 0.22), 11.0) - 0.0052;
		if (p.y < 0.34 + 0.10 * smoothstep(0.30, 0.50, p.x) || p.x > 0.50) d = max(d, 0.02);
		if (p.x < -0.50) d = d + smoothstep(0.30, 0.0, n.y) * 0.02;
	} else if (muster == 3) {            // Frostschwinge: Tropfen auf den Federspitzen
		vec2 q = vec2(p.x + 0.45 * p.y, az) * vec2(1.0, 1.0);
		float z = floor(q.x / 0.034);
		vec2 h = vec2(q.x - (z + 0.5) * 0.034, abs(fract(q.y / 0.030 + 0.5 * mod(z, 2.0)) - 0.5) * 0.030);
		d = lz_linse(h, vec2(0.0), vec2(0.0105, 0.0052) * smoothstep(0.13, 0.04, p.x), 0.0);
		if (p.x > 0.12 || p.y < 0.27) d = 1.0;
	} else if (muster == 4) {            // Glutmolch: Lavarisse
		d = lz_risse(vec2(p.x, p.z * 1.05 + p.y * 0.4) + 7.0, 15.0) - 0.0052 * (0.55 + 0.45 * sin(p.x * 23.0 + 1.0));
		if (p.y < 0.045 || (p.x > 0.34 && p.y < 0.244)) d = max(d, 0.02);
	} else if (muster == 5) {            // Sporenling: Ringe aus Tupfen auf dem Hut
		float r = length(p.xz);
		float w = atan(p.z, p.x);
		float i = clamp(round(r / 0.060), 0.0, 5.0);
		float zahl = max(1.0, i * 6.0);
		float a = (fract(w / 6.28318 * zahl + 0.5 * mod(i, 2.0)) - 0.5) / zahl * 6.28318 * max(r, 0.001);
		d = length(vec2(r - i * 0.060, a)) - 0.0125 * (1.0 - 0.09 * i);
		if (p.y < 0.60) d = 1.0;
	} else if (muster == 6) {            // Hüpfling: drei Perlenreihen
		d = lz_reihe(vec2(p.x, az), -0.150, 0.060, 0.021, 0.0, vec2(0.0070, 0.0040), 0.0);
		d = min(d, lz_reihe(vec2(p.x, az), -0.140, 0.050, 0.021, 0.0185, vec2(0.0066, 0.0036), 0.3));
		d = min(d, lz_reihe(vec2(p.x, az), -0.120, 0.030, 0.021, 0.0360, vec2(0.0054, 0.0030), 0.5));
		if (p.y < 0.10 || p.x > 0.075) d = 1.0;
	} else if (muster == 7) {            // Stelzer: Bänder über Rücken und Flanken
		float s = p.x + 0.55 * max(0.0, 1.30 - p.y) * 0.35 + 0.014 * sin(p.y * 40.0);
		d = abs(fract(s / 0.078) - 0.5) * 0.078 - 0.0105 * smoothstep(1.02, 1.30, p.y);
		if (p.y > 1.90) d = 1.0;
	} else if (muster == 8) {            // Rollkäfer: Säume der Ringe
		d = 1.0;                         // sitzt auf den Platten (Farbe m2)
	} else if (muster == 9) {            // Segler: Pfeile auf dem Rücken, Linie am Rand
		float s = p.x + az * 0.85;
		d = abs(fract(s / 0.17) - 0.5) * 0.17 - 0.020 * smoothstep(0.55, 0.05, az);
	}
	return d + (1.0 - oben) * 0.03;
}

// x = leuchtende Fläche, y = Schein ringsum
vec2 leuchten(vec3 p, vec3 n) {
	if (muster == 0) return vec2(0.0);
	float d = leuchte(p, n);
	float px = clamp(fwidth(d), 0.0004, 0.0035);
	if (d > 0.06) return vec2(0.0);
	return vec2(1.0 - smoothstep(-px, px, d), exp(-max(d, 0.0) / schein));
}

float lz_puls(vec3 p) {
	return (0.80 + 0.20 * sin(TIME * 1.7 + p.x * 7.0 + saat * 6.28)) * wach;
}
