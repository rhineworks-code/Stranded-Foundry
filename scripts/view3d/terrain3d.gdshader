shader_type spatial;
// Gelände in 3D: Gras (saftig/trocken), Erde, Sand, Geröll, Wasser, Erzfelder, Nebel des Krieges.
// ground_tex: r = trockenes Gras, g = Erde, b = Sand, a = Geröll (je Kachel, weich gefiltert).

uniform sampler2D map_tex : filter_nearest;
uniform sampler2D water_mask : filter_linear;
uniform sampler2D ground_tex : filter_linear;
uniform sampler2D fog_tex : filter_linear;
uniform sampler2D grass_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_b : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_a_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_b_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear;
uniform sampler2D ore_atlas : source_color, filter_linear_mipmap;
uniform vec2 map_size = vec2(768.0, 768.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 tp = UV * map_size;
	vec2 tuv = tp / 8.0;
	vec3 mac = texture(macro, tp / 96.0).rgb;
	vec3 mac2 = texture(macro, tp / 31.0 + vec2(0.37, 0.71)).rgb;
	vec3 macf = texture(macro, tp / 7.0 + vec2(0.13, 0.57)).rgb;

	// Bodenanteile mit verzerrten, organischen Rändern
	vec2 warp = (mac2.rg - 0.5) * 2.2 + (macf.gb - 0.5) * 0.8;
	vec4 g = texture(ground_tex, (tp + warp) / map_size);
	float edge = (macf.r - 0.5) * 0.35;
	float w_dry = smoothstep(0.3, 0.7, g.r + edge);
	float w_dirt = smoothstep(0.3, 0.7, g.g + edge);
	float w_sand = smoothstep(0.3, 0.7, g.b + edge);
	float w_grav = smoothstep(0.28, 0.62, g.a + edge * 1.3);

	vec3 ga = texture(grass_a, tuv).rgb;
	vec3 ga2 = texture(grass_a, tuv * 0.61 + vec2(0.31, 0.17)).rgb;
	ga = mix(ga, ga2, smoothstep(0.3, 0.7, mac2.b));
	vec3 gb = texture(grass_b, tuv * 0.9 + vec2(0.5)).rgb;
	vec3 dirt = texture(dirt_tex, tuv * 0.8).rgb;
	vec3 sand = texture(sand_tex, tuv).rgb;
	vec3 grav = texture(gravel_tex, tuv * 0.9).rgb;
	vec3 n_ga = texture(grass_a_n, tuv).rgb;
	vec3 n_gb = texture(grass_b_n, tuv * 0.9 + vec2(0.5)).rgb;
	vec3 n_d = texture(dirt_n, tuv * 0.8).rgb;
	vec3 n_s = texture(sand_n, tuv).rgb;
	vec3 n_g = texture(gravel_n, tuv * 0.9).rgb;

	// saftiges Gras leicht variiert, trockenes Gras zusätzlich in Flecken
	float dry = max(w_dry, smoothstep(0.5, 0.7, mac.r) * 0.6);
	vec3 col = mix(ga, gb, dry);
	vec3 nm = mix(n_ga, n_gb, dry);
	col = mix(col, dirt, w_dirt);
	nm = mix(nm, n_d, w_dirt);
	col = mix(col, sand, w_sand);
	nm = mix(nm, n_s, w_sand);
	col = mix(col, grav, w_grav);
	nm = mix(nm, n_g, w_grav);
	col *= 0.9 + 0.2 * mac2.r;
	// natürlichere Grüntöne: weniger Neon, etwas olivfarben
	float grassy = (1.0 - w_dirt) * (1.0 - w_sand) * (1.0 - w_grav);
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, mix(vec3(lum), col, 0.72) * vec3(0.98, 0.95, 0.82), grassy);

	// Erzfelder: mineralische Verfärbung + Brocken-Atlas (3D-Brocken stehen darauf)
	vec4 mp = texture(map_tex, UV);
	float ore = floor(mp.r * 255.0 + 0.5);
	// weiche (bilineare) Erz-Maske mit verzerrtem Rand
	vec2 op = tp + warp * 0.6 - 0.5;
	vec2 of = fract(op);
	vec2 ob = floor(op);
	float ore_soft = 0.0;
	vec3 stain = vec3(0.0);
	for (int i = 0; i <= 1; i++) {
		for (int j = 0; j <= 1; j++) {
			vec4 n = texture(map_tex, (ob + vec2(float(i), float(j)) + 0.5) / map_size);
			float k = floor(n.r * 255.0 + 0.5);
			float wgt = (i == 0 ? 1.0 - of.x : of.x) * (j == 0 ? 1.0 - of.y : of.y);
			if (k > 0.5) {
				ore_soft += wgt;
				vec3 sc = k < 1.5 ? vec3(0.42, 0.3, 0.24) : (k < 2.5 ? vec3(0.55, 0.36, 0.24) : (k < 3.5 ? vec3(0.12, 0.11, 0.1) : vec3(0.62, 0.56, 0.46)));
				if (k > 4.5) sc = k < 5.5 ? vec3(0.08, 0.07, 0.09) : (k < 6.5 ? vec3(0.32, 0.42, 0.18) : vec3(0.38, 0.24, 0.48));
				stain += sc * wgt;
			}
		}
	}
	float omask = 0.0;
	if (ore_soft > 0.0) {
		stain /= ore_soft;
		omask = smoothstep(0.3, 0.65, ore_soft + (macf.b - 0.5) * 0.45);
		col = mix(col, col * 0.45 + stain * 0.7, omask * 0.75);
	}

	float wmask = texture(water_mask, UV).r;
	float nz = (texture(macro, tp / 5.0).g - 0.5) * 0.22 + (mac2.b - 0.5) * 0.12;
	float wv = wmask + nz;
	col = mix(col, sand, smoothstep(0.26, 0.38, wv));
	nm = mix(nm, n_s, smoothstep(0.26, 0.38, wv));
	float wm = smoothstep(0.47, 0.51, wv);
	col = mix(col, col * 0.65, smoothstep(0.40, 0.47, wv) * (1.0 - wm));

	if (ore > 0.5 && ore < 4.5 && wm < 0.5) {
		vec2 cell = fract(tp);
		vec2 id = floor(tp);
		float h = hash(id);
		if (h > 0.5) cell.x = 1.0 - cell.x;
		if (hash(id + 17.3) > 0.5) cell.y = 1.0 - cell.y;
		float v = clamp(floor(mp.g * 4.0), 0.0, 3.0);
		vec2 auv = (vec2(v, ore - 1.0) + cell) / 4.0;
		vec4 o = textureGrad(ore_atlas, auv, dFdx(tp) / 4.0, dFdy(tp) / 4.0);
		col = mix(col, o.rgb * 0.85, o.a * 0.4 * omask);
	}

	// Wasser
	float depth = smoothstep(0.5, 1.05, wv);
	vec3 wc = mix(vec3(0.07, 0.2, 0.24), vec3(0.02, 0.07, 0.12), depth);
	float c1 = texture(water_tex, tuv * 0.5 + vec2(TIME * 0.012, TIME * 0.007)).r;
	float c2 = texture(water_tex, tuv * 0.37 - vec2(TIME * 0.009, -TIME * 0.011)).r;
	wc += vec3(0.12, 0.18, 0.2) * pow(c1 * c2, 1.5);
	float foam = smoothstep(0.46, 0.5, wv) * (1.0 - smoothstep(0.5, 0.56, wv));
	float fw = 0.6 + 0.4 * sin(TIME * 1.5 + tp.x * 0.7 + tp.y * 0.5);
	vec3 albedo = mix(col, wc, wm) + vec3(0.5) * foam * fw * 0.4;

	// Nebel des Krieges: unerforschte Chunks dunkel
	vec2 fwarp = (texture(macro, tp / 70.0).rg - 0.5) * 14.0;
	float fv = smoothstep(0.25, 0.75, texture(fog_tex, (tp + fwarp) / map_size).r);
	albedo = mix(vec3(0.03, 0.035, 0.05), albedo, fv);

	ALBEDO = albedo;
	ROUGHNESS = mix(0.95, 0.06, wm);
	SPECULAR = mix(0.3, 0.7, wm);
	METALLIC = 0.0;
	NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), wm);
	NORMAL_MAP_DEPTH = 1.0;
	vec2 gw = vec2(c1 - c2, c2 - c1 * 0.5) * 0.6 * wm;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(gw.x, 0.0, gw.y, 0.0)).xyz);
}
