shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Riesenpilze: COLOR.r = Teil (0 Stiel, 0.5 Lamellen, 1 Hut), COLOR.g = Verschattung, COLOR.b = Zufall je Pilz.
// UV = (Winkel, Radiusanteil bzw. Stielhöhe), UV2 = Lage auf der Oberfläche in Kacheln.
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform sampler2D hut_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D hut_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stiel_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stiel_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 cap = vec3(0.1, 0.36, 0.42);
uniform vec3 cap2 = vec3(0.36, 0.10, 0.44);
uniform vec3 glow = vec3(0.05, 0.95, 0.75);
uniform float dots = 1.0;
uniform float lamellen = 90.0;
uniform float korn = 1.0;                 // Größe der Oberfläche: kleine Pilze feiner
uniform float night = 0.0;
#include "res://scripts/view3d/fade.gdshaderinc"
varying vec3 op;
varying vec3 wpos;
varying vec4 vc;
void vertex() {
	op = VERTEX;
	vc = COLOR;
	VERTEX += wind_offset(VERTEX, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 2.6);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
// Normale aus einer Karte, deren Achsen nur über die Bildschirmableitungen bekannt sind
vec3 kippe(vec3 n, vec3 p, vec2 uv, vec2 nm) {
	vec3 dx = dFdx(p); vec3 dy = dFdy(p);
	vec2 ux = dFdx(uv); vec2 uy = dFdy(uv);
	vec3 px = cross(dy, n); vec3 py = cross(n, dx);
	vec3 t = px * ux.x + py * uy.x;
	vec3 b = px * ux.y + py * uy.y;
	float m = max(dot(t, t), dot(b, b));
	if (m < 1e-14) return n;
	return normalize(n + (t * nm.x + b * nm.y) * inversesqrt(m) * sign(dot(cross(dx, dy), n) + 1e-9));
}
void fragment() {
	if (!IN_SHADOW_PASS && ausgeblendet(wpos, FRAGCOORD.xy)) discard;
	float part = vc.r;
	vec2 q = UV2 * korn;
	vec3 mac = texture(macro, UV2 * 0.31 * korn + vc.b * 3.7).rgb;
	vec3 mf = texture(macro, UV2 * 1.1 * korn + vc.b * 1.9).rgb;
	float pulse = 0.75 + 0.25 * sin(TIME * 0.9 + vc.b * 40.0);
	vec3 n = NORMAL / max(length(NORMAL), 0.0001) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 col; vec3 em = vec3(0.0); float rough = 0.55; vec3 through = vec3(0.0); float ao = vc.g;
	if (part < 0.25) {
		// Stiel: faserige Haut, unten erdig und bemoost, oben in der Farbe des Huts
		vec3 t = HINTED(texture(stiel_a, q * vec2(1.0, 0.55)).rgb);
		vec3 tn = texture(stiel_n, q * vec2(1.0, 0.55)).rgb;
		float l = dot(t, vec3(0.4)) / 0.22;
		col = mix(vec3(0.40, 0.35, 0.29), vec3(0.58, 0.53, 0.46), smoothstep(0.35, 0.65, mac.g)) * mix(0.62, 1.12, clamp(l * 0.62, 0.0, 1.25));
		col = mix(col, col * mix(vec3(1.0), cap / max(dot(cap, vec3(0.4)), 0.02), 0.45), smoothstep(0.55, 1.0, UV.y));
		float erde = smoothstep(0.30, 0.0, UV.y + (mac.r - 0.5) * 0.45);
		col = mix(col, vec3(0.055, 0.060, 0.040) * (0.5 + l * 0.6), erde * 0.85);
		n = kippe(n, VERTEX, UV2, (tn.rg * 2.0 - 1.0) * 0.75);
		em = glow * erde * smoothstep(0.60, 0.78, mf.r) * 0.30 * (0.15 + 0.85 * night);
		rough = clamp(tn.b * 1.05, 0.5, 1.0);
	} else if (part < 0.75) {
		// Lamellen: dünne Blätter, die sich zum Rand hin verzweigen; leuchten von innen
		float w = UV.x * lamellen + (mac.r - 0.5) * 0.7;
		float zwei = smoothstep(0.55, 0.62, UV.y + (fract(sin(floor(w) * 12.99) * 437.5) - 0.5) * 0.25);
		float s1 = abs(fract(w) - 0.5) * 2.0;
		float s2 = abs(fract(w * 2.0) - 0.5) * 2.0;
		float f = mix(s1, s2, zwei);
		float weit = clamp(fwidth(w) * 2.2, 0.0, 1.0);          // aus der Ferne eine ruhige Fläche
		f = mix(f, 0.5, weit);
		col = mix(vec3(0.62, 0.53, 0.42), vec3(0.62, 0.53, 0.42) * 0.4 + cap * 0.9, 0.45) * mix(0.18, 0.95, smoothstep(0.15, 0.85, f)) * (0.75 + 0.5 * mac.g);
		n = normalize(n + TANGENT * (fract(mix(w, w * 2.0, zwei)) < 0.5 ? 1.0 : -1.0) * 0.9 * (1.0 - weit));
		em = glow * (0.05 + 0.50 * pow(1.0 - f, 2.0)) * (0.30 + 0.70 * UV.y) * (0.07 + 0.93 * night) * pulse;
		rough = 0.85;
		ao *= mix(0.45, 1.0, f);
		through = col * 0.5;
	} else {
		vec3 t = HINTED(texture(hut_a, q * 0.55).rgb);
		vec3 t2 = HINTED(texture(hut_a, q.yx * 0.21 + 0.37).rgb);
		vec3 tn = texture(hut_n, q * 0.55).rgb;
		float ringy = smoothstep(0.30, 0.70, mac.r + (UV.y - 0.55) * 0.55);
		col = mix(cap2, cap, ringy) * mix(vec3(1.0), t / 0.21, 0.75) * mix(0.70, 1.30, smoothstep(0.12, 0.32, t2.g));
		// zum Rand hin heller und gerieft, in der Mitte dunkler Buckel
		col = mix(col * 0.55, col, smoothstep(0.02, 0.35, UV.y + (mf.r - 0.5) * 0.2));
		float rief = abs(fract(UV.x * lamellen * 0.5 + (mac.g - 0.5) * 0.5) - 0.5) * 2.0;
		float rand = smoothstep(0.80, 1.0, UV.y);
		rief = mix(rief, 0.5, clamp(fwidth(UV.x * lamellen * 0.5) * 2.2, 0.0, 1.0));
		col *= mix(1.0, 0.62 + 0.75 * rief, rand * 0.7);
		col = mix(col, vec3(dot(col, vec3(0.4))) * 1.3 + vec3(0.03, 0.025, 0.02), smoothstep(0.95, 1.0, UV.y) * 0.35);
		// helle Schuppen: Reste der Hülle
		float w0 = texture(macro, UV2 * 0.40 * korn + vc.b * 5.1).b + (t.g - 0.21) * 0.35 - 0.06 * (1.0 - UV.y);
		float warts = smoothstep(0.675, 0.70, w0) * dots;
		col = mix(col, vec3(0.40, 0.36, 0.29) * (0.4 + 0.6 * t.g / 0.21), warts * 0.8);
		float kante = warts * (1.0 - smoothstep(0.70, 0.76, w0));
		n = kippe(n, VERTEX, UV2, (tn.rg * 2.0 - 1.0) * 1.25);
		em = glow * (kante * 0.50 + smoothstep(0.95, 1.0, UV.y) * 0.40) * (0.03 + 0.97 * night) * pulse;
		rough = clamp(mix(tn.b * 0.9, 0.85, warts), 0.26, 1.0);
		through = col * 0.55;
	}
	ALBEDO = OUT(col * (0.82 + 0.36 * vc.b) * mix(0.55, 1.0, ao));
	ROUGHNESS = rough;
	SPECULAR = 0.40 * ao;
	BACKLIGHT = through;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = OUT(em * mix(1.5, 3.2, night));
	NORMAL = n;
}
