shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

// Regentropfen: jeder Tropfen ist ein schmaler Streifen in Fallrichtung. Der Quader wandert mit der Kamera,
// die Tropfen darin bleiben in der Welt stehen und fallen (Lauf = aufaddierte Bewegung, in Quaderbreiten).
uniform vec3 mitte;                     // Mitte des Quaders (Ansicht, Kacheln)
uniform vec3 kasten = vec3(20.0);       // Größe
uniform vec3 lauf;
uniform vec3 cam;                       // Kamera (Ansicht)
uniform vec3 fall = vec3(0.1, -1.0, 0.03);   // Fallrichtung, normiert
uniform float laenge = 0.4;
uniform float breite = 0.006;
uniform float pixel = 0.001;            // Breite eines Bildpunkts in 1 Kachel Entfernung
uniform float nah = 0.8;                // davor blenden die Tropfen aus
uniform float fern = 40.0;
uniform float staerke = 0.5;
uniform vec3 licht = vec3(0.75, 0.82, 0.92);
uniform float boden = -50.0;            // darunter endet der Regen
uniform sampler2D dach : filter_nearest, repeat_disable, hint_default_black;   // Unterkante der Hallendächer je Kachel
uniform vec4 dach_lage = vec4(0.0, 0.0, 64.0, 0.0);      // Ecke, Kantenlänge, an?

varying float a;
varying vec2 q;

void vertex() {
	vec3 s = CUSTOM0.xyz;               // Zufallslage 0..1
	float art = CUSTOM0.w;              // Zufallszahl für Länge und Deckkraft
	vec3 p = (fract(s + lauf) - 0.5) * kasten + mitte;
	vec3 sicht = p - cam;
	float weit = length(sicht);
	vec3 quer = cross(fall, sicht / max(weit, 0.001));
	float ql = length(quer);
	quer = ql > 0.001 ? quer / ql : vec3(1.0, 0.0, 0.0);
	float b = breite * (0.7 + 0.6 * art);
	float mind = pixel * weit * 1.15;
	float bw = max(b, mind);
	a = staerke * (0.45 + 0.55 * art) * clamp(b / bw, 0.30, 1.0);
	a *= smoothstep(nah * 0.45, nah, weit) * (1.0 - smoothstep(fern * 0.72, fern, weit));
	// Rand des Quaders weich
	vec3 r = abs(fract(s + lauf) - 0.5) * 2.0;
	a *= (1.0 - smoothstep(0.86, 1.0, r.x)) * (1.0 - smoothstep(0.86, 1.0, r.z)) * (1.0 - smoothstep(0.93, 1.0, r.y));
	if (p.y < boden) {
		a = 0.0;
	}
	if (dach_lage.w > 0.5) {
		vec2 t = (floor(p.xz) + 0.5 - dach_lage.xy) / dach_lage.z;
		if (t.x > 0.0 && t.y > 0.0 && t.x < 1.0 && t.y < 1.0) {
			float h = textureLod(dach, t, 0.0).r;
			if (h > 0.5 && p.y < h - 0.5 + 0.2) {
				a = 0.0;
			}
		}
	}
	float l = laenge * (0.6 + 0.8 * art);
	vec3 v = p + fall * (VERTEX.y * l) + quer * (VERTEX.x * bw);
	VERTEX = a > 0.004 ? v : vec3(0.0, -9999.0, 0.0);
	q = vec2(UV.x * 2.0 - 1.0, UV.y);
}

void fragment() {
	// Kern hell, Ränder und Schweif laufen aus
	float quer = 1.0 - q.x * q.x;
	float lang = smoothstep(0.0, 0.65, q.y) * (1.0 - smoothstep(0.90, 1.0, q.y));
	ALBEDO = licht * (0.85 + 0.35 * quer);
	ALPHA = a * quer * lang;
}
