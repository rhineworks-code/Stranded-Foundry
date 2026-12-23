shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Gelände: sechs Bodenschichten (Gras, trockenes Gras, Erde, Sand, Geröll, Erzgestein) mit Höhenkarte.
// Übergänge folgen der Höhe (Steine ragen aus der Erde, Sand läuft in die Fugen), Kacheln werden
// zufällig versetzt gemischt, Erzfelder sind anstehendes Gestein mit Adern in Erzfarbe.
// ground_tex: r = trockenes Gras, g = Erde, b = Sand, a = Geröll (je Kachel, weich gefiltert).

uniform sampler2D map_tex : filter_nearest, repeat_enable;      // Fenster von WIN x WIN Kacheln, wiederholt sich
uniform sampler2D water_mask : filter_linear, repeat_enable;
uniform sampler2D ground_tex : filter_linear, repeat_enable;
uniform sampler2D fog_tex : filter_linear;
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;   // Farbe + Höhe
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;                  // Normale, Rauheit, Schatten/Ader
uniform sampler2D water_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear;
uniform vec2 map_size = vec2(768.0, 768.0);
uniform float night = 0.0;         // Erz hebt sich nachts mit schwachem Eigenlicht ab
uniform float rust = 0.0;          // rostrote Erde an der Absturzstelle
uniform bool untile = true;        // zweite Probe gegen sichtbare Wiederholung (ab mittlerer Qualität)

const float WIN = 768.0;
const float SCALE = 0.32;          // 1 / Kachelbreite der Texturen

varying vec2 tp_v;

void vertex() {
	tp_v = UV * map_size;
}

vec4 lin(vec4 c) { return vec4(cs_lin(c.rgb), c.a); }

void layer(int l, vec2 uv, vec2 dx, vec2 dy, float k, out vec4 a, out vec4 n) {
	float fl = float(l);
	if (!untile) {
		a = lin(textureGrad(ground_a, vec3(uv, fl), dx, dy));
		n = textureGrad(ground_n, vec3(uv, fl), dx, dy);
		return;
	}
	float i = floor(k);
	float f = k - i;
	vec2 oa = sin(vec2(3.0, 7.0) * (i + fl * 1.7));
	vec2 ob = sin(vec2(3.0, 7.0) * (i + 1.0 + fl * 1.7));
	vec4 a1 = lin(textureGrad(ground_a, vec3(uv + oa, fl), dx, dy));
	vec4 a2 = lin(textureGrad(ground_a, vec3(uv + ob, fl), dx, dy));
	float t = smoothstep(0.25, 0.75, f + (a2.a - a1.a) * 0.35);
	a = mix(a1, a2, t);
	n = mix(textureGrad(ground_n, vec3(uv + oa, fl), dx, dy), textureGrad(ground_n, vec3(uv + ob, fl), dx, dy), t);
}

// Schicht b über a legen: w = Anteil, die Höhen entscheiden über den genauen Rand
float over(inout vec4 a, inout vec4 n, vec4 b, vec4 m, float w) {
	float t = clamp((b.a - a.a + (w * 2.0 - 1.0) * 1.3) * 2.2 + 0.5, 0.0, 1.0);
	a = mix(a, b, t);
	n = mix(n, m, t);
	return t;
}

