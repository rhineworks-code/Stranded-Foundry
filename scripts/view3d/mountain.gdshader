shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Fels der Gebirge: Außenhaut, Höhlenwände und (kind 2) die Schnittfläche beim Blick von oben in eine Höhle.
// Alles aus denselben Bodenschichten wie das Gelände, von drei Seiten projiziert.
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D fog_tex : filter_linear, repeat_enable;
uniform sampler2D bio_tex : filter_linear, repeat_enable;     // Anteile Wüste, Eis, Vulkan, Pilzwald
uniform float land = 0.0;
uniform vec2 win_c = vec2(384.0);
uniform float win_r = 376.0;
uniform int kind = 0;             // 0 außen, 1 Höhle, 2 Schnittfläche, 3 Fernansicht, 4 Tropfsteine
uniform float cut = 1000.0;       // alles darüber ist ausgeblendet
uniform float show_caves = 0.0;   // Schnittfläche gibt Höhlen frei
uniform float near_r = 70.0;
uniform float cut_rel = 0.0;      // 1: Schnitthöhe zählt ab dem Boden am Bergfuß (UV2.y)
uniform float lift = 1.0;         // höhere Berge: Wiesen- und Schneegrenze entsprechend höher
varying float gnd;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	gnd = UV2.y;
	if (kind == 2) VERTEX.y = cut + gnd * cut_rel;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 lin(vec4 c) { return vec4(cs_lin(c.rgb), c.a); }

