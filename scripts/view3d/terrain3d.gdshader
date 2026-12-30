shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Gelände: sechs Bodenschichten (Gras, trockenes Gras, Erde, Sand, Geröll, Erzgestein) mit Höhenkarte.
// Übergänge folgen der Höhe (Steine ragen aus der Erde, Sand läuft in die Fugen), Kacheln werden
// zufällig versetzt gemischt, Erzfelder sind anstehendes Gestein mit Adern in Erzfarbe.
// ground_tex: r = trockenes Gras, g = Erde, b = Sand, a = Geröll (je Kachel, weich gefiltert).

uniform sampler2D map_tex : filter_nearest, repeat_enable;      // Fenster von WIN x WIN Kacheln, wiederholt sich
uniform sampler2D water_mask : filter_linear, repeat_enable;
uniform sampler2D ground_tex : filter_linear, repeat_enable;
uniform sampler2D fog_tex : filter_linear, repeat_enable;
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;   // Farbe + Höhe
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;                  // Normale, Rauheit, Schatten/Ader
uniform sampler2D water_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec2 win_c = vec2(384.0);          // Mitte des Fensters; weiter weg als win_r liegt nur seine Wiederholung
uniform float win_r = 376.0;
uniform vec2 ship_c = vec2(384.0);         // Absturzstelle
uniform float night = 0.0;         // Erz hebt sich nachts mit schwachem Eigenlicht ab
uniform float rust = 0.0;          // rostrote Erde an der Absturzstelle
uniform float land = 0.0;          // 1 = Welt mit Höhenebenen und Landschaften
uniform sampler2D bio_tex : filter_linear, repeat_enable;     // Anteile Rostwüste, Eis, Vulkan, Pilzwald
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain_wet = 0.0;           // Regen: dunkler, glänzender Boden mit Pfützen
#include "res://scripts/view3d/planet.gdshaderinc"
uniform bool untile = true;        // zweite Probe gegen sichtbare Wiederholung (ab mittlerer Qualität)

const float WIN = 768.0;
const float SCALE = 0.62;          // 1 / Kachelbreite der Texturen

varying vec2 tp_v;
varying vec3 wp;
varying vec3 gn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gn = NORMAL;
	tp_v = wp.xz;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

