shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Außenhaut der AURORA: alles sitzt in EINER durchgehenden Fläche (kein aufgesetztes Teil).
// Verglasung, Ladebuchttore, Ruder, Hitzeschutz und Beschriftung entstehen aus der Rumpfposition.

uniform sampler2D tiles : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tiles_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lettering : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D badge : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float gutted = 0.0;        // Intro: Haut im hinteren Rumpf aufgerissen, Spanten liegen frei
uniform float wing_bend : hint_range(0.0, 1.0) = 0.0;

varying vec3 P;
varying vec3 NO;
varying vec2 EDGE;

void vertex() {
	P = VERTEX;
	NO = NORMAL;
	EDGE = COLOR.rg * 0.25;             // Abstand zu Flügel- und Leitwerksvorderkante
	// beschädigter Flügel (+Z) hängt durch, bleibt aber mit dem Rumpf verbunden
	float q = max(VERTEX.z - 0.5, 0.0);
	VERTEX.y -= wing_bend * (0.16 * q + 0.10 * q * q);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = i.xy + i.z * 37.0;
	vec2 b = a + 37.0;
	float n0 = mix(mix(hash(a), hash(a + vec2(1, 0)), f.x), mix(hash(a + vec2(0, 1)), hash(a + vec2(1, 1)), f.x), f.y);
	float n1 = mix(mix(hash(b), hash(b + vec2(1, 0)), f.x), mix(hash(b + vec2(0, 1)), hash(b + vec2(1, 1)), f.x), f.y);
	return mix(n0, n1, f.z);
}

float smax(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return max(a, b) + h * h * k * 0.25;
}

// Umriss der Cockpitverglasung (negativ = innen): umlaufendes Visier, läuft seitlich spitz nach hinten
float visor(vec3 p) {
	float low = (0.215 + 0.17 * (p.x - 1.35) - p.y) * 0.986;
	float back = (0.905 + 1.15 * p.y - p.x) * 0.656;
	return max(smax(low, back, 0.07), 0.9 - p.x);
}

// einzelne Scheiben: Visier minus schlanke Pfosten
float panes(vec3 p, float v) {
	float z = abs(p.z);
	float post = abs(z) - 0.0065;                                      // Mittelpfosten
	post = min(post, abs(z - 0.165 - 0.20 * (1.95 - p.x)) - 0.0075);   // Frontscheibe / Eckscheibe
	post = min(post, abs(p.x - 0.62 * p.y - 1.335 + 0.0) * 0.85 - 0.0075 + 10.0 * step(z, 0.2)); // Seitenscheibe
	return smax(v + 0.016, -post, 0.016);
}

float seg(float d, float w) { return smoothstep(w, w * 0.25, abs(d)); }
float band(float x, float a, float b) { return step(a, x) * step(x, b); }

// Tiefe der Fugen und Kanten (0 = Außenhaut, negativ = vertieft)
float relief(vec3 p, vec3 n) {
	float z = abs(p.z);
	float g = 0.0;
	float up = step(0.12, n.y);
	float hull = step(z, 0.47);
	float bay = band(p.x, -1.18, 0.98) * hull * step(0.02, p.y);
	// Ladebuchttore: Mittelfuge, Scharnierlinie, Querfugen
	g = max(g, seg(p.z, 0.006) * bay);
	float hinge = p.y - 0.262;
	g = max(g, seg(hinge, 0.005) * bay);
	float bx = (p.x + 1.18) / 0.54;
	float rb = abs(fract(bx + 0.5) - 0.5) * 0.54;
	g = max(g, seg(rb, 0.0055) * step(0.262, p.y) * band(p.x, -1.19, 0.99) * hull);
	// Einstiegsluke links und rechts
	vec2 hc = abs(vec2(p.x - 1.24, p.y - 0.0)) - vec2(0.075, 0.10);
	float hatch = length(max(hc + 0.035, 0.0)) + min(max(hc.x, hc.y) + 0.035, 0.0) - 0.035;
	float side = step(0.6, abs(n.z)) * hull;
	g = max(g, seg(hatch, 0.005) * side);
	// Rumpfstoß hinter dem Cockpit und vor dem Heck
	g = max(g, seg(p.x - 1.045, 0.0045) * step(z, 0.62) * step(-0.18, p.y) * step(p.y, 0.6) * 0.7);
	// Ruderspalte der Flügel
	float wing = step(0.56, z) * step(z, 1.36) * step(p.y, 0.0);
	g = max(g, seg(p.x + 1.88, 0.007) * wing);
	g = max(g, max(seg(z - 0.56, 0.006), max(seg(z - 0.95, 0.006), seg(z - 1.36, 0.006))) * step(p.x, -1.88) * step(p.y, 0.05) * step(0.5, z));
	// Seitenruder
	float fin = step(z, 0.09) * step(0.62, p.y);
	float rx = p.x + 2.21 + 0.24 * (p.y - 0.62);
	g = max(g, seg(rx, 0.006) * fin * step(p.y, 1.46));
	g = max(g, max(seg(p.y - 0.64, 0.005), max(seg(p.y - 1.05, 0.005), seg(p.y - 1.46, 0.005))) * step(rx, 0.0) * fin);
	// Lagedüsen an der Nase
	for (int k = 0; k < 3; k++) {
		vec2 c = vec2(2.10 + float(k) * 0.062, 0.060 - float(k) * 0.012);
		g = max(g, smoothstep(0.019, 0.014, length(p.xy - c)) * step(0.4, abs(n.z)) * 1.6);
	}
	return -g;
}

