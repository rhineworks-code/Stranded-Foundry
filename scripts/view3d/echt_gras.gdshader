shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/planet.gdshaderinc"
// Rasen aus gescannten Horsten. Eine Instanz = Rasenstück von einer Kachel (2 x 2 m).
// Instanzfarbe: r = Trockenheit, g = Helligkeit, b = Größe, a = Dichte. UV2 = (Nummer 0..1, Zufall).
uniform sampler2D farbe_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : repeat_enable, filter_linear;
uniform sampler2D bio_tex : filter_linear, repeat_enable;
uniform float land = 0.0;
uniform float near_fade = 0.0;     // ab hier einblenden (Fernstufe)
uniform float far_fade = 24.0;     // bis hier ausblenden
varying vec3 tint;
varying vec4 bio;
varying float hgt;
varying float dry;
varying float zuf;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(wp.xz, CAMERA_POSITION_WORLD.xz) * 0.6 + distance(wp, CAMERA_POSITION_WORLD) * 0.4;
	float keep = 1.0 - smoothstep(far_fade * 0.55, far_fade, d);
	keep *= near_fade > 0.0 ? smoothstep(near_fade * 0.5, near_fade, d) : 1.0;
	// Horste fallen einzeln weg, die letzten schrumpfen
	float s = smoothstep(0.0, 0.12, COLOR.a * keep * 1.08 - UV2.x);
	hgt = clamp(VERTEX.y / 0.16, 0.0, 1.0);
	zuf = UV2.y;
	dry = clamp(COLOR.r + (UV2.y - 0.5) * 0.6, 0.0, 1.0);
	vec3 mac2 = textureLod(macro, wp.xz / 31.0 + vec2(0.37, 0.71), 0.0).rgb;
	vec3 mac = textureLod(macro, wp.xz / 96.0, 0.0).rgb;
	tint = mix(vec3(0.90, 0.98, 0.90), vec3(1.10, 1.08, 0.86), smoothstep(0.3, 0.7, mac2.b)) * mix(0.86, 1.16, mac.g) * COLOR.g * (0.82 + 0.36 * UV2.y);
	bio = land > 0.5 ? textureLod(bio_tex, wp.xz / 768.0, 0.0) : vec4(0.0);
	if (planet_gruen.w > 0.0) {
		float neu = ergruent(wp.xz, mac.r);
		bio.x *= 1.0 - 0.92 * neu;
		dry *= 1.0 - 0.75 * neu;
		tint *= mix(vec3(1.0), vec3(0.90, 1.16, 0.86), neu * 0.8);
	}
	VERTEX.y *= s * COLOR.b;
	if (s <= 0.0) VERTEX = vec3(0.0, -1.0, 0.0);
	// Wind: Böen ziehen über die Fläche, Spitzen zittern
	float gust = textureLod(macro, wp.xz / 38.0 - vec2(TIME * 0.035, TIME * 0.018), 0.0).r;
	float sway = (gust - 0.35) * 0.30 + sin(TIME * 2.6 + wp.x * 2.1 + wp.z * 1.3 + UV2.x * 20.0) * 0.022;
	VERTEX.xz += (inverse(mat3(MODEL_MATRIX)) * vec3(sway, 0.0, sway * 0.55)).xz * hgt * hgt * 0.24;
}

void fragment() {
	vec3 c;
	float hell = 1.0;
	if (UV.x > 1.9) {
		// einzelner Halm: Mittelrippe, zur Spitze hin heller und gelblicher
		float hh = 1.0 - UV.y;
		c = mix(vec3(0.058, 0.104, 0.020), vec3(0.105, 0.138, 0.034), zuf) * (1.0 - 0.24 * smoothstep(0.5, 0.0, abs(UV.x - 2.5)));
		c = mix(c, c * vec3(1.35, 1.15, 0.80), smoothstep(0.70, 1.0, hh) * 0.7);
		hell = mix(0.42, 1.12, smoothstep(0.0, 0.75, hh));
	} else {
		vec4 t = texture(farbe_t, UV);
		if (t.a < 0.40) discard;
		c = HINTED(t.rgb);
		c = mix(c, dot(c, vec3(0.35, 0.55, 0.10)) * vec3(1.00, 1.42, 0.38), 0.6) * 1.12;      // der Scan ist unten braun
	}
	float l = dot(c, vec3(0.35, 0.55, 0.10));
	c = mix(c * vec3(1.02, 1.24, 0.84), l * vec3(1.75, 1.42, 0.62), smoothstep(0.42, 1.15, dry) * 0.72) * 1.85;
	c = mix(c, l * vec3(4.2, 1.7, 0.75), bio.x);
	c = mix(c, l * vec3(3.2, 4.0, 4.6), bio.y);
	c = mix(c, l * vec3(1.1, 1.9, 2.4), bio.w);
	c *= tint;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);      // beleuchtet wie der Boden, von beiden Seiten gleich
	float tief = smoothstep(0.0, 0.75, hgt);
	ALBEDO = OUT(c * (UV.x > 1.9 ? hell : mix(0.42, 1.08, tief)));
	ROUGHNESS = 0.68;
	SPECULAR = 0.2;
	BACKLIGHT = c * vec3(0.9, 1.0, 0.45) * 0.55 * hgt;
	AO = mix(0.5, 1.0, tief);
	AO_LIGHT_AFFECT = 0.4;
}
