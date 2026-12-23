// Gemeinsames Windfeld für Stämme, Äste und Laub: hängt nur vom Ruhepunkt ab,
// deshalb bewegt sich ein Blatt genau mit dem Ast, an dem es sitzt.
uniform float wind = 1.0;          // 1 = leichte Brise, 3 = Sturm

vec3 wind_offset(vec3 v, vec3 origin, float stiff) {
	float h = max(v.y - 0.3, 0.0);
	float ph = origin.x * 0.11 + origin.z * 0.07;
	// Böen laufen als Wellen über das Land
	float gust = 0.55 + 0.45 * sin(TIME * 0.45 - ph * 2.3) * sin(TIME * 0.21 + ph);
	float a = (sin(TIME * 1.05 - ph * 9.0) * 0.5 + 0.55) * gust * wind;
	float r = length(v.xz);
	vec3 d = vec3(1.0, 0.0, 0.42) * a * h * h * 0.0085 / stiff;
	float b = sin(TIME * 1.9 + v.x * 1.5 + v.z * 1.9 + v.y * 0.8 + ph * 31.0) * (0.4 + 0.6 * gust) * wind;
	d += vec3(0.35 * b, b, -0.5 * b) * r * 0.030 / stiff;
	return d;
}
