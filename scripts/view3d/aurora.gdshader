shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Außenhaut der AURORA (Blender/Python, tools/aurora): Farbe, Relief und Rauheit liegen in gebackenen Karten.
// Schaden (Ruß, fehlende Kacheln) wird stufenlos dazugemischt, das Wrack hat eigene Karten.
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normale : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;      // Schatten, Rauheit, Metall
uniform sampler2D schaden : filter_linear_mipmap_anisotropic;                      // r = Ruß, g = Kachelverlust
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float wing_bend : hint_range(0.0, 1.0) = 0.0;
uniform float staub = 0.0;                 // Staub vom Boden: Stärke
uniform vec3 staub_farbe : source_color = vec3(0.42, 0.26, 0.18);
uniform float hell = 0.90;
uniform mat4 luke = mat4(1.0);             // Wrackraum -> Raum des Notausstiegs (tools/aurora/luke.py)
uniform int luke_art = 0;                  // 1: Öffnung ausschneiden, 2: nur die Luke selbst zeichnen
uniform float luke_rand = 0.0;

float luke_abstand(vec3 q) {
	vec2 h = abs(q.xy) - vec2(0.040, 0.065);
	return length(max(h, vec2(0.0))) + min(max(h.x, h.y), 0.0) - 0.035;
}
varying vec3 WP;
varying float UPW;
varying vec3 OP;
// Treffer: Ort und Größe; der Ruß zieht nach hinten weg
const vec4 HITS[6] = {vec4(-0.60, 0.35, 0.12, 0.60), vec4(-1.95, 0.15, 0.42, 0.50), vec4(1.62, 0.02, 0.38, 0.28), vec4(0.20, -0.15, -0.50, 0.46), vec4(1.95, 0.05, -0.28, 0.32), vec4(-1.45, -0.20, 1.15, 0.46)};

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	OP = VERTEX;
	// beschädigter Flügel (+Z) hängt durch, bleibt aber mit dem Rumpf verbunden
	float q = max(VERTEX.z - 0.5, 0.0);
	VERTEX.y -= wing_bend * (0.16 * q + 0.10 * q * q);
	WP = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UPW = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y / length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	if (luke_art > 0) {
		vec3 lq = (luke * vec4(OP, 1.0)).xyz;
		float ld = luke_abstand(lq);
		if ((luke_art == 1 && ld < luke_rand && abs(lq.z) < 0.175) || (luke_art == 2 && ld > 0.0)) {
			discard;
		}
	}
	vec3 col = HINTED(texture(farbe, UV).rgb);
	vec3 o = texture(orm, UV).rgb;
	float rough = o.g;
	float metal = o.b;
	float spec = 0.5;
	// Gold (Schriftzug, Linie, Zierleisten): satter Ton und etwas Eigenfarbe, damit es auch vor hellem Himmel lesbar bleibt
	float gold = metal * smoothstep(0.12, 0.35, col.r - col.b);
	col = mix(col, vec3(0.62, 0.315, 0.062), gold * 0.9);
	metal *= 1.0 - 0.30 * gold;
	rough = mix(rough, 0.34, gold * 0.6);
	if (damage > 0.001) {
		vec2 d = texture(schaden, UV).rg;
		float nah = 0.0;
		for (int i = 0; i < 6; i++) {
			vec3 q = (OP - HITS[i].xyz) / HITS[i].w;
			q.x *= q.x < 0.0 ? 0.50 : 1.25;
			nah = max(nah, exp(-dot(q, q) * 1.2));
		}
		float soot = smoothstep(0.92 - damage * 0.34, 1.16 - damage * 0.30, d.r + nah * 0.46) * 0.95;
		float lost = smoothstep(0.0, 0.02, d.g + nah * 0.27 - (1.10 - damage * 0.29));
		col = mix(col, vec3(0.052, 0.046, 0.041), lost);
		rough = mix(rough, 0.92, lost);
		metal *= 1.0 - lost;
		col = mix(col, vec3(0.020, 0.018, 0.017), soot);
		rough = mix(rough, 0.88, soot);
		metal *= 1.0 - soot;
		spec = mix(0.5, 0.25, soot);
	}
	if (staub > 0.001) {
		float n = vnoise(WP.xz * 5.0 + WP.y * 3.0) * 0.6 + vnoise(WP.xz * 17.0 - WP.y * 9.0) * 0.4;
		float k = smoothstep(0.42, 0.0, WP.y + (n - 0.5) * 0.35) * 0.85;
		k = max(k, smoothstep(0.35, 0.95, UPW) * smoothstep(0.35, 0.8, n) * 0.55) * staub;
		col = mix(col, HINTED(staub_farbe) * (0.7 + 0.5 * n), k);
		rough = mix(rough, 0.95, k);
		metal *= 1.0 - k;
	}
	ALBEDO = OUT(col * hell);
	AO = o.r;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL_MAP = texture(normale, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}
