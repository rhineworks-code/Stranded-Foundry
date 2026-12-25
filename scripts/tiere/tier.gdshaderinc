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
instance uniform float treffer = 0.0;    // Aufleuchten bei einem Treffer
uniform float zeich_glut = 0.0;          // Zeichnung leuchtet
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
	return vec2(dot(q, c), dot(q, vec2(-c.y, c.x))) * vec2(6.5, 6.0) * haarm;
}
