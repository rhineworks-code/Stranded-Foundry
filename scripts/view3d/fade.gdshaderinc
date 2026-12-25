// Bäume in der Ansicht von oben: Wer die Figur verdeckt, löst sich dort auf (der Schatten bleibt).
// Holt man die Kamera nah heran, wachsen die Kronen nicht bis vor die Linse, sondern werden passend kürzer.
uniform vec3 player_pos = vec3(-1000.0);
uniform vec3 cam_pos = vec3(0.0);
uniform float fade_r = 0.0;      // 0 = Ego-Ansicht: volle Größe, nichts ausblenden
uniform float hoch = 0.0;        // Höhe des Baums im Netz

vec3 kuerzen(vec3 v, mat4 model) {
	if (fade_r <= 0.0 || hoch <= 0.0) return v;
	float k = clamp((cam_pos.y - player_pos.y) * 0.58 / (hoch * length(model[1].xyz)), 0.35, 1.0);
	return v * vec3(mix(1.0, k, 0.7), k, mix(1.0, k, 0.7));
}

bool ausgeblendet(vec3 p, vec2 pixel) {
	if (fade_r <= 0.0 || p.y < player_pos.y + 0.9) return false;
	vec3 a = player_pos + vec3(0.0, 0.6, 0.0);
	vec3 b = cam_pos - a;
	float t = clamp(dot(p - a, b) / max(dot(b, b), 0.01), 0.0, 1.0);
	float d = min(length(p - a - b * t), length(p.xz - player_pos.xz));
	float f = smoothstep(fade_r * 0.7, fade_r, d);
	return f < fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}
