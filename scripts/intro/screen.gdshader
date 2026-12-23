shader_type spatial;
render_mode unshaded, cull_disabled;
// sterbende Cockpit-Bildschirme: Warnanzeigen, Zeilen, Bildstörungen
uniform float seed = 0.0;
uniform int kind = 0;
uniform float life = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float box(vec2 p, vec2 b) { vec2 d = abs(p) - b; return step(max(d.x, d.y), 0.0); }
void fragment() {
	vec2 uv = UV;
	float tk = floor(TIME * 11.0);
	float gl = step(0.86, h(vec2(tk, seed)));
	uv.x += (h(vec2(floor(uv.y * 22.0), tk + seed)) - 0.5) * 0.16 * gl;
	float blink = step(0.5, fract(TIME * 1.1 + seed * 0.13));
	vec3 red = vec3(1.0, 0.10, 0.05);
	vec3 amb = vec3(1.0, 0.52, 0.12);
	vec3 col = vec3(0.020, 0.006, 0.006);
	if (kind == 0) {
		// Warndreieck und Textzeilen
		vec2 q = (uv - vec2(0.24, 0.5)) * vec2(1.7, 1.0);
		float tri = step(abs(q.x) * 1.9, 0.30 + q.y * -1.0 * -1.0 + 0.02) * step(q.y, 0.30) * step(-0.30, q.y);
		tri = step(abs(q.x), (q.y + 0.30) * 0.58) * step(q.y, 0.30) * step(-0.30, q.y);
		float ex = box(q - vec2(0.0, 0.04), vec2(0.035, 0.13)) + box(q - vec2(0.0, 0.23), vec2(0.035, 0.03));
		col += red * tri * (1.0 - min(ex, 1.0)) * (0.35 + 0.9 * blink);
		float ln = floor(uv.y * 9.0);
		float w = 0.25 + 0.55 * h(vec2(ln, seed));
		col += amb * step(0.50, uv.x) * step(uv.x, 0.50 + 0.44 * w) * step(0.35, fract(uv.y * 9.0)) * step(fract(uv.y * 9.0), 0.70) * step(0.08, uv.y) * step(uv.y, 0.93) * step(0.25, h(vec2(floor(uv.x * 46.0), ln + seed))) * 0.8;
	} else if (kind == 1) {
		// Umriss des Schiffs mit Schadensfeldern
		vec2 q = (uv - 0.5) * vec2(2.0, 1.1);
		float hull = smoothstep(0.012, 0.0, abs(length(q * vec2(0.55, 2.2)) - 0.42));
		float wing = smoothstep(0.012, 0.0, abs(abs(q.y) - 0.42 * smoothstep(0.35, -0.55, q.x))) * step(abs(q.x + 0.15), 0.40);
		col += amb * (hull + wing) * 0.9;
		for (int i = 0; i < 4; i++) {
			vec2 c = vec2(-0.5 + float(i) * 0.30, (h(vec2(float(i), 3.0)) - 0.5) * 0.4);
			col += red * smoothstep(0.075, 0.06, length(q - c)) * (0.3 + 0.9 * step(0.5, fract(TIME * 1.4 + float(i) * 0.31)));
		}
	} else {
		// Kurven, die auf null fallen
		float y = 0.5 + 0.28 * sin(uv.x * 34.0 - TIME * 6.0) * exp(-uv.x * 3.0) * h(vec2(tk * 0.1, 2.0));
		col += amb * smoothstep(0.02, 0.0, abs(uv.y - y));
		col += red * 0.18 * (step(0.96, fract(uv.x * 8.0)) + step(0.94, fract(uv.y * 5.0)));
		col += red * box(uv - vec2(0.76, 0.2), vec2(0.17, 0.07)) * blink;
	}
	col *= 0.75 + 0.25 * sin(uv.y * 420.0);
	col *= life * (1.0 - 0.75 * step(0.93, h(vec2(floor(TIME * 17.0), seed + 5.0))));
	col += vec3(0.5, 0.35, 0.3) * step(0.985, h(uv * 190.0 + tk)) * gl;
	ALBEDO = col * 1.6;
}
