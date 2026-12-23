shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Cockpit: Farbe und Werkstoff je Ecke, Bedientafeln aus dem Bild, Licht vorberechnet (tools/cockpit):
// CUSTOM1 rgb = Himmel durch die Scheiben samt Rückstrahlung der Sonne, a = Warnlicht; CUSTOM2 rgb = Bildschirme und Lampen.
// Sonne und Funken kommen als echte Lichter dazu.
uniform sampler2D tafeln : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tafeln_h : filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float himmel = 3.2;          // das Auge hat sich an das Halbdunkel gewöhnt
uniform float rot = 0.0;           // Warnlicht im Takt des Alarms
uniform float strom = 1.0;         // Lampen und Bildschirme (flackern beim Einschalten)
uniform float puls = 0.0;          // schnelle Blinklampen
uniform float raus = 0.0;          // Luke offen: Tageslicht von rechts
varying vec3 op;
varying vec3 on_;
varying flat float art;
varying vec4 werk;
varying vec4 li1;
varying vec3 li2;
void vertex() {
	op = VERTEX;
	on_ = NORMAL;
	art = floor(CUSTOM0.g * 255.0 / 16.0 + 0.5);
	werk = CUSTOM0;
	li1 = CUSTOM1;
	li2 = CUSTOM2.rgb;
}
// Unebenheit h (Meter) in eine Normale umrechnen
vec3 bump(vec3 n, vec3 v, float h) {
	vec3 px = dFdx(v), py = dFdy(v);
	float hx = dFdx(h), hy = dFdy(h);
	vec3 r1 = cross(py, n), r2 = cross(n, px);
	float d = dot(px, r1);
	return normalize(abs(d) * n - sign(d) * (hx * r1 + hy * r2));
}
void fragment() {
	vec3 a = abs(on_);
	vec2 p = a.x > a.y && a.x > a.z ? op.zy : (a.y > a.z ? op.xz : op.xy);
	vec3 col = cs_lin(COLOR.rgb);
	float me = COLOR.a, ro = werk.r, ao = werk.a, le = werk.b;
	vec3 g1 = texture(noise_tex, p * 0.9).rgb;
	vec3 g2 = texture(noise_tex, p * 5.3 + 0.3).rgb;
	float fein = clamp(1.0 - length(fwidth(p)) * 420.0, 0.0, 1.0);          // Feinheiten nur aus der Nähe
	float h = 0.0;
	if (art == 3.0) {                    // Bedientafel
		col = HINTED(texture(tafeln, UV).rgb);
		h = (texture(tafeln_h, UV).r - 0.5) * 0.0030;
		ro = 0.42 + 0.20 * g1.r + 0.10 * (g2.g - 0.5);
	} else if (art == 1.0) {             // Gummi, Leder: Narbung
		float q = texture(noise_tex, p * 19.0).r * 0.6 + texture(noise_tex, p * 43.0 + 0.4).g * 0.4;
		h = abs(q - 0.5) * 0.0011 * fein;
		ro += 0.16 * (g1.g - 0.5);
		col *= 0.80 + 0.45 * g1.b;
	} else if (art == 2.0 || art == 7.0) {    // Gurt und Polster: Gewebe
		vec2 w = p * (art == 2.0 ? 2600.0 : 1700.0);
		float q = sin(w.x) * sin(w.y);
		h = q * 0.00010 * fein;
		col *= (0.90 + 0.12 * q * fein) * (0.74 + 0.50 * g1.r) * mix(0.90, 1.08, g2.g);
	} else if (art == 4.0) {             // blankes Metall
		ro += 0.22 * (g1.r - 0.5) + 0.20 * (g2.b - 0.5);
		col *= 0.80 + 0.35 * g2.r;
	} else if (art == 8.0) {             // Boden mit Riffelung
		vec2 c = p * 27.0;
		vec2 f = fract(c) - 0.5;
		float k = mod(floor(c.x) + floor(c.y), 2.0);
		f = k > 0.5 ? f : f.yx;
		h = smoothstep(0.42, 0.20, length(f * vec2(1.0, 3.6))) * 0.0009;
		col *= 0.60 + 0.70 * g1.r;
		ro += 0.25 * (g2.r - 0.5);
	} else if (art == 0.0) {             // Lack
		h = (texture(noise_tex, p * 9.0).r - 0.5) * 0.00055 * fein;
		ro += 0.24 * (g1.b - 0.5);
		col *= 0.86 + 0.26 * g1.r;
	}
	// Staub und Ruß vom Aufschlag auf waagerechten Flächen und in Ecken
	if (art != 5.0) {
		float s = smoothstep(0.55, 0.95, on_.y) * smoothstep(0.30, 0.70, g1.g * 0.6 + g2.b * 0.4) * 0.50;
		s = max(s, (1.0 - smoothstep(0.10, 0.60, ao)) * 0.20 * smoothstep(0.35, 0.65, g2.r) * (1.0 - me));
		col = mix(col, vec3(0.17, 0.145, 0.12), s * (art == 3.0 ? 0.5 : 1.0));
		ro = mix(ro, 0.95, s);
		me *= 1.0 - s;
	}
	ro = clamp(ro, 0.06, 1.0);
	vec3 n = bump(NORMAL, VERTEX, h);
	NORMAL = n;
	// vorberechnetes Licht; Normalen aus den Unebenheiten verschieben es etwas
	vec3 no = normalize((vec4(n, 0.0) * VIEW_MATRIX).xyz);
	vec3 ng = normalize((vec4(normalize(NORMAL), 0.0) * VIEW_MATRIX).xyz);
	vec3 him = li1.rgb * himmel;
	vec3 war = vec3(1.0, 0.085, 0.030) * li1.a * rot;
	vec3 sch = li2 * strom;
	vec3 li = him + war + sch;
	// Spiegelung: Scheiben vorn oben hell, sonst das Umgebungslicht am Ort
	vec3 r = normalize((vec4(reflect(-VIEW, n), 0.0) * VIEW_MATRIX).xyz);
	vec3 rl = r * mat3(MODEL_MATRIX);
	float fen = smoothstep(0.30 - ro * 0.6, 0.55 + ro * 0.6, dot(rl, vec3(0.80, 0.60, 0.0)));
	vec3 env = li * mix(0.55, 2.3, me) + him * fen * mix(3.2, 1.0, ro) + (war + sch) * 0.25;
	// blankes Metall spiegelt den ganzen Raum: heller Himmel vorn oben, dunkler Boden, warme Anzeigen
	float ob = smoothstep(-0.7, 0.9, rl.y) * 0.75 + smoothstep(0.2, 0.9, rl.x) * 0.25;
	vec3 raum = vec3(0.60, 0.60, 0.64) * (0.10 + 0.34 * ob + 1.1 * fen * (1.0 - ro * 0.6)) + vec3(0.30, 0.12, 0.06) * strom * smoothstep(0.3, 0.9, rl.x) * smoothstep(0.35, -0.3, rl.y) + vec3(0.32, 0.03, 0.01) * rot;
	env = mix(env, raum + li * 0.8, me);
	env += raus * vec3(0.9, 0.8, 0.7) * smoothstep(0.5, 0.95, rl.z);
	float nv = clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 f0 = mix(vec3(0.04), col, me);
	vec3 fr = f0 + (max(vec3(1.0 - ro), f0) - f0) * pow(1.0 - nv, 5.0);
	vec3 out_ = col * (1.0 - me) * li + env * fr * mix(0.35, 1.0, ao);
	if (art == 5.0) {                    // Lampen: 1.0 schnell blinkend, 0.5 langsam, sonst dauernd
		float an = le > 0.95 ? puls : (le < 0.52 && le > 0.48 ? step(0.45, fract(TIME * 0.55)) : 1.0);
		out_ = out_ * 0.3 + col * (0.03 + an * strom * mix(0.9, 2.6, le));
	}
	if (art == 6.0) out_ += him * 0.10;
	ALBEDO = OUT(col);
	METALLIC = me;
	ROUGHNESS = ro;
	SPECULAR = 0.5;
	EMISSION = OUT(out_);
}