float full_height(vec3 p, vec3 n) {
	float v = visor(p);
	float gl = panes(p, v);
	float h = relief(p, n) * 0.0045;
	h -= smoothstep(0.004, -0.006, gl) * 0.006;       // Scheiben liegen minimal tiefer als der Rahmen
	return h;
}

void fragment() {
	vec3 n = normalize(NO);
	float tear = 0.0;
	if (gutted > 0.5) {
		float r1 = noise(P * vec3(1.5, 2.4, 2.4) + 4.0) * 0.62 + noise(P * 5.0) * 0.28 + noise(P * 14.0) * 0.10;
		float zone = smoothstep(1.25, 0.3, P.x) * smoothstep(0.62, 0.50, abs(P.z)) * smoothstep(0.75, 0.55, P.y);
		tear = r1 - mix(1.2, 0.47, zone);
		if (tear > 0.0) discard;
	}
	vec3 ap = abs(P);
	float z = ap.z;
	float px = max(length(fwidth(P)), 0.0004);         // Pixelgröße auf der Haut
	// ------------------------------------------------ Lack
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	float ts = 1.35;
	vec3 tx = texture(tiles, P.zy * ts).rgb * w.x + texture(tiles, P.xz * ts).rgb * w.y + texture(tiles, P.xy * ts).rgb * w.z;
	tx = HINTED(tx);
	float tl = dot(tx, vec3(0.333));
	float cloud = noise(P * 2.3) * 0.6 + noise(P * 7.0) * 0.4;
	vec3 white = vec3(0.83, 0.835, 0.83) * mix(0.93, 1.03, cloud) * mix(1.0, tl * 1.12, 0.45);
	vec3 col = white;
	float rough = mix(0.34, 0.5, cloud);
	float metal = 0.0;
	float coat = 0.5;

	// ------------------------------------------------ Hitzeschutz: Bauch, Nasenkappe, Vorderkanten
	float nose = smoothstep(1.7, 2.7, P.x);
	float thr = mix(-0.30, 0.62, nose * nose);
	float t = n.y - thr;
	float aw = max(fwidth(t), 0.002);
	float black = smoothstep(aw, -aw, t);
	float chine = -0.222 + 0.072 * smoothstep(0.98, 0.55, P.x) - 0.10 * smoothstep(0.50, 0.16, P.x);
	black = max(black, smoothstep(px, -px, P.y - chine) * step(0.15, P.x) * step(P.x, 1.75));
	black *= 1.0 - smoothstep(0.55, 0.62, P.y);
	float ew = max(fwidth(EDGE.x), 0.0015);
	float fw = max(fwidth(EDGE.y), 0.0015);
	black = max(black, smoothstep(0.042 + ew, 0.042 - ew, EDGE.x));
	black = max(black, smoothstep(0.034 + fw, 0.034 - fw, EDGE.y));
	black = max(black, smoothstep(-0.72, -0.80, n.x) * step(P.x, -2.4) * step(P.y, 0.56) * step(z, 0.47));      // Triebwerkswand
	vec2 tc = (w.y > 0.5 ? P.xz : (w.z > 0.5 ? P.xy : P.zy)) * 15.0;
	vec2 tf = abs(fract(tc) - 0.5);
	float gap = smoothstep(0.5 - 0.035 - px * 12.0, 0.5, max(tf.x, tf.y)) * clamp(1.4 - px * 60.0, 0.0, 1.0);
	float tv = hash(floor(tc));
	vec3 tps = mix(vec3(0.020, 0.021, 0.024), vec3(0.045, 0.045, 0.05), tv) * (1.0 - gap * 0.7);
	col = mix(col, tps, black);
	rough = mix(rough, 0.55 + tv * 0.15, black);
	coat = mix(coat, 0.15, black);

	// ------------------------------------------------ goldene Linie, die im Visier beginnt und nach hinten ausläuft
	float gy = P.y - (0.168 - 0.012 * (0.95 - P.x));
	float gw = mix(0.0022, 0.011, smoothstep(-1.9, 0.95, P.x));
	float gl_line = smoothstep(gw + px * 0.6, gw - px * 0.6, abs(gy)) * step(P.x, 0.975) * step(-1.9, P.x) * step(0.3, abs(n.z)) * step(z, 0.6);
	float ring = smoothstep(0.011 + px * 0.6, 0.011 - px * 0.6, abs(P.x + 1.93 - 0.35 * (P.y - 0.33))) * step(0.27, P.y) * step(P.y, 0.62) * step(0.10, z) * step(z, 0.45);
	float cap = smoothstep(1.505, 1.51, P.y) * (1.0 - smoothstep(1.525, 1.53, P.y));
	float goldm = max(gl_line, max(ring, cap)) * (1.0 - black);

	// ------------------------------------------------ Beschriftung
	if (abs(n.z) > 0.45 && z < 0.62) {
		float s = sign(P.z);
		vec2 uv = vec2(0.5 + s * (P.x - 0.12) / 1.36, 0.5 - (P.y - 0.02) / 0.34);
		vec4 tx2 = texture(lettering, uv);
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			float a2 = tx2.a * (1.0 - black);
			goldm = max(goldm, a2 * step(uv.y, 0.82));
			col = mix(col, vec3(0.08, 0.08, 0.09), a2 * step(0.82, uv.y));
		}
	}
	if (n.y > 0.5 && z > 0.5 && z < 1.4 && P.y < 0.2) {
		if (P.z < 0.0) {
			vec2 uv = vec2(0.5 - (P.z + 0.96) / 0.52, 0.5 + (P.x + 1.33) / 0.52);
			uv = vec2(0.5 + (P.z + 0.96) / 0.52, 0.5 - (P.x + 1.33) / 0.52);
			if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
				vec4 b = texture(badge, uv);
				b.rgb = HINTED(b.rgb);
				col = mix(col, b.rgb, b.a);
				goldm *= 1.0 - b.a;
			}
		} else {
			vec2 uv = vec2(0.594 + (P.z - 0.93) / 0.92, 0.568 - (P.x + 1.42) / 0.245);
			if (uv.x > 0.235 && uv.x < 0.95 && uv.y > 0.33 && uv.y < 0.80)
				col = mix(col, vec3(0.05, 0.055, 0.07), texture(lettering, uv).a);
		}
	}
	col = mix(col, vec3(1.0, 0.70, 0.30), goldm);
	metal = mix(metal, 1.0, goldm);
	rough = mix(rough, 0.24, goldm);

	// ------------------------------------------------ Fugen
	float rel = -relief(P, n);
	col *= 1.0 - 0.78 * clamp(rel, 0.0, 1.0);
	metal *= 1.0 - clamp(rel, 0.0, 1.0);

	// ------------------------------------------------ Verglasung
	float v = visor(P);
	float gl = panes(P, v);
	float surround = smoothstep(px * 0.7, -px * 0.7, v - 0.020);
	float glass = smoothstep(px * 0.7, -px * 0.7, gl);
	vec3 frame = vec3(0.028, 0.029, 0.032);
	col = mix(col, frame, surround);
	rough = mix(rough, 0.42, surround);
	metal = mix(metal, 0.0, surround);
	float trim = smoothstep(px * 0.7, -px * 0.7, abs(v - 0.0235) - 0.0035);
	col = mix(col, vec3(1.0, 0.70, 0.30), trim);
	metal = mix(metal, 1.0, trim);
	rough = mix(rough, 0.24, trim);
	col = mix(col, vec3(0.006, 0.010, 0.016), glass);
	rough = mix(rough, 0.03, glass);
	coat = mix(coat, 1.0, glass);
	SPECULAR = mix(0.5, 0.95, glass);
	// Blick ins Cockpit: warmes Instrumentenlicht am unteren Rand, nach oben dunkel
	vec3 vo = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - P);
	vec3 ip = P - vo * (0.16 / max(dot(vo, n), 0.25));
	float dash = smoothstep(0.24, 0.12, ip.y) * smoothstep(1.0, 1.2, ip.x);
	float dots = step(0.72, hash(floor(ip.xz * 70.0) + floor(ip.y * 70.0))) ;
	vec3 inner = vec3(1.0, 0.55, 0.22) * dash * (0.10 + 0.22 * dots) + vec3(0.10, 0.45, 0.9) * dash * step(0.9, hash(floor(ip.xz * 45.0) + 7.0)) * 0.8;
	vec3 glowc = inner * glass * (1.0 - damage) * 0.55;

	// Positionslichter in den Flügelspitzen
	float nav = smoothstep(0.05, 0.02, length(vec3(P.x + 2.02, (P.y - 0.19) * 0.8, z - 1.79)));
	vec3 nc = P.z > 0.0 ? vec3(0.15, 1.0, 0.35) : vec3(1.0, 0.12, 0.08);
	col = mix(col, nc, nav);
	glowc += nc * nav * 3.0;

	// ------------------------------------------------ Schaden: Ruß, abgeplatzte Kacheln
	if (damage > 0.001) {
		// Ruß zieht in Strähnen nach hinten, darunter fehlen vereinzelt kleine Kacheln
		vec3 q = P * vec3(1.1, 3.4, 3.4);
		float so = noise(q) * 0.5 + noise(q * 2.7 + 5.0) * 0.27 + noise(P * vec3(9.0, 21.0, 21.0)) * 0.15 + noise(P * 55.0) * 0.08;
		float soot = smoothstep(0.80 - damage * 0.50, 1.12 - damage * 0.50, so);
		float patchy = noise(P * vec3(2.1, 5.0, 5.0) + 31.0);
		vec2 tc2 = tc * 3.6;
		vec2 id = floor(tc2);
		float cell = hash(id + 3.7);
		vec2 f2 = abs(fract(tc2) - 0.5);
		// Kacheln fehlen in zusammenhängenden Feldern mit ausgefransten Rändern, nicht gleichmäßig gestreut
		float chip = noise(P * 60.0) * 0.5 + noise(P * 130.0) * 0.25;
		float lost = smoothstep(0.03, 0.10, patchy + (cell - 0.5) * 0.10 + (chip - 0.37) * 0.24 - (1.0 - damage * 0.36)) * smoothstep(0.05, 0.4, soot) * (1.0 - surround);
		lost *= 0.55 + 0.45 * smoothstep(0.5, 0.42, max(f2.x, f2.y));
		vec3 grime = mix(vec3(0.16, 0.13, 0.10), vec3(0.022, 0.020, 0.019), smoothstep(0.15, 0.8, soot));
		col = mix(col, grime, soot * 0.93);
		col = mix(col, vec3(0.075, 0.062, 0.045) * (0.5 + hash(id + 9.1)), lost);
		col *= 1.0 - 0.25 * damage;
		rough = mix(rough, 0.95, max(soot * 0.9, lost));
		metal *= 1.0 - max(soot, lost);
		coat *= 1.0 - max(soot, lost);
		SPECULAR *= 1.0 - 0.6 * soot;
	}
	col *= 1.0 - 0.85 * smoothstep(-0.05, 0.0, tear) * step(0.5, gutted);
	ALBEDO = OUT(col);
	EMISSION = OUT(glowc);
	ROUGHNESS = rough;
	METALLIC = metal;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.12;

	// ------------------------------------------------ Relief der Fugen und Rahmenkanten
	float e = max(0.0025, px * 0.8);
	float h0 = full_height(P, n);
	vec3 gr = vec3(full_height(P + vec3(e, 0, 0), n), full_height(P + vec3(0, e, 0), n), full_height(P + vec3(0, 0, e), n)) - h0;
	gr /= e;
	gr -= n * dot(gr, n);
	vec3 no = normalize(n - gr * 0.45);
	// feine Kachelstruktur des Lacks
	vec3 tn = texture(tiles_n, (w.y > 0.5 ? P.xz : (w.z > 0.5 ? P.xy : P.zy)) * ts).rgb * 2.0 - 1.0;
	vec3 tv3 = w.y > 0.5 ? vec3(tn.x, 0.0, tn.y) : (w.z > 0.5 ? vec3(tn.x, tn.y, 0.0) : vec3(0.0, tn.y, tn.x));
	no = normalize(no + tv3 * 0.12 * (1.0 - surround));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(no, 0.0)).xyz);
}
