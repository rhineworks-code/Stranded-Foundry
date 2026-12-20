shader_type canvas_item;
// Gelände: Gras, Erde, Sand, Wasser und Erze aus einer Datenkarte.

uniform sampler2D map_tex : filter_nearest;          // r = Erztyp, g = Menge, b = Variante
uniform sampler2D water_mask : filter_linear;        // r = Wasser (weich interpoliert)
uniform sampler2D grass_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_b : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear;
uniform sampler2D ore_atlas : filter_linear_mipmap;
uniform vec2 map_size = vec2(256.0, 256.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 tp = UV * map_size;            // Kachelkoordinaten
	vec2 tuv = tp / 8.0;                // Texturen wiederholen sich alle 8 Kacheln
	vec3 mac = texture(macro, tp / 96.0).rgb;
	vec3 mac2 = texture(macro, tp / 31.0 + vec2(0.37, 0.71)).rgb;

	// Gras-Mischung gegen Kachelwiederholung
	vec3 ga = texture(grass_a, tuv).rgb;
	vec3 ga2 = texture(grass_a, tuv * 0.61 + vec2(0.31, 0.17)).rgb;
	ga = mix(ga, ga2, smoothstep(0.3, 0.7, mac2.b));
	vec3 gb = texture(grass_b, tuv * 0.9 + vec2(0.5)).rgb;
	vec3 col = mix(ga, gb, smoothstep(0.42, 0.68, mac.r));
	vec3 dirt = texture(dirt_tex, tuv * 0.8).rgb;
	col = mix(col, dirt, smoothstep(0.66, 0.78, mac.g) * 0.9);
	col *= 0.9 + 0.2 * mac2.r;

	// Erzfelder: Boden darunter dunkler/erdiger
	vec4 mp = texture(map_tex, UV);
	float ore = floor(mp.r * 255.0 + 0.5);
	vec2 nuv = UV;
	// weicher Erz-Untergrund über Nachbarn
	float ore_soft = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec4 n = texture(map_tex, (floor(tp) + vec2(float(i), float(j)) + 0.5) / map_size);
			ore_soft += step(0.5, n.r * 255.0) * (i == 0 && j == 0 ? 2.0 : 0.6);
		}
	}
	ore_soft = clamp(ore_soft / 4.0, 0.0, 1.0);
	col = mix(col, dirt * 0.75, ore_soft * 0.55 * (0.7 + 0.3 * mac2.g));

	// Wasser & Ufer
	float w = texture(water_mask, UV).r;
	float nz = (texture(macro, tp / 5.0).g - 0.5) * 0.22 + (mac2.b - 0.5) * 0.12;
	float wv = w + nz;
	vec3 sand = texture(sand_tex, tuv).rgb;
	col = mix(col, sand, smoothstep(0.26, 0.38, wv));
	float depth = smoothstep(0.5, 1.05, wv);
	vec3 deep = vec3(0.05, 0.13, 0.20);
	vec3 shallow = vec3(0.13, 0.30, 0.34);
	vec3 wc = mix(shallow, deep, depth);
	float c1 = texture(water_tex, tuv * 0.5 + vec2(TIME * 0.012, TIME * 0.007)).r;
	float c2 = texture(water_tex, tuv * 0.37 - vec2(TIME * 0.009, -TIME * 0.011)).r;
	wc += vec3(0.25, 0.35, 0.38) * pow(c1 * c2, 1.5) * 0.9;
	float wm = smoothstep(0.47, 0.51, wv);
	// nasser Sand
	col = mix(col, col * 0.7, smoothstep(0.40, 0.47, wv) * (1.0 - wm));
	col = mix(col, wc, wm);
	// Schaum am Ufer
	float foam = smoothstep(0.46, 0.5, wv) * (1.0 - smoothstep(0.5, 0.56, wv));
	float fw = 0.6 + 0.4 * sin(TIME * 1.5 + tp.x * 0.7 + tp.y * 0.5);
	col += vec3(0.5, 0.55, 0.55) * foam * fw * 0.5;

	// Erzbrocken: zwei versetzte Lagen gegen Rastereffekt
	if (ore > 0.5 && wm < 0.5) {
		for (int layer = 0; layer < 2; layer++) {
			vec2 q = tp + (layer == 1 ? vec2(0.5, 0.5) : vec2(0.0));
			vec2 id = floor(q);
			// Erzart der Zelle: Kachel unter der Zellmitte (Lage 1 nimmt die aktuelle Kachel)
			vec4 cm = layer == 0 ? mp : texture(map_tex, (floor(tp) + 0.5) / map_size);
			float cell_ore = floor(cm.r * 255.0 + 0.5);
			if (cell_ore < 0.5 || cell_ore > 4.5) continue;
			vec2 cell = fract(q);
			float h = hash(id + float(layer) * 31.7);
			float h2 = hash(id + 17.3 + float(layer) * 5.1);
			if (h > 0.5) cell.x = 1.0 - cell.x;
			if (h2 > 0.5) cell.y = 1.0 - cell.y;
			if (fract(h * 7.0) > 0.5) cell = cell.yx;
			float v = clamp(floor(cm.g * 4.0 - float(layer) * 0.8), 0.0, 3.0);
			vec2 auv = (vec2(v, cell_ore - 1.0) + cell) / 4.0;
			vec4 o = textureGrad(ore_atlas, auv, dFdx(tp) / 4.0, dFdy(tp) / 4.0);
			col = mix(col, o.rgb, o.a);
		}
	}
	// leichte Vignette pro Kartenrand
	COLOR = vec4(col, 1.0);
}