vec3 tri_rock(vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return HINTED(texture(rock_a, p.zy * s).rgb) * w.x + HINTED(texture(rock_a, p.xz * s).rgb) * w.y + HINTED(texture(rock_a, p.xy * s).rgb) * w.z;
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
	host = vec3(0.70, 0.82, 1.02); vein = vec3(0.24, 0.31, 0.42); mrl = vec3(0.35, 0.40, 0.0);                    // Eisen: stahlblaues Gestein
	if (k > 1.5) { host = vec3(1.75, 0.80, 0.40); vein = vec3(0.86, 0.31, 0.08); mrl = vec3(0.12, 0.45, 0.0); }    // Kupfer: kräftig orange
	if (k > 2.5) { host = vec3(0.17, 0.17, 0.18); vein = vec3(0.010, 0.010, 0.012); mrl = vec3(0.0, 0.20, 0.0); }  // Kohle: schwarz, glänzend
	if (k > 3.5) { host = vec3(2.10, 1.92, 1.58); vein = vec3(0.74, 0.68, 0.55); mrl = vec3(0.0, 0.7, 0.0); }      // Stein: hell, sandfarben
	if (k > 4.5) { host = vec3(0.26, 0.22, 0.20); vein = vec3(0.006, 0.005, 0.007); mrl = vec3(0.0, 0.08, 0.0); }  // Öl
	if (k > 5.5) { host = vec3(0.70, 1.20, 0.45); vein = vec3(0.24, 0.72, 0.08); mrl = vec3(0.0, 0.4, 0.35); }     // Uran: grün
	if (k > 6.5) { host = vec3(0.92, 0.62, 1.30); vein = vec3(0.46, 0.18, 0.84); mrl = vec3(0.0, 0.14, 0.3); }     // Kristall: violett
	if (k > 7.5) { host = vec3(1.25, 0.72, 0.50); vein = vec3(0.70, 0.68, 0.80); mrl = vec3(0.55, 0.26, 0.0); }    // Titan: silbern im Rostgestein
	if (k > 8.5) { host = vec3(1.35, 1.65, 1.95); vein = vec3(0.20, 0.72, 0.95); mrl = vec3(0.0, 0.06, 0.28); }    // Kryo-Eis: türkis
	if (k > 9.5) { host = vec3(0.42, 0.38, 0.30); vein = vec3(0.90, 0.72, 0.05); mrl = vec3(0.0, 0.5, 0.06); }     // Schwefel: gelb
	if (k > 10.5) { host = vec3(0.24, 0.30, 0.34); vein = vec3(0.04, 0.85, 0.58); mrl = vec3(0.0, 0.4, 0.55); }    // Leuchtsporen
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

	// Landschaften: weiche, ausgefranste Übergänge
	vec4 bio = vec4(0.0);
	if (land > 0.5) {
		vec2 bw = (mac.rg - 0.5) * 9.0 + (mac2.gb - 0.5) * 5.0 + (macf.rb - 0.5) * 2.0;
		vec2 bp = tp + bw;
		bio = texture(bio_tex, bp / WIN) * 0.4;
		bio += texture(bio_tex, (bp + vec2(2.2, 0.7)) / WIN) * 0.15 + texture(bio_tex, (bp - vec2(2.2, 0.7)) / WIN) * 0.15;
		bio += texture(bio_tex, (bp + vec2(-0.7, 2.2)) / WIN) * 0.15 + texture(bio_tex, (bp - vec2(-0.7, 2.2)) / WIN) * 0.15;
		if (planet_gruen.w > 0.0) {
			// das Land ergrünt von der Siedlung aus: aus Wüste wird Wiese, trockene und kahle Stellen wachsen zu
			float neu = ergruent(tp, mac.r) * (1.0 - bio.y) * (1.0 - bio.z);
			bio.x *= 1.0 - 0.92 * neu;
			w_dry *= 1.0 - 0.75 * neu;
			w_dirt *= 1.0 - 0.75 * neu;
			w_sand *= 1.0 - 0.90 * neu;
			w_grav *= 1.0 - 0.78 * neu;
		}
	}
	float flat_k = smoothstep(0.80, 0.93, gn.y);

	// Ufer
	vec3 mufer = texture(macro, tp / 3.1 + 0.21).rgb;
	vec2 ufer_w = (mac2.rg - 0.5) * 1.3 + (macf.rg - 0.5) * 1.0 + (mufer.rg - 0.5) * 0.45;       // die Kachelkanten verschwinden in Buchten
	float wmask = texture(water_mask, (tp + ufer_w) / WIN).r;
	float nz = (texture(macro, tp / 5.0).g - 0.5) * 0.12 + (mac2.b - 0.5) * 0.10 + (mufer.b - 0.5) * 0.10;
	float wv = wmask + nz;
	// mal Sandstrand, mal Schlamm, mal wächst das Gras bis ans Wasser
	float strand = smoothstep(0.44, 0.60, mac.g * 0.5 + mac2.r * 0.5);
	float saum = smoothstep(0.16, 0.42, wv + (macf.b - 0.5) * 0.25);
	w_sand = max(w_sand, saum * strand);
	w_dirt = max(w_dirt, smoothstep(0.26, 0.46, wv + (macf.b - 0.5) * 0.20) * (1.0 - strand) * 0.92);
	w_grav = max(w_grav, saum * smoothstep(0.52, 0.66, macf.g) * 0.6);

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
		float big = lin(textureLod(ground_a, vec3(uv * 0.067 + 0.3, 1.0), 2.0)).g;
		a.rgb *= mix(1.0, clamp(big / 0.145, 0.5, 1.6), 0.38);
		a.rgb *= mix(vec3(0.86, 0.96, 0.86), vec3(1.08, 1.10, 0.84), smoothstep(0.3, 0.7, mac2.b));
		a.rgb *= mix(0.84, 1.16, mac.g) * vec3(0.80, 1.03, 0.80);          // sattes Tropengrün
		if (w_dirt > 0.01) {
			layer(2, uv, dx, dy, k, b, m);
			b.rgb = mix(b.rgb, dot(b.rgb, vec3(0.4)) * vec3(1.95, 0.98, 0.56), rust * smoothstep(40.0, 16.0, distance(tp, ship_c) + (mac2.r - 0.5) * 16.0));
			grass *= 1.0 - over(a, n, b, m, w_dirt);
		}
	}
	if (w_sand > 0.01) {
		layer(3, uv, dx, dy, k, b, m);
		b.rgb *= mix(0.88, 1.08, mac2.r);
		over(a, n, b, m, w_sand);
	}
	if (w_grav > 0.01) {
		layer(4, uv * 0.80, dx * 0.80, dy * 0.80, k, b, m);
		b.rgb *= mix(0.82, 1.12, mac2.r);
		over(a, n, b, m, w_grav);
	}
	// ---------------------------------------------------------------- Landschaften einfärben
	float metal = 0.0;
	float glow = 0.0;
	vec3 emit = vec3(0.0);
	float lum = dot(a.rgb, vec3(0.30, 0.55, 0.15));
	float grund = (1.0 - w_sand) * (1.0 - w_grav);      // Sand und Geröll bleiben und werden nur umgefärbt
	if (bio.x > 0.01) {
		// Rostwüste: eisenrote Dünen, dunkle Kruste in den Senken
		vec3 rc = mix(vec3(2.60, 0.92, 0.36), vec3(2.05, 1.05, 0.62), smoothstep(0.35, 0.65, mac2.r)) * (lum * 0.95 + 0.012);
		rc = mix(rc, rc * vec3(0.50, 0.42, 0.44), smoothstep(0.56, 0.74, mac.b * 0.6 + macf.g * 0.4) * 0.75);
		float rip = sin(dot(tp + (mac2.rg - 0.5) * 7.0, vec2(1.9, 0.75)) * 2.1) * 0.5 + 0.5;
		// weiche Dünen und feste, steinige Erde wechseln sich ab
		layer(6, uv * 0.9, dx * 0.9, dy * 0.9, k, b, m);
		float duene = smoothstep(0.42, 0.58, mac.g * 0.55 + mac2.b * 0.45);
		vec3 rn = b.rgb * mix(vec3(1.18, 0.98, 0.86), vec3(0.88, 0.96, 1.05), smoothstep(0.35, 0.65, mac2.r)) * mix(1.0, 0.62, smoothstep(0.56, 0.74, mac.b * 0.6 + macf.g * 0.4));
		rn = mix(rn, mix(rn, dot(rn, vec3(0.4)) * vec3(2.05, 0.92, 0.44), 0.7) * (0.90 + 0.20 * rip), duene);
		m.rg = mix(m.rg, vec2(0.5) + (m.rg - 0.5) * 0.35 + vec2(1.9, 0.75) * 0.045 * cos(dot(tp + (mac2.rg - 0.5) * 7.0, vec2(1.9, 0.75)) * 2.1), duene);
		rc *= mix(1.0, 0.86 + 0.22 * rip, w_sand);
		rc = mix(rc, rn, grund);
		n = mix(n, m, bio.x * grund);
		a.a = mix(a.a, b.a, bio.x * grund);
		a.rgb = mix(a.rgb, rc, bio.x);
	}
	if (bio.y > 0.01) {
		// Eis: verwehter Schnee, an Kuppen blankes Eis, dunkler Fels schaut heraus
		float drift = smoothstep(0.30, 0.52, mac2.g * 0.45 + macf.r * 0.25 + mac.r * 0.3 + (0.5 - a.a) * 0.22 + 0.10);
		layer(7, uv * 0.7, dx * 0.7, dy * 0.7, k, b, m);
		vec3 snow = b.rgb * mix(vec3(0.95, 1.02, 1.10), vec3(1.22, 1.18, 1.12), smoothstep(0.3, 0.75, macf.b + (mac2.b - 0.5) * 0.5));
		vec3 ice = mix(vec3(0.14, 0.34, 0.46), vec3(0.36, 0.60, 0.70), a.a) ;
		float blank = smoothstep(0.60, 0.72, mac.g * 0.6 + macf.g * 0.4);
		vec3 ic = mix(vec3(lum) * vec3(0.75, 0.88, 1.05) + 0.02, mix(snow, ice, blank * 0.8), drift);
		a.rgb = mix(a.rgb, ic, bio.y);
		n.b = mix(n.b, mix(0.62, 0.16, blank * drift), bio.y);
		n.rg = mix(n.rg, mix(n.rg, m.rg + (macf.rg - 0.5) * 0.22, 0.92 * drift), bio.y);
		n.a = mix(n.a, 1.0, bio.y * drift * 0.8);
	}
	if (bio.z > 0.01) {
		// Vulkan: schwarze Schlacke, in den Rissen glüht es
		vec3 vc = vec3(lum) * mix(vec3(0.34, 0.31, 0.31), vec3(0.56, 0.47, 0.43), smoothstep(0.4, 0.7, mac2.r));
		layer(8, uv, dx, dy, k, b, m);
		vc = mix(vc, b.rgb * mix(vec3(1.20, 1.22, 1.32), vec3(1.85, 1.62, 1.55), smoothstep(0.4, 0.7, mac2.r)), grund);
		n = mix(n, m, bio.z * grund);
		a.a = mix(a.a, b.a, bio.z * grund);
		vc = mix(vc, vec3(0.20, 0.17, 0.15) * (0.5 + b.a), smoothstep(0.62, 0.78, mac.r) * 0.45);
		a.rgb = mix(a.rgb, vc, bio.z);
		n.b = mix(n.b, 0.72, bio.z * 0.5);
		vec2 cw = tp + (mac2.rg - 0.5) * 5.0;
		float c1 = abs(textureLod(macro, cw / 34.0, 3.0).r + (macf.r - 0.5) * 0.05 - 0.5);
		float c2 = abs(textureLod(macro, cw / 15.0 + 0.3, 3.0).g + (macf.g - 0.5) * 0.05 - 0.5);
		float hot = smoothstep(0.55, 0.68, mac.g * 0.5 + mac2.b * 0.5);
		float crack = max(smoothstep(0.020, 0.003, c1), smoothstep(0.022, 0.003, c2) * 0.7) * hot * bio.z * flat_k * (1.0 - w_ore);
		float pul = 0.75 + 0.25 * sin(TIME * 0.8 + mac2.r * 30.0);
		emit += mix(vec3(0.9, 0.10, 0.01), vec3(1.6, 0.55, 0.08), crack) * crack * crack * 1.7 * pul;
		a.rgb = mix(a.rgb, vec3(0.012, 0.009, 0.008), smoothstep(0.06, 0.0, min(c1, c2)) * hot * bio.z * 0.8);
	}
	if (bio.w > 0.01) {
		// Pilzwald: dunkles, violett-türkises Moos mit leuchtenden Adern
		vec3 sc = mix(vec3(0.42, 0.78, 0.98), vec3(1.10, 0.52, 1.35), smoothstep(0.35, 0.65, mac2.r + (macf.g - 0.5) * 0.4)) * (lum * 0.62 + 0.008);
		layer(9, uv * 0.9, dx * 0.9, dy * 0.9, k, b, m);
		sc = mix(sc, b.rgb * mix(vec3(0.72, 0.95, 1.05), vec3(1.75, 0.62, 1.65), smoothstep(0.35, 0.65, mac2.r + (macf.g - 0.5) * 0.4)), grund * 0.9);
		n = mix(n, m, bio.w * grund * 0.9);
		a.a = mix(a.a, b.a, bio.w * grund);
		a.rgb = mix(a.rgb, sc, bio.w);
		float net = smoothstep(0.022, 0.0, abs(texture(macro, (tp + (macf.rg - 0.5) * 2.0) / 8.0).b - 0.5)) * smoothstep(0.52, 0.66, mac2.g);
		float dots = smoothstep(0.80, 0.93, texture(macro, tp / 1.7).r) * smoothstep(0.45, 0.62, mac.b);
		float gl = (net * 0.55 + dots) * bio.w * flat_k * (1.0 - w_ore) * (0.35 + 0.65 * night) * (0.7 + 0.3 * sin(TIME * 0.7 + mac2.b * 25.0));
		emit += vec3(0.03, 0.55, 0.42) * gl * 0.8;
	}
	float vm = 0.0;
	float ot = 0.0;
	if (w_ore > 0.01) {
		o_host /= ore; o_vein /= ore; o_mrl /= ore; o_cu /= ore; o_oil /= ore;
		layer(5, uv * 0.55, dx * 0.55, dy * 0.55, k, b, m);
		float v = m.a;
		m.a = 1.0;
		// zwischen anstehendem Gestein liegt gebrochener Erzschotter: jeder Stein ist mehr oder weniger reich
		vec4 sb; vec4 sm;
		layer(10, uv * 0.72, dx * 0.72, dy * 0.72, k, sb, sm);
		float schott = smoothstep(0.34, 0.50, mac2.r * 0.45 + macf.r * 0.40 + (sb.a - b.a) * 0.30 + 0.10) * (1.0 - o_oil * 0.8);
		float stein = smoothstep(0.10, 0.24, dot(sb.rgb, vec3(0.333)));
		b = mix(b, sb, schott);
		m = mix(m, sm, schott);
		v = mix(v * 0.80 + b.a * 0.10, stein * 0.62 + v * 0.18, schott);
		// Flecken innerhalb des Feldes: mal mehr, mal weniger Ader; Verwitterung in der Fläche
		float rich = smoothstep(0.25, 0.7, macf.b * 0.6 + mac2.r * 0.4);
		vm = smoothstep(0.46 - rich * 0.26, 0.86 - rich * 0.26, v + (dot(b.rgb, vec3(0.333)) - 0.16) * 0.9) * smoothstep(0.25, 0.8, ore) * 0.85;
		vec3 host = b.rgb * mix(vec3(1.0), o_host, 0.86 + 0.14 * macf.g) * mix(0.88, 1.14, mac2.b);
		vec3 dust = o_vein * 0.6 + host * 0.4;
		host = mix(host, dust * (0.5 + b.a), smoothstep(0.30, 0.05, b.a) * 0.45 * (1.0 - o_oil));   // Abrieb sammelt sich in den Fugen
		vec3 vcol = o_vein * (0.20 + dot(b.rgb, vec3(0.333)) * 5.0) * 0.72;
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

	// Klippen und Rampen: anstehender Fels, von den Seiten projiziert, mit Schichtbändern
	if (land > 0.5 && gn.y < 0.95) {
		vec3 q = normalize(gn);
		vec3 r1 = tri_rock(wp, q, 0.17);
		vec3 r2 = tri_rock(wp + 3.7, q, 0.53);
		float l1 = dot(r1, vec3(0.333));
		float band = texture(macro, vec2((wp.y * 1.0 + wp.x * 0.05 - wp.z * 0.04 + mac.r * 1.5) * 0.13, 0.37)).g;
		vec3 rk = (r1 * 0.34 + r2 * 0.28) * mix(vec3(0.70, 0.66, 0.64), vec3(1.22, 1.12, 1.00), smoothstep(0.3, 0.7, band)) * mix(0.55, 1.25, smoothstep(0.02, 0.30, l1));
		rk = mix(rk, dot(rk, vec3(0.4)) * vec3(3.10, 1.18, 0.55), bio.x * 0.9);
		rk = mix(rk, dot(rk, vec3(0.4)) * vec3(1.20, 1.55, 1.95) + vec3(0.02, 0.05, 0.08), bio.y * 0.85);
		rk = mix(rk, dot(rk, vec3(0.4)) * vec3(0.24, 0.215, 0.215), bio.z * 0.95);
		rk = mix(rk, dot(rk, vec3(0.4)) * vec3(0.50, 0.56, 0.86), bio.w * 0.85);
		float ck = 1.0 - smoothstep(0.80, 0.92, q.y + (a.a - 0.5) * 0.10 + (macf.r - 0.5) * 0.12);
		col = mix(col, rk, ck);
		rough = mix(rough, 0.86, ck);
		ao = mix(ao, mix(0.55, 1.0, smoothstep(0.0, 0.25, l1)), ck);
		nm = mix(nm, vec2(0.5) + (r2.rg - r2.gb) * 1.5 + (vec2(l1) - 0.16) * 0.8, ck * 0.8);
		glow *= 1.0 - ck;
	}

	// Regen: Pfützen in den Senken, darauf Tropfenringe
	float pud = 0.0;
	if (rain_wet > 0.01) {
		float soak = rain_wet * (1.0 - bio.y) * (1.0 - bio.z * 0.6);
		pud = smoothstep(0.50, 0.57, mac2.g * 0.50 + mac.b * 0.25 + macf.r * 0.18 + (0.5 - a.a) * 0.32 + rain_wet * 0.10 - 0.02) * flat_k * soak * (1.0 - bio.x * 0.6) * (1.0 - grass * 0.55);
		col *= mix(1.0, 0.60, soak);
		rough = mix(rough, 0.42, soak * 0.75);
		col = mix(col, col * 0.42, pud);
		rough = mix(rough, 0.03, pud);
		vec2 rn = vec2(0.0);
		for (int i = 0; i < 2; i++) {
			vec2 rp = tp * (1.6 + float(i) * 0.7) + float(i) * 7.3;
			vec2 rc = floor(rp);
			vec2 rf = fract(rp) - 0.5;
			float h0 = fract(sin(dot(rc, vec2(12.9898, 78.233))) * 43758.5453);
			vec2 off = (vec2(h0, fract(h0 * 57.31)) - 0.5) * 0.5;
			float tt = fract(TIME * 0.9 + h0 * 9.0);
			vec2 dd = rf - off;
			float l = length(dd) + 1e-4;
			rn += dd / l * sin((l - tt * 0.42) * 46.0) * smoothstep(0.07, 0.0, abs(l - tt * 0.42)) * (1.0 - tt);
		}
		nm = mix(nm, vec2(0.5) + rn * 0.35 * smoothstep(0.4, 0.8, rain_wet), pud);
		nm = mix(nm, mix(nm, vec2(0.5), 0.3), soak);
		metal *= 1.0 - pud;
	}

	// nasser Saum am Ufer
	float wm = smoothstep(0.475, 0.505, wv + (a.a - 0.5) * 0.05);
	float wet = smoothstep(0.36, 0.47, wv);
	col *= mix(1.0, 0.42, wet * (1.0 - bio.z));
	rough = mix(rough, 0.28, wet * 0.8);

	// ---------------------------------------------------------------- Wasser
	float spec = mix(0.35, 0.6, pud);
	if (wv > 0.44) {
		vec2 w1 = texture(water_n, tp * 0.23 + vec2(TIME * 0.018, TIME * 0.011)).rg - 0.5;
		vec2 w2 = texture(water_n, tp.yx * 0.11 - vec2(TIME * 0.012, -TIME * 0.015)).rg - 0.5;
		vec2 w3 = texture(water_n, tp * 0.71 + vec2(-TIME * 0.03, TIME * 0.022)).rg - 0.5;
		vec2 wn = w1 * 0.50 + w2.yx * 0.26 + w3 * 0.45;
		float depth = max(wv - 0.49, 0.0) * 3.4;
		vec3 trans = exp(-depth * vec3(4.6, 2.5, 2.9));
		float ca = texture(water_n, tp * 0.30 + wn * 0.12 + vec2(TIME * 0.02, 0.0)).b * texture(water_n, tp * 0.26 - wn * 0.1 - vec2(0.0, TIME * 0.017)).b;
		// Grund: Sand und Kies, durch die Wellen verzerrt; Algen färben das tiefere Wasser grünlich
		vec4 kies = lin(textureLod(ground_a, vec3(uv * 0.80 + wn * 0.05, 4.0), 1.0));
		vec3 sandb = lin(textureLod(ground_a, vec3(uv + wn * 0.05, 3.0), 1.0)).rgb;
		vec3 bed = mix(sandb, kies.rgb * 1.15, smoothstep(0.35, 0.60, macf.g * 0.6 + kies.a * 0.5)) * 0.55 * (1.0 + ca * 1.6 * exp(-depth * 1.5));
		vec3 deep = mix(vec3(0.016, 0.044, 0.036), vec3(0.006, 0.020, 0.024), smoothstep(0.5, 1.7, depth)) * mix(0.85, 1.2, mac2.g);
		if (planet_wasser != 0.0) {
			// Klärwerke: anfangs trüb und rostig, am Ende klar bis auf den Grund
			float truebe = max(-planet_wasser, 0.0);
			float klar = max(planet_wasser, 0.0);
			trans = exp(-depth * mix(mix(vec3(4.6, 2.5, 2.9), vec3(6.5, 7.5, 11.0), truebe), vec3(1.9, 0.75, 0.62), klar));
			deep = mix(mix(deep, vec3(0.105, 0.062, 0.022) * mix(0.8, 1.2, mac2.g), truebe * 0.85), vec3(0.010, 0.085, 0.105), klar * 0.85);
		}
		vec3 wc = mix(deep, bed * vec3(0.82, 0.94, 0.80), trans);
		// Schaumsaum aus aufgelösten Blasen
		float roll = 0.5 + 0.5 * sin(TIME * 0.9 + mac2.r * 22.0 + macf.g * 9.0);
		float line = smoothstep(0.0, 0.012, wv - 0.482) * smoothstep(0.034 + roll * 0.016, 0.008, wv - 0.482);
		float bub = texture(water_n, tp * 0.55 + wn * 0.25).b * 0.8 + texture(water_n, tp * 1.3).b * 0.5;
		float foam = line * smoothstep(0.42, 0.95, bub + line * 0.20) * smoothstep(0.42, 0.60, macf.b) * 0.42;
		wc = mix(wc, vec3(0.50, 0.53, 0.50), foam);
		float wr = mix(0.045, 0.6, foam);
		if (land > 0.5) {
			if (bio.y > 0.01) {
				// zugefrorener See: geschlossene, begehbare Eisdecke mit Rissen, Luftblasen und Schneewehen.
				// Nur am Übergang zu wärmeren Gegenden treibt das Eis noch in Schollen
				float zu = smoothstep(0.40, 0.50, bio.y);
				float fl1 = texture(macro, tp / 13.0 + 0.2).r;
				float floe = smoothstep(0.010, 0.030, abs(fl1 - 0.5)) * smoothstep(0.010, 0.026, abs(texture(macro, tp / 9.0 - 0.4).g - 0.5));
				float eis = max(floe, zu);
				float tief = smoothstep(0.30, 0.72, mac.g * 0.6 + macf.r * 0.4);
				vec3 ic = mix(vec3(0.055, 0.185, 0.245), vec3(0.23, 0.44, 0.54), tief);
				// Risse: feine helle Linien in zwei Größen
				float r1 = abs(texture(macro, tp / 11.0 + 0.3).r + (texture(macro, tp / 2.3).g - 0.5) * 0.05 - 0.5);
				float r2 = abs(texture(macro, tp / 4.7 - 0.2).g + (texture(macro, tp / 1.1).r - 0.5) * 0.06 - 0.5);
				float riss = smoothstep(0.011, 0.002, r1) + smoothstep(0.008, 0.001, r2) * 0.45;
				ic += vec3(0.42, 0.52, 0.56) * riss * 0.55;
				ic += vec3(0.20, 0.26, 0.28) * smoothstep(0.74, 0.86, texture(water_n, tp * 1.7).b) * 0.35;
				// Schnee verweht: am Ufer mehr, draußen in Streifen
				float weh = smoothstep(0.50, 0.70, texture(macro, vec2(tp.x * 0.022 + tp.y * 0.007, tp.y * 0.075)).r * 0.65 + mac2.b * 0.35 + smoothstep(0.80, 0.50, wv) * 0.22);
				ic = mix(ic, vec3(0.70, 0.76, 0.83) * (0.86 + 0.28 * a.a), weh * 0.88);
				wc = mix(wc, ic, eis * smoothstep(0.02, 0.2, bio.y));
				wr = mix(wr, mix(0.10, 0.62, weh), eis * smoothstep(0.02, 0.2, bio.y));
				wn = mix(wn, (texture(water_n, tp * 0.35).rg - 0.5) * 0.10, eis);
			}
			if (bio.z > 0.01) {
				// Lava: erstarrte Platten treiben auf der Glut
				vec2 lp = tp + vec2(TIME * 0.05, TIME * 0.03) + (texture(macro, tp / 17.0 + TIME * 0.004).rg - 0.5) * 5.0;
				float p1 = abs(textureLod(macro, lp / 26.0, 3.2).r + (textureLod(macro, lp / 5.0, 2.5).r - 0.5) * 0.05 - 0.5);
				float p2 = abs(textureLod(macro, lp / 12.0 + 0.4, 3.2).g + (textureLod(macro, lp / 4.0, 2.5).b - 0.5) * 0.06 - 0.5);
				float seam = max(smoothstep(0.085, 0.0, p1), smoothstep(0.070, 0.0, p2) * 0.85);
				float heat = clamp(seam + smoothstep(0.58, 0.74, textureLod(macro, lp / 46.0, 3.5).b) * 0.6 + smoothstep(0.55, 0.49, wv) * 0.5, 0.0, 1.0);
				wc = mix(wc, mix(vec3(0.016, 0.012, 0.012), vec3(0.25, 0.03, 0.0), heat), bio.z);
				emit += mix(vec3(0.70, 0.04, 0.0), vec3(2.2, 0.46, 0.03), heat * heat) * heat * bio.z * wm;
				wr = mix(wr, 0.8, bio.z);
				wn *= 1.0 - bio.z;
			}
		}
		col = mix(col, wc, wm);
		rough = mix(rough, wr, wm);
		float fernw = distance(wp, CAMERA_POSITION_WORLD);
		float ruhe = mix(1.0, 0.16, smoothstep(2.0, 26.0, fernw));               // in der Ferne glätten sich die Wellen im Mittel
		nm = mix(nm, vec2(0.5) + wn * mix(0.09, 0.20, smoothstep(0.0, 0.8, depth)) * ruhe, wm);
		rough = mix(rough, max(rough, 0.16), wm * smoothstep(10.0, 60.0, fernw));
		ao = mix(ao, 1.0, wm);
		spec = mix(spec, mix(0.32, 0.6, max(bio.y, bio.z)), wm);
		metal *= 1.0 - wm;
	}

	// ungültige Werte abfangen: Ein einziger solcher Bildpunkt würde im Leuchteffekt zum hellen Ball
	if (!(dot(nm, nm) < 100.0)) nm = vec2(0.5);
	if (!(dot(col, vec3(1.0)) < 1000.0)) col = vec3(0.05);
	if (!(dot(emit, vec3(1.0)) < 10000.0)) emit = vec3(0.0);
	rough = clamp(rough, 0.02, 1.0);
	// Nebel des Krieges: unerforschte Chunks dunkel
	vec2 fwarp = (texture(macro, tp / 70.0).rg - 0.5) * 14.0;
	vec2 rand = abs(tp - win_c);
	float fv = smoothstep(0.25, 0.75, texture(fog_tex, (tp + fwarp) / WIN).r * step(max(rand.x, rand.y), win_r));

	ALBEDO = OUT(mix(vec3(0.03, 0.035, 0.05), col, fv));
	ROUGHNESS = rough;
	SPECULAR = mix(spec, 0.5, max(vm * ot, wet));
	METALLIC = metal * fv;
	EMISSION = OUT((emit * (1.0 + 0.9 * night) + o_vein * glow + mix(a.rgb, vec3(0.05, 0.06, 0.08), 0.12) * ot * night * 0.16) * fv);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = vec3(nm, 1.0);
	NORMAL_MAP_DEPTH = mix(1.15, 1.0, wm);
}
