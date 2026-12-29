shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Eine Rakete: steigt auf (t < 0) und zerplatzt bei t = 0. VERTEX = Richtung des Funkens, UV = Ecke,
// UV2 = Tempo und Zufall, COLOR.r = wie weit der Funke im Schweif zurückliegt (Sekunden)
uniform float t = -9.0;
uniform float rad = 6.0;
uniform float hoehe = 18.0;
uniform vec3 farbe = vec3(1.0, 0.5, 0.2);
uniform vec3 farbe2 = vec3(1.0, 0.9, 0.6);
uniform float weide = 0.0;         // 1 = lange, herabhängende goldene Äste
uniform float gr = 0.10;
varying vec4 f;

void vertex() {
	float a = t - COLOR.r * (1.0 + weide * 1.4);
	vec3 p;
	float an;
	float g = gr;
	if (a < 0.0) {
		float k = clamp(-a / 1.25, 0.0, 1.0);
		p = vec3(sin(a * 9.0) * 0.10, -hoehe * k * k, cos(a * 7.0) * 0.08);
		an = step(UV2.y, 0.05) * step(-a, 1.25) * (1.0 - COLOR.r * 5.0) * step(t, 0.0) * 0.8;
		g *= 0.8;
		f.rgb = vec3(1.0, 0.72, 0.36);
	} else {
		float zug = mix(2.7, 1.9, weide);
		p = VERTEX * rad * UV2.x * (1.0 - exp(-zug * a));
		p.y -= mix(0.55, 1.05, weide) * a * a;
		float ende = mix(1.9, 3.4, weide) * (0.75 + 0.35 * UV2.y);
		an = pow(max(0.0, 1.0 - a / ende), 1.3) * (1.0 - COLOR.r * 3.2);
		// gegen Ende flackern die Funken
		an *= mix(1.0, step(0.45, fract(UV2.y * 17.0 + a * (7.0 + UV2.y * 5.0))), smoothstep(0.45, 0.7, a / ende));
		f.rgb = mix(vec3(1.0, 0.96, 0.88), mix(farbe, farbe2, step(0.6, UV2.y)), smoothstep(0.0, 0.22, a));
	}
	f.a = an;
	vec4 o = MODELVIEW_MATRIX * vec4(p, 1.0);
	float weit = -o.z;
	o.xy += UV * g * max(1.0, weit * 0.016) * step(0.001, an);
	POSITION = PROJECTION_MATRIX * o;
}

void fragment() {
	float d = length(UV);
	float kern = exp(-d * d * 34.0);
	ALBEDO = (f.rgb * f.rgb * exp(-d * d * 4.0) * 2.6 + mix(f.rgb, vec3(1.0), 0.5) * kern * 1.6) * f.a * step(d, 1.0);
	ALPHA = 1.0;
}
