// Bäume in der Ansicht von oben: Sie behalten immer ihre Größe. Wer die Figur verdeckt, löst sich dort auf,
// ebenso Kronenteile dicht vor der Kamera (man taucht beim Heranzoomen durch das Laub). Der Schatten bleibt.
uniform vec3 player_pos = vec3(-1000.0);
uniform vec3 cam_pos = vec3(1.0e5);
uniform float fade_r = 0.0;      // 0 = Ego-Ansicht

bool ausgeblendet(vec3 p, vec2 pixel) {
	if (fade_r <= 0.0) {           // Ego-Ansicht: Blätter direkt vor dem Helm lösen sich auf
		return smoothstep(0.14, 0.42, distance(p, cam_pos)) < fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	}
	if (p.y < player_pos.y + 0.9) return false;
	vec3 a = player_pos + vec3(0.0, 0.6, 0.0);
	vec3 b = cam_pos - a;
	float t = dot(p - a, b) / max(dot(b, b), 0.01);          // 0 an der Figur, 1 an der Kamera
	float d = min(length(p - a - b * clamp(t, 0.0, 1.0)), length(p.xz - player_pos.xz));
	float f = smoothstep(fade_r * 0.7, fade_r, d);
	f = min(f, 1.0 - smoothstep(0.66, 0.72, t));
	return f < fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}
