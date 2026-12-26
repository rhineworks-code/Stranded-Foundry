shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Echte Grashalme aus Geometrie. Eine Instanz = Rasenstück von einer Kachel.
// Instanzfarbe: r = Trockenheit, g = Helligkeit, b = Größe, a = Dichte. UV = (Seite, Höhe), UV2 = (Halmnummer, Zufall).
// plant = true: Kräuter und Blumen, Farbe steht im Mesh, die Instanzfarbe tönt die Blüten (UV2.y > 0.5).

uniform sampler2D macro : repeat_enable, filter_linear;
uniform sampler2D bio_tex : filter_linear, repeat_enable;
uniform float land = 0.0;
uniform bool plant = false;
uniform float near_fade = 0.0;     // ab hier einblenden (Fernstufe)
uniform float far_fade = 24.0;     // bis hier ausblenden

varying vec3 tint;
varying float hgt;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(wp.xz, CAMERA_POSITION_WORLD.xz) * 0.6 + distance(wp, CAMERA_POSITION_WORLD) * 0.4;
	float id = UV2.x;
	hgt = UV.y;
	float keep = 1.0 - smoothstep(far_fade * 0.55, far_fade, d);
	keep *= near_fade > 0.0 ? smoothstep(near_fade * 0.5, near_fade, d) : 1.0;
	float s;
	if (plant) {
		s = smoothstep(0.0, 0.25, keep);
		tint = mix(COLOR.rgb, vec3(1.0), 0.0);
	} else {
		// Halme fallen einzeln weg statt ganzer Büschel, die letzten schrumpfen
		s = smoothstep(0.0, 0.12, COLOR.a * keep - id) * COLOR.b;
		float dry = clamp(COLOR.r + (UV2.y - 0.5) * 0.5, 0.0, 1.0);
		vec3 mac2 = textureLod(macro, wp.xz / 31.0 + vec2(0.37, 0.71), 0.0).rgb;
		vec3 mac = textureLod(macro, wp.xz / 96.0, 0.0).rgb;
		vec3 lush = mix(vec3(0.150, 0.215, 0.048), vec3(0.240, 0.260, 0.075), UV2.y);
		vec3 straw = mix(vec3(0.255, 0.225, 0.090), vec3(0.42, 0.35, 0.165), UV2.y);
		tint = mix(lush, straw, smoothstep(0.35, 1.25, dry) + step(0.93, UV2.y) * 0.5 * (1.0 - dry));
		tint *= mix(vec3(0.86, 0.96, 0.86), vec3(1.08, 1.10, 0.84), smoothstep(0.3, 0.7, mac2.b)) * mix(0.84, 1.16, mac.g) * COLOR.g * vec3(0.78, 1.04, 0.80);
		if (land > 0.5) {
			vec4 b = textureLod(bio_tex, wp.xz / 768.0, 0.0);
			float l = dot(tint, vec3(0.35, 0.55, 0.1));
			tint = mix(tint, l * vec3(2.3, 0.85, 0.38), b.x);
			tint = mix(tint, l * vec3(1.9, 2.5, 2.9), b.y);
			tint = mix(tint, l * mix(vec3(0.25, 1.05, 1.15), vec3(1.15, 0.45, 1.6), UV2.y * mac2.r * 1.5), b.w);
		}
	}
	VERTEX *= s;
	// Wind: Böen ziehen über die Fläche, Spitzen zittern
	float gust = textureLod(macro, wp.xz / 38.0 - vec2(TIME * 0.035, TIME * 0.018), 0.0).r;
	float sway = (gust - 0.35) * 0.20 + sin(TIME * 2.6 + wp.x * 2.1 + wp.z * 1.3 + id * 20.0) * 0.018;
	float hh = VERTEX.y;
	VERTEX.xz += (inverse(mat3(MODEL_MATRIX)) * vec3(sway, 0.0, sway * 0.55)).xz * hh * hh * 7.0;
	VERTEX.y -= abs(sway) * hh * 0.5;
}

void fragment() {
	vec3 col = tint;
	if (plant) {
		col = UV2.y > 0.5 ? COLOR.rgb : COLOR.rgb;
	} else {
		float rib = 1.0 - 0.22 * smoothstep(0.5, 0.0, abs(UV.x - 0.5));
		col *= mix(0.30, 1.12, smoothstep(0.0, 0.75, hgt)) * rib;
		col = mix(col, col * vec3(1.25, 1.12, 0.8), smoothstep(0.75, 1.0, hgt) * 0.6);
	}
	ALBEDO = OUT(col);
	// Normale überwiegend nach oben: die Wiese wird beleuchtet wie der Boden, die Halmseite gibt Tiefe
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 nn = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	NORMAL = normalize(mix(nn, up, plant ? 0.45 : 0.72));
	BACKLIGHT = col * 0.45 * hgt;
	ROUGHNESS = 0.62;
	SPECULAR = 0.22;
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.6, hgt));
	AO_LIGHT_AFFECT = 0.4;
}
