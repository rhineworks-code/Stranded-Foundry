shader_type spatial;
render_mode cull_disabled;
// Förderband-Oberfläche: Gummigurt mit Querrippen und leuchtenden Richtungspfeilen,
// komplett berechnet (scharf in jeder Entfernung). UV.x = Laufrichtung (Kacheln), UV.y = quer 0..1.

uniform float speed = 1.0;                                   // Kacheln pro Sekunde
uniform vec3 arrow : source_color = vec3(1.0, 0.62, 0.08);
uniform float moving = 1.0;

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
	float slope = (step(ph, 0.22) - step(0.55, ph) * step(ph, 0.78)) * vis;
	// Pfeile: zwei je Kachel
	float cu = fract(u * 2.0 + abs(across) * 1.7) - 0.5;
	float aa = max(fwidth(UV.x) * 2.0, 0.004) + 0.01;
	float chev = line(cu, 0.0, 0.075, aa) * (1.0 - smoothstep(0.17, 0.19, abs(across)));
	vec3 rubber = mix(vec3(0.030, 0.031, 0.034), vec3(0.062, 0.063, 0.067), mix(0.5, rib, vis));
	// Randabnutzung
	rubber *= mix(1.25, 0.8, smoothstep(0.1, 0.4, abs(across)));
	ALBEDO = mix(rubber, arrow * 0.6, chev * 0.9);
	EMISSION = arrow * chev * 0.35;
	ROUGHNESS = mix(0.72, 0.4, chev);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	vec3 t = normalize(TANGENT);
	NORMAL = normalize(NORMAL - t * slope * 0.45);
}
