shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/tiere/tier.gdshaderinc"
// COLOR: r = helle Unterseite, g = Zeichnung, b = Material (Nummer/16), a = Verdeckung. CUSTOM0 = Ort in Ruhestellung.
instance uniform float zu = 0.0;                  // Augenlid 0 offen, 1 zu
varying vec3 ruhe;
varying vec3 rn;
varying flat float mat_id;

void vertex() {
	ruhe = CUSTOM0.xyz;
	rn = CUSTOM1.xyz;
	mat_id = floor(COLOR.b * 16.0);
}

void fragment() {
	int m = int(mat_id + 0.5);
	vec3 n = normalize(rn);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z + 1e-5;
	vec2 uv = w.x > w.y && w.x > w.z ? ruhe.yz : (w.y > w.z ? ruhe.xz : ruhe.xy);
	vec4 h = texture(haut_n, uv * korn);
	vec2 b = mix(vec2(h.b, h.a), vec2(h.r, h.g), fell) - 0.5;
	float ma = texture(macro, uv * 0.9).r;
	float mf = texture(macro, uv * 4.3 + 0.37).g;
	vec3 col;
	float rough = rau;
	float met = 0.0;
	float spec = 0.35;
	vec3 em = vec3(0.0);
	float stark = mix(0.9, 0.75, fell);
	vec3 back = vec3(0.0);
	if (m == 0) {
		float rand = (mf - 0.5) * 0.55 + b.y * 0.5 * fell;
		float hell = smoothstep(0.28, 0.72, COLOR.r + rand * 0.7);
		float dunkel = smoothstep(0.30, 0.70, COLOR.g + rand * 0.7);
		col = mix(HINTED(ton_oben.rgb), HINTED(ton_unten.rgb), hell);
		vec3 z = mix(HINTED(ton_zeich.rgb), HINTED(ton_glut.rgb) * 0.35, zeich_glut);
		col = mix(col, z, dunkel);
		col *= mix(0.72, 1.22, ma) * mix(0.86, 1.12, mf) * (1.0 + b.x * 0.35 * fell);
		float lt = smoothstep(0.45, 0.75, min(COLOR.r, COLOR.g) + rand * 0.35);       // beide Masken voll = Leuchtzeichnung
		col = mix(col, HINTED(ton_glut.rgb) * 0.30, lt);
		em = HINTED(ton_glut.rgb) * (dunkel * zeich_glut * (1.0 - lt) + lt) * glut;
	} else if (m == 1) {
		col = HINTED(ton_horn.rgb) * mix(0.7, 1.25, mf);
		rough = 0.36; spec = 0.5; stark = 0.12;
	} else if (m == 2) {
		// Auge: r = Winkel zur Blickrichtung (1 = Mitte)
		float a = COLOR.r;
		float iris = smoothstep(0.480, 0.520, a);
		float pup = smoothstep(0.840, 0.862, a);
		vec3 ic = HINTED(ton_auge.rgb) * mix(0.35, 1.35, smoothstep(0.50, 0.86, a)) * mix(0.7, 1.3, texture(macro, uv * 21.0).g);
		col = mix(vec3(0.05, 0.045, 0.04), ic, iris);
		col = mix(col, vec3(0.004), pup);
		em = ic * iris * (1.0 - pup) * 0.10;
		rough = 0.05; spec = 0.8; stark = 0.0;
		float lid = step(0.5, zu);
		col = mix(col, HINTED(ton_oben.rgb) * 0.7, lid); em *= 1.0 - lid; rough = mix(rough, 0.7, lid);
	} else if (m == 3) {
		col = HINTED(ton_glut.rgb) * 0.5;
		em = HINTED(ton_glut.rgb) * glut * mix(0.75, 1.25, mf) * mix(0.12, 1.0, COLOR.r * COLOR.r);
		col *= mix(0.4, 1.0, COLOR.r);
		rough = 0.4; stark = 0.1;
	} else if (m == 4) {
		float kante = smoothstep(0.30, 0.70, COLOR.r + (mf - 0.5) * 0.5);
		col = mix(HINTED(ton_panzer.rgb), HINTED(ton_horn.rgb), kante) * mix(0.62, 1.30, ma) * mix(0.82, 1.15, mf);
		vec4 h2 = texture(haut_n, uv * korn * 0.55);
		b = (vec2(h2.r, h2.g) - 0.5) * 0.9;
		rough = mix(0.46, 0.72, mf); spec = 0.45; stark = 0.55;
	} else if (m == 5) {
		// Feder oder Flughaut
		col = mix(HINTED(ton_feder.rgb), HINTED(ton_unten.rgb), COLOR.r);
		float dunkel = smoothstep(0.35, 0.65, COLOR.g + (mf - 0.5) * 0.25);
		col = mix(col, HINTED(ton_zeich.rgb), dunkel * (1.0 - zeich_glut));
		em = HINTED(ton_glut.rgb) * dunkel * zeich_glut * glut;
		col *= mix(0.80, 1.18, ma) * (1.0 + b.y * 0.5);
		rough = 0.6; back = col * 0.55; stark = 0.35;
	} else if (m == 6) {
		col = vec3(0.012, 0.011, 0.012); rough = 0.28; spec = 0.6; stark = 0.25;
	} else {
		col = vec3(0.42, 0.13, 0.13); rough = 0.35; stark = 0.1;
	}
	col *= mix(0.55, 1.0, COLOR.a);
	if (schleim > 0.0 && m == 0) {
		float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
		em += ((col * 0.35 + HINTED(ton_glut.rgb) * 0.22) * fr + col * 0.22) * schleim;
		back = col * 0.6 * schleim;
		stark *= 0.15;
	}
	vec3 nn = NORMAL;
	if (m == 5 && !FRONT_FACING) nn = -nn;
	else if (!FRONT_FACING) nn = -nn;
	// Struktur in Sichtkoordinaten: zwei Achsen quer zur Normalen
	vec3 t1 = normalize(cross(nn, vec3(0.0, 1.0, 0.13)));
	vec3 t2 = cross(nn, t1);
	NORMAL = normalize(nn + (t1 * b.x + t2 * b.y) * stark);
	col = mix(col, vec3(1.0, 0.25, 0.15), treffer * 0.6);
	ALBEDO = OUT(col);
	ROUGHNESS = rough;
	METALLIC = met;
	SPECULAR = spec;
	EMISSION = OUT(em + vec3(0.8, 0.1, 0.05) * treffer * 0.35);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = OUT(back);
	RIM = m == 0 ? 0.35 * fell : 0.0;
	RIM_TINT = 0.6;
}