// Gesteinston, Aderfarbe, (Metall, Rauheit, Leuchten) je Erzart
void ore_look(float k, out vec3 host, out vec3 vein, out vec3 mrl) {
	host = vec3(0.66, 0.84, 1.12); vein = vec3(0.36, 0.47, 0.64); mrl = vec3(0.15, 0.42, 0.0);                    // Eisen: stahlblaues Gestein
	if (k > 1.5) { host = vec3(1.75, 0.80, 0.40); vein = vec3(0.86, 0.31, 0.08); mrl = vec3(0.12, 0.45, 0.0); }    // Kupfer: kräftig orange
	if (k > 2.5) { host = vec3(0.17, 0.17, 0.18); vein = vec3(0.010, 0.010, 0.012); mrl = vec3(0.0, 0.20, 0.0); }  // Kohle: schwarz, glänzend
	if (k > 3.5) { host = vec3(2.10, 1.92, 1.58); vein = vec3(0.74, 0.68, 0.55); mrl = vec3(0.0, 0.7, 0.0); }      // Stein: hell, sandfarben
	if (k > 4.5) { host = vec3(0.26, 0.22, 0.20); vein = vec3(0.006, 0.005, 0.007); mrl = vec3(0.0, 0.08, 0.0); }  // Öl
	if (k > 5.5) { host = vec3(0.70, 1.20, 0.45); vein = vec3(0.24, 0.72, 0.08); mrl = vec3(0.0, 0.4, 0.35); }     // Uran: grün
	if (k > 6.5) { host = vec3(0.92, 0.62, 1.30); vein = vec3(0.46, 0.18, 0.84); mrl = vec3(0.0, 0.14, 0.3); }     // Kristall: violett
}

