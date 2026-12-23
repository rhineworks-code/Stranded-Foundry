shader_type sky;
// Studio für Spiegelungen: dunkler Raum, große weiche Lichtflächen oben und seitlich, blaue Kante von hinten
float box(vec3 d, vec3 n, vec3 u, vec2 s, float soft) {
	float k = dot(d, n);
	if (k <= 0.0) return 0.0;
	vec3 r = normalize(cross(u, n));
	vec2 p = vec2(dot(d, r), dot(d, normalize(cross(n, r)))) / k;
	vec2 q = smoothstep(s + soft, s, abs(p));
	return q.x * q.y;
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.020, 0.030, 0.055), vec3(0.10, 0.14, 0.22), smoothstep(-0.4, 0.9, d.y));
	c += vec3(2.6, 2.7, 2.9) * box(d, normalize(vec3(-0.35, 0.95, 0.45)), vec3(0.0, 0.0, 1.0), vec2(1.1, 0.35), 0.25);
	c += vec3(1.5, 1.6, 1.8) * box(d, normalize(vec3(0.95, 0.25, 0.55)), vec3(0.0, 1.0, 0.0), vec2(0.18, 0.9), 0.15);
	c += vec3(0.9, 1.0, 1.15) * box(d, normalize(vec3(-0.9, 0.05, 0.75)), vec3(0.0, 1.0, 0.0), vec2(0.35, 0.7), 0.30);
	c += mix(vec3(0.42, 0.50, 0.62), vec3(1.15, 1.18, 1.22), smoothstep(-0.10, 0.22, d.y)) * box(d, vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 0.0), vec2(1.6, 0.55), 0.5);     // Fläche hinter der Kamera: macht die Vorderseiten hell
	c += vec3(0.05, 0.45, 1.5) * box(d, normalize(vec3(0.2, -0.75, 0.55)), vec3(0.0, 0.0, 1.0), vec2(1.4, 0.30), 0.35);
	COLOR = c;
}