void fragment() {
	if (kind == 2) {
		if (cut > 50.0 || UV.x < cut + gnd * cut_rel || (show_caves > 0.5 && UV2.x > cut)) discard;
	} else if (wp.y > cut + (kind == 0 ? gnd * cut_rel : 0.0)) {
		discard;
	}
	float fogv = 1.0;
	if (kind == 3) {
		vec2 rand = abs(wp.xz - win_c);
		fogv = texture(fog_tex, wp.xz / 768.0).r * step(max(rand.x, rand.y), win_r);
		if (fogv > 0.55 && distance(wp.xz, CAMERA_POSITION_WORLD.xz) < near_r) discard;
	}
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 mac = texture(macro, wp.xz / 43.0).rgb;
	vec3 mf = texture(macro, wp.xz / 9.0 + wp.y * 0.07).rgb;
	// grobe Felsform und feine Körnung
	float s1 = 0.115;
	float s2 = 0.42;
	vec3 r1 = HINTED(texture(rock_a, wp.zy * s1).rgb) * w.x + HINTED(texture(rock_a, wp.xz * s1).rgb) * w.y + HINTED(texture(rock_a, wp.xy * s1).rgb) * w.z;
	vec4 g2 = vec4(0.0);
	vec4 m2 = vec4(0.0);
	vec3 bump = vec3(0.0);
	if (w.x > 0.04) { vec4 a = lin(texture(ground_a, vec3(wp.zy * s2, 5.0))); vec4 b = texture(ground_n, vec3(wp.zy * s2, 5.0)); g2 += a * w.x; m2 += b * w.x;
		vec2 q = b.rg - 0.5 + (texture(rock_n, wp.zy * s1).rg - 0.5) * 1.6; bump += vec3(0.0, q.y, q.x) * w.x; }
	if (w.y > 0.04) { vec4 a = lin(texture(ground_a, vec3(wp.xz * s2, 5.0))); vec4 b = texture(ground_n, vec3(wp.xz * s2, 5.0)); g2 += a * w.y; m2 += b * w.y;
		vec2 q = b.rg - 0.5 + (texture(rock_n, wp.xz * s1).rg - 0.5) * 1.6; bump += vec3(q.x, 0.0, -q.y) * w.y; }
	if (w.z > 0.04) { vec4 a = lin(texture(ground_a, vec3(wp.xy * s2, 5.0))); vec4 b = texture(ground_n, vec3(wp.xy * s2, 5.0)); g2 += a * w.z; m2 += b * w.z;
		vec2 q = b.rg - 0.5 + (texture(rock_n, wp.xy * s1).rg - 0.5) * 1.6; bump += vec3(q.x, q.y, 0.0) * w.z; }
	float l1 = dot(r1, vec3(0.333));
	// zweite Lage derselben Wand, viel größer: bricht die Wiederholung und gibt Fernsicht Struktur
	float l3 = dot(HINTED(texture(rock_a, wp.zy * 0.031 + 0.4).rgb) * w.x + HINTED(texture(rock_a, wp.xz * 0.031 + 0.4).rgb) * w.y + HINTED(texture(rock_a, wp.xy * 0.031 + 0.4).rgb) * w.z, vec3(0.333));
	vec3 col = mix(g2.rgb, r1 * 0.80, 0.68) * mix(0.55, 1.25, smoothstep(0.10, 0.62, l1)) * mix(0.70, 1.28, smoothstep(0.18, 0.58, l3));
	vec4 bio = land > 0.5 ? texture(bio_tex, (wp.xz + (mac.rg - 0.5) * 12.0) / 768.0) : vec4(0.0);
	if (kind == 3) bio *= step(max(abs(wp.x - win_c.x), abs(wp.z - win_c.y)), win_r);      // außerhalb des Fensters wiederholt sich die Karte nur
	// Gesteinsschichten: leicht gekippte Bänder
	float band = texture(macro, vec2((wp.y + wp.x * 0.10 - wp.z * 0.06 + mac.r * 3.0) * 0.045, 0.37)).g;
	col *= mix(vec3(0.80, 0.76, 0.74), vec3(1.16, 1.08, 0.98), smoothstep(0.3, 0.7, band));
	col = mix(col, col * vec3(1.28, 0.92, 0.70), smoothstep(0.45, 0.75, mac.b) * 0.6);
	if (land > 0.5) {
		// Gestein der Landschaft wie an den Klippen
		float cl = dot(col, vec3(0.4));
		col = mix(col, cl * vec3(2.05, 0.98, 0.58), bio.x * 0.85);
		col = mix(col, cl * vec3(0.78, 0.88, 1.02), bio.y * 0.7);
		col = mix(col, cl * vec3(0.33, 0.30, 0.30), bio.z * 0.92);
		col = mix(col, cl * vec3(0.52, 0.60, 0.80), bio.w * 0.8);
	}
	float rough = mix(0.92, 0.80, l1);
	float ao = 1.0;
	if (kind == 0 || kind == 3) {
		// flache Stellen: Geröll und Gras, oben Schnee
		float flat_ = smoothstep(0.62, 0.84, n.y + (g2.a - 0.5) * 0.25 + (mf.r - 0.5) * 0.25);
		vec4 gr = lin(texture(ground_a, vec3(wp.xz * 0.32, 4.0)));
		vec4 gs = lin(texture(ground_a, vec3(wp.xz * 0.32, 0.0)));
		float green = smoothstep(9.0, 3.5, wp.y / lift + (mac.g - 0.5) * 9.0);
		green *= 1.0 - bio.x - bio.y - bio.z;
		vec3 belag = mix(gr.rgb * 0.95, gs.rgb, green);
		if (bio.x > 0.02) belag = mix(belag, lin(texture(ground_a, vec3(wp.xz * 0.40, 6.0))).rgb, bio.x);
		if (bio.y > 0.02) belag = mix(belag, lin(texture(ground_a, vec3(wp.xz * 0.36, 7.0))).rgb * 1.12, bio.y);
		if (bio.z > 0.02) belag = mix(belag, lin(texture(ground_a, vec3(wp.xz * 0.45, 8.0))).rgb * 1.5, bio.z);
		if (bio.w > 0.02) belag = mix(belag, lin(texture(ground_a, vec3(wp.xz * 0.45, 9.0))).rgb, bio.w);
		col = mix(col, belag, flat_ * mix(0.55, 0.95, max(green, bio.x + bio.y + bio.z)));
		float snow = smoothstep(13.0, 16.5, wp.y / lift * 1.12 + bio.y * 9.0 - bio.x * 5.0 - bio.z * 9.0 + (mac.r - 0.5) * 5.0 + (mf.g - 0.5) * 2.0) * smoothstep(0.45, 0.72, n.y + (g2.a - 0.5) * 0.2);
		col = mix(col, vec3(0.80, 0.84, 0.90), snow);
		rough = mix(rough, 0.55, snow);
		col *= mix(0.62, 1.0, smoothstep(0.0, 1.6, wp.y - gnd)) * (lift > 1.5 ? 0.80 : 1.0);
	} else if (kind == 1 || kind == 4) {
		// Höhle: dunkler, unten feucht glänzend
		float damp = smoothstep(1.7, 0.2, wp.y + (mf.r - 0.5) * 1.5);
		col *= mix(vec3(1.15, 1.10, 1.10), vec3(0.70, 0.70, 0.74), damp);
		rough = mix(0.80, 0.42, damp * smoothstep(0.35, 0.7, mac.g));
		ao = mix(0.45, 1.0, smoothstep(0.0, 0.9, wp.y));
	} else {
		col = mix(vec3(0.050, 0.047, 0.050), col * 0.55, 0.7);
		rough = 1.0;
	}
	if (kind == 3) col *= mix(0.55, 1.0, fogv);
	if (!FRONT_FACING && kind != 2 && kind != 4) { col = vec3(0.012); rough = 1.0; }
	ALBEDO = OUT(col);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	AO = ao * mix(0.55, 1.0, g2.a);
	AO_LIGHT_AFFECT = 0.3;
	vec3 nn = normalize(n + bump * (kind == 3 ? 0.8 : 1.35));
	if (!FRONT_FACING) nn = -nn;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