void fragment() {
	vec2 tp = tp_v;
	vec2 uv = tp * SCALE;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 mac = texture(macro, tp / 96.0).rgb;
	vec3 mac2 = texture(macro, tp / 31.0 + vec2(0.37, 0.71)).rgb;
	vec3 macf = texture(macro, tp / 7.0 + vec2(0.13, 0.57)).rgb;
	float k = mac2.g * 7.0 + macf.r * 1.5;

	// Bodenanteile mit verzerrten, organischen Rändern
	vec2 warp = (mac2.rg - 0.5) * 2.2 + (macf.gb - 0.5) * 1.0;
	vec4 g = texture(ground_tex, (tp + warp) / WIN);
	float edge = (macf.r - 0.5) * 0.4;
	float w_dry = clamp(max(smoothstep(0.25, 1.05, g.r + edge) * 0.58, smoothstep(0.48, 0.72, mac.r + edge * 0.3) * 0.36), 0.0, 1.0);
	float w_dirt = smoothstep(0.12, 0.88, g.g + edge);
	float w_sand = smoothstep(0.12, 0.88, g.b + edge);
	float w_grav = smoothstep(0.10, 0.80, g.a + edge) * (1.0 - 0.55 * smoothstep(0.50, 0.72, macf.g));
	// kahle Stellen in der Wiese
	w_dirt = max(w_dirt, smoothstep(0.66, 0.80, macf.g * 0.55 + mac2.r * 0.45) * 0.72);

	// Ufer
	float wmask = texture(water_mask, tp / WIN).r;
	float nz = (texture(macro, tp / 5.0).g - 0.5) * 0.16 + (mac2.b - 0.5) * 0.12;
	float wv = wmask + nz;
	w_sand = max(w_sand, smoothstep(0.18, 0.40, wv));

	// Erz: weiche Maske aus den vier Nachbarkacheln, Aussehen anteilig gemischt
	vec2 op = tp + warp * 0.45 - 0.5;
	vec2 of = fract(op);
	vec2 ob = floor(op);
	float ore = 0.0;
	vec3 o_host = vec3(0.0);
	vec3 o_vein = vec3(0.0);
	vec3 o_mrl = vec3(0.0);
	float o_cu = 0.0;
	float o_oil = 0.0;
	for (int i = 0; i <= 1; i++) {
		for (int j = 0; j <= 1; j++) {
			float kd = floor(texture(map_tex, (ob + vec2(float(i), float(j)) + 0.5) / WIN).r * 255.0 + 0.5);
			float wgt = (i == 0 ? 1.0 - of.x : of.x) * (j == 0 ? 1.0 - of.y : of.y);
			if (kd > 0.5) {
				vec3 h; vec3 v; vec3 m;
				ore_look(kd, h, v, m);
				ore += wgt;
				o_host += h * wgt; o_vein += v * wgt; o_mrl += m * wgt;
				if (kd > 1.5 && kd < 2.5) o_cu += wgt;
				if (kd > 4.5 && kd < 5.5) o_oil += wgt;
			}
		}
	}
	float w_ore = ore > 0.002 ? smoothstep(0.08, 0.72, ore + edge * 0.7) : 0.0;

	// ---------------------------------------------------------------- Schichten
	vec4 a = vec4(0.0);
	vec4 n = vec4(0.5, 0.5, 0.85, 1.0);
	vec4 b;
	vec4 m;
	float cover = max(max(w_sand, w_grav), w_ore);       // ganz verdeckte Schichten gar nicht erst abtasten
	float grass = 1.0;
	if (cover < 0.995) {
		if (w_dry < 0.99) layer(0, uv, dx, dy, k, a, n);
		if (w_dry > 0.01) {
			layer(1, uv, dx, dy, k, b, m);
			if (w_dry >= 0.99) { a = b; n = m; } else { over(a, n, b, m, w_dry); }
		}
		// großflächige Struktur der Wiese (Horste, Trittspuren) und Farbwechsel
		float big = lin(textureLod(ground_a, vec3(uv * 0.13 + 0.3, 1.0), 2.0)).g;
		a.rgb *= mix(1.0, clamp(big / 0.145, 0.5, 1.6), 0.38);
		a.rgb *= mix(vec3(0.86, 0.96, 0.86), vec3(1.08, 1.10, 0.84), smoothstep(0.3, 0.7, mac2.b));
		a.rgb *= mix(0.84, 1.16, mac.g);
		if (w_dirt > 0.01) {
			layer(2, uv, dx, dy, k, b, m);
			b.rgb = mix(b.rgb, dot(b.rgb, vec3(0.4)) * vec3(1.95, 0.98, 0.56), rust * smoothstep(40.0, 16.0, distance(tp, map_size * 0.5) + (mac2.r - 0.5) * 16.0));
			grass *= 1.0 - over(a, n, b, m, w_dirt);
		}
	}
	if (w_sand > 0.01) {
		layer(3, uv, dx, dy, k, b, m);
		b.rgb *= mix(0.88, 1.08, mac2.r);
		over(a, n, b, m, w_sand);
	}
	if (w_grav > 0.01) {
		layer(4, uv * 0.85, dx * 0.85, dy * 0.85, k, b, m);
		b.rgb *= mix(0.82, 1.12, mac2.r);
		over(a, n, b, m, w_grav);
	}
	float metal = 0.0;
	float glow = 0.0;
	float vm = 0.0;
	float ot = 0.0;
	if (w_ore > 0.01) {
		o_host /= ore; o_vein /= ore; o_mrl /= ore; o_cu /= ore; o_oil /= ore;
		layer(5, uv * 0.8, dx * 0.8, dy * 0.8, k, b, m);
		float v = m.a;
		m.a = 1.0;
		// Flecken innerhalb des Feldes: mal mehr, mal weniger Ader; Verwitterung in der Fläche
		float rich = smoothstep(0.25, 0.7, macf.b * 0.6 + mac2.r * 0.4);
		vm = smoothstep(0.50 - rich * 0.38, 0.72 - rich * 0.34, v + b.a * 0.22) * smoothstep(0.25, 0.8, ore);
		vec3 host = b.rgb * mix(vec3(1.0), o_host, 0.86 + 0.14 * macf.g) * mix(0.88, 1.14, mac2.b);
		vec3 dust = o_vein * 0.6 + host * 0.4;
		host = mix(host, dust * (0.5 + b.a), smoothstep(0.30, 0.05, b.a) * 0.45 * (1.0 - o_oil));   // Abrieb sammelt sich in den Fugen
		vec3 vcol = o_vein * (0.55 + 0.75 * b.a);
		float pat = o_cu * smoothstep(0.52, 0.70, macf.r);                    // Grünspan am Kupfer
		vcol = mix(vcol, vec3(0.09, 0.30, 0.23) * (0.6 + b.a), pat * 0.55);
		b.rgb = mix(host, vcol, vm);
		m.b = mix(m.b, mix(o_mrl.y, 0.8, pat), vm);
		// Öl: schwarze, spiegelnde Lachen in den Senken
		float puddle = o_oil * smoothstep(0.50, 0.32, b.a + (macf.b - 0.5) * 0.5) * smoothstep(0.35, 0.8, ore);
		b.rgb = mix(b.rgb, vec3(0.005, 0.0045, 0.006), puddle);
		m.b = mix(m.b, 0.04, puddle);
		m.rg = mix(m.rg, vec2(0.5), puddle);
		ot = over(a, n, b, m, w_ore);
		metal = o_mrl.x * vm * ot * (1.0 - pat);
		glow = o_mrl.z * vm * ot;
	}
	vec3 col = a.rgb;
	float rough = n.b;
	float ao = n.a;
	vec2 nm = n.rg;

	// nasser Saum am Ufer
	float wm = smoothstep(0.475, 0.505, wv + (a.a - 0.5) * 0.05);
	float wet = smoothstep(0.36, 0.47, wv);
	col *= mix(1.0, 0.42, wet);
	rough = mix(rough, 0.28, wet * 0.8);

	// ---------------------------------------------------------------- Wasser
	float spec = 0.35;
	if (wv > 0.44) {
		vec2 w1 = texture(water_n, tp * 0.23 + vec2(TIME * 0.018, TIME * 0.011)).rg - 0.5;
		vec2 w2 = texture(water_n, tp.yx * 0.11 - vec2(TIME * 0.012, -TIME * 0.015)).rg - 0.5;
		vec2 w3 = texture(water_n, tp * 0.71 + vec2(-TIME * 0.03, TIME * 0.022)).rg - 0.5;
		vec2 wn = w1 * 0.55 + w2.yx * 0.5 + w3 * 0.3;
		float depth = max(wv - 0.49, 0.0) * 3.4;
		vec3 trans = exp(-depth * vec3(5.2, 2.0, 1.7));
		float ca = texture(water_n, tp * 0.30 + wn * 0.12 + vec2(TIME * 0.02, 0.0)).b * texture(water_n, tp * 0.26 - wn * 0.1 - vec2(0.0, TIME * 0.017)).b;
		vec3 bed = lin(textureLod(ground_a, vec3(uv + wn * 0.05, 3.0), 1.0)).rgb * 0.62 * (1.0 + ca * 2.2);
		vec3 deep = mix(vec3(0.010, 0.050, 0.055), vec3(0.006, 0.026, 0.040), smoothstep(0.6, 1.8, depth));
		vec3 wc = mix(deep, bed * vec3(0.80, 0.98, 0.92), trans);
		// Schaumsaum aus aufgelösten Blasen
		float roll = 0.5 + 0.5 * sin(TIME * 0.9 + mac2.r * 22.0 + macf.g * 9.0);
		float line = smoothstep(0.0, 0.012, wv - 0.482) * smoothstep(0.050 + roll * 0.02, 0.012, wv - 0.482);
		float bub = texture(water_n, tp * 0.55 + wn * 0.25).b * 0.8 + texture(water_n, tp * 1.3).b * 0.5;
		float foam = line * smoothstep(0.25, 0.75, bub + line * 0.25) * 0.75;
		wc = mix(wc, vec3(0.62, 0.66, 0.66), foam);
		col = mix(col, wc, wm);
		rough = mix(rough, mix(0.045, 0.6, foam), wm);
		nm = mix(nm, vec2(0.5) + wn * mix(0.30, 0.62, smoothstep(0.0, 0.8, depth)), wm);
		ao = mix(ao, 1.0, wm);
		spec = mix(spec, 0.6, wm);
		metal *= 1.0 - wm;
	}

	// Nebel des Krieges: unerforschte Chunks dunkel
	vec2 fwarp = (texture(macro, tp / 70.0).rg - 0.5) * 14.0;
	float fv = smoothstep(0.25, 0.75, texture(fog_tex, (tp + fwarp) / map_size).r);

	ALBEDO = OUT(mix(vec3(0.03, 0.035, 0.05), col, fv));
	ROUGHNESS = rough;
	SPECULAR = mix(spec, 0.5, max(vm * ot, wet));
	METALLIC = metal * fv;
	EMISSION = OUT((o_vein * glow + mix(a.rgb, vec3(0.05, 0.06, 0.08), 0.12) * ot * night * 0.16) * fv);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = vec3(nm, 1.0);
	NORMAL_MAP_DEPTH = mix(1.15, 1.0, wm);
}
