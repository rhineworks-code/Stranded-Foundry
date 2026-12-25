shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/tiere/tier.gdshaderinc"
// COLOR: r = helle Unterseite, g = Zeichnung, b = Material (Nummer/16), a = Verdeckung. CUSTOM0 = Ort in Ruhestellung.
instance uniform float zu = 0.0;                  // Augenlid 0 offen, 1 zu
instance uniform float froh = 0.0;                // 1 = vor Behagen halb geschlossen
uniform vec4 ton_lid : source_color = vec4(0.5, 0.35, 0.2, 1.0);
uniform float pupille = 0.36;                     // Pupille und Iris als Anteil des Augenradius
uniform float iris = 0.74;
uniform vec4 ton_wange : source_color = vec4(1.0, 0.45, 0.42, 1.0);
varying vec4 ruhe4;
varying vec4 rn;
varying vec3 kamm;
varying flat float mat_id;

void vertex() {
	ruhe4 = CUSTOM0;
	vec3 d = strich3(CUSTOM0.w);
	kamm = (MODELVIEW_MATRIX * vec4(normalize(d - NORMAL * dot(d, NORMAL) + vec3(1e-4)), 0.0)).xyz;
	rn = CUSTOM1;
	mat_id = floor(COLOR.b * 16.0);
}

void fragment() {
	int m = int(mat_id + 0.5);
	vec3 ruhe = ruhe4.xyz;
	vec3 n = normalize(rn.xyz);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z + 1e-5;
	vec2 uv = w.x > w.y && w.x > w.z ? ruhe.yz : (w.y > w.z ? ruhe.xz : ruhe.xy);
	bool pelz = fell > 0.5 && m == 0;
	vec2 fuv = haar_uv(ruhe, n, ruhe4.w);
	vec4 h = pelz ? texture(haut_n, fuv * 1.2) : texture(haut_n, uv * korn);
	vec2 b = (pelz ? vec2(h.r, h.g) : vec2(h.b, h.a)) - 0.5;
	vec4 hf = pelz ? texture(haar, fuv) : vec4(0.5);
	float ma = texture(macro, uv * 0.9).r;
	float mf = texture(macro, uv * 4.3 + 0.37).g;
	vec3 col;
	float rough = rau;
	float met = 0.0;
	float spec = 0.35;
	vec3 em = vec3(0.0);
	float stark = mix(0.55, 0.42, fell);
	vec3 back = vec3(0.0);
	if (m == 0) {
		float rand = pelz ? (hf.g - 0.5) * 0.62 + (hf.b - 0.5) * 0.55 + (mf - 0.5) * 0.3 : (mf - 0.5) * 0.40;
		float hell = smoothstep(pelz ? 0.22 : 0.28, pelz ? 0.78 : 0.72, COLOR.r + rand);
		float dunkel = smoothstep(pelz ? 0.22 : 0.30, pelz ? 0.78 : 0.70, COLOR.g + rand);
		col = mix(HINTED(ton_oben.rgb), HINTED(ton_unten.rgb), hell);
		vec3 z = mix(HINTED(ton_zeich.rgb), HINTED(ton_glut.rgb) * 0.35, zeich_glut);
		col = mix(col, z, dunkel);
		col *= pelz ? mix(0.62, 1.10, hf.r) * mix(0.80, 1.20, hf.g) * mix(0.86, 1.12, hf.b) : mix(0.72, 1.22, ma) * mix(0.86, 1.12, mf);
		float lt = smoothstep(0.45, 0.75, min(COLOR.r, COLOR.g) + rand * 0.35);       // beide Masken voll = Leuchtzeichnung
		col = mix(col, HINTED(ton_glut.rgb) * 0.30, lt);
		em = HINTED(ton_glut.rgb) * (dunkel * zeich_glut * (1.0 - lt) + lt) * glut;
		if (fell < 0.5) col = mix(col, HINTED(ton_wange.rgb), clamp(-rn.w, 0.0, 1.0) * 0.75);
	} else if (m == 1) {
		col = HINTED(ton_horn.rgb) * mix(0.7, 1.25, mf);
		rough = 0.36; spec = 0.5; stark = 0.12;
	} else if (m == 2) {
		// Auge: r = nach vorn, g = nach oben, rn.w = zur Seite. Iris mit Fasern, dunkler Rand, Pupille, feuchte Hornhaut
		vec2 e = vec2(rn.w, COLOR.g) * 2.0 - 1.0;
		float r = COLOR.r > 0.02 ? length(e) : 1.0;
		float w1 = atan(e.y, e.x);
		float faser = texture(macro, vec2(w1 * 1.6, r * 0.35)).g * 0.6 + texture(macro, vec2(w1 * 4.1 + 0.3, r * 0.5)).r * 0.4;
		float auf = clamp((r - pupille) / max(iris - pupille, 0.01), 0.0, 1.0);
		vec3 ic = HINTED(ton_auge.rgb) * mix(0.55, 1.35, faser) * mix(1.25, 0.62, auf);
		ic *= mix(0.70, 1.35, smoothstep(0.6, -0.6, e.y));                                          // Licht sammelt sich unten in der Iris
		ic = mix(ic, ic * 0.10, smoothstep(0.80, 1.0, auf));
		col = mix(ic, vec3(0.045, 0.030, 0.024), smoothstep(iris - 0.03, iris + 0.03, r));          // Rand der Iris, dahinter dunkle Bindehaut
		col = mix(col, vec3(0.004), 1.0 - smoothstep(pupille - 0.035, pupille + 0.025, r));
		em = col * 0.10;
		// Spiegelung von Himmel und einer weichen Lichtquelle, wandert mit dem Betrachter
		vec3 rf = reflect(-VIEW, NORMAL);
		float fres = 0.04 + 0.5 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		vec3 rw = (INV_VIEW_MATRIX * vec4(rf, 0.0)).xyz;
		float himmel = smoothstep(0.05, 0.75, rw.y);
		float punkt = smoothstep(0.940, 0.968, dot(rf, normalize(vec3(-0.50, 0.62, 0.60))));
		em += vec3(0.62, 0.74, 0.88) * himmel * fres * 0.55 + vec3(0.62) * punkt;
		rough = 0.06; spec = 0.6; stark = 0.0;
		float c = max(zu, froh);
		if (c > 0.01) {
			float ob = mix(1.25, zu > froh ? -0.30 : 0.26, c);
			float un = mix(-1.25, zu > froh ? -0.30 : -0.26, c);
			float px = fwidth(e.y) + 1e-4;
			float lid = clamp(smoothstep(ob - px, ob + px, e.y) + smoothstep(un + px, un - px, e.y), 0.0, 1.0);
			col = mix(col, HINTED(ton_lid.rgb) * mix(0.75, 1.15, mf), lid);
			em *= 1.0 - lid;
			rough = mix(rough, 0.7, lid);
			spec = mix(spec, 0.25, lid);
		}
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
		col = vec3(0.62, 0.20, 0.22); rough = 0.42; stark = 0.05;                                  // Zunge, rosa Näschen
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
	if (pelz) { t1 = normalize(kamm); t2 = cross(nn, t1); }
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
	RIM = m == 0 ? 0.22 * fell : 0.0;
	RIM_TINT = 0.6;
}
