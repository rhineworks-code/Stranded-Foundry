shader_type spatial;
render_mode cull_disabled;
// Förderband-Oberfläche: Gummigurt mit Querrippen und leuchtenden Richtungspfeilen,
// komplett berechnet (scharf in jeder Entfernung). UV.x = Laufrichtung (Kacheln), UV.y = quer 0..1.

uniform float speed = 1.0;                                   // Kacheln pro Sekunde
uniform vec3 arrow : source_color = vec3(1.0, 0.62, 0.08);
uniform float leucht = 1.0;                                  // nachts kräftiger (pack4.band_leuchten)
uniform float moving = 1.0;
uniform float magnet = 0.0;                                  // 1 = Hyperspeed: glatte Magnetbahn mit Lichtspuren

float line(float x, float c, float w, float aa) {
	return 1.0 - smoothstep(w - aa, w + aa, abs(x - c));
}

void fragment() {
	float u = UV.x - TIME * speed * moving;
	float across = UV.y - 0.5;
	// Rippen: weiches Höhenprofil, in der Ferne ausgeblendet
	float px = fwidth(UV.x) * 14.0;
	float vis = 1.0 - smoothstep(0.35, 0.9, px);
	float ph = fract(u * 14.0);
	float rib = smoothstep(0.0, 0.22, ph) * (1.0 - smoothstep(0.55, 0.78, ph));
	rib = mix(rib, 0.5, magnet);
	float slope = (1.0 - magnet) * (step(ph, 0.22) - step(0.55, ph) * step(ph, 0.78)) * vis;
	// Pfeile: zwei je Kachel
	float schraeg = abs(across) * 1.7;
	float cu = fract(u * 2.0 + schraeg) - 0.5;
	float quer = abs(across);
	if (COLOR.b < 0.1 && COLOR.r > 0.9) {
		// Kurve: jeder Pfeil liegt als gerades Zeichen auf dem Bogen, statt sich mit ihm zu verbiegen.
		// Pfeile, deren Mitte schon auf dem Nachbarband liegt, richten sich nach diesem.
		float mitte = UV.x - (cu - schraeg) * 0.5;
		float bei = clamp(mitte, 0.0, 1.0);
		float w = (UV.x - bei) * 1.5707963;
		float r = 0.5 - across;
		quer = abs(0.5 - r * cos(w));
		cu = 2.0 * (r * sin(w) - (mitte - bei)) + quer * 1.7;
	}
	float aa = max(fwidth(UV.x) * 2.0, 0.004) + 0.01;
	float chev = line(cu, 0.0, 0.075, aa) * (1.0 - smoothstep(0.17, 0.19, quer));
	// Magnetbahn: lange Lichtspuren auf zwei Schienen
	float zug = fract(u);
	float spur = line(abs(across), 0.27, 0.022, aa) * (0.35 + 0.65 * zug * zug);
	chev = mix(chev, max(chev * 0.55, spur), magnet);
	vec3 rubber = mix(vec3(0.030, 0.031, 0.034), vec3(0.062, 0.063, 0.067), mix(0.5, rib, vis));
	// Randabnutzung
	rubber *= mix(1.25, 0.8, smoothstep(0.1, 0.4, abs(across)));
	ALBEDO = mix(rubber, arrow * 0.6, chev * 0.9);
	EMISSION = arrow * chev * mix(0.35, 1.5, magnet) * leucht;
	ROUGHNESS = mix(mix(0.72, 0.4, chev), 0.28, magnet * 0.8);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	vec3 t = TANGENT / max(length(TANGENT), 0.0001);
	NORMAL = normalize(NORMAL - t * slope * 0.45);
}
