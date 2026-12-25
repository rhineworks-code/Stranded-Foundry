// Hallen aufschneiden: In der Ansicht von oben verschwindet über der Schnitthöhe alles, was im Rechteck einer offenen Halle liegt.
uniform vec4 schnitt_a = vec4(0.0);      // Rechteck (min x, min z, max x, max z) in Weltkoordinaten
uniform vec4 schnitt_b = vec4(0.0);
uniform vec2 schnitt_ha = vec2(1e6, 0.0); // Höhe, Stärke 0..1
uniform vec2 schnitt_hb = vec2(1e6, 0.0);
uniform vec2 schnitt_alle = vec2(0.0, 0.0); // x = 1: überall, je Teil ab eigener Schnitthöhe; y = Stärke

float schnitt_rauschen(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

bool weggeschnitten(vec3 w, float eigen, vec2 frag) {
	float s = 0.0;
	if (w.x > schnitt_a.x && w.z > schnitt_a.y && w.x < schnitt_a.z && w.z < schnitt_a.w && w.y > schnitt_ha.x) s = schnitt_ha.y;
	if (w.x > schnitt_b.x && w.z > schnitt_b.y && w.x < schnitt_b.z && w.z < schnitt_b.w && w.y > schnitt_hb.x) s = max(s, schnitt_hb.y);
	if (schnitt_alle.x > 0.5 && w.y > eigen) s = max(s, schnitt_alle.y);
	return s > 0.001 && s >= schnitt_rauschen(frag) * 0.98 + 0.02;
}
