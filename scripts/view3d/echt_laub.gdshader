shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Gescannte Blätter, Nadeln und Halme. COLOR.r = Licht in der Krone, COLOR.g = Zufall je Blatt, COLOR.b = Ton des Exemplars.
// UV2 = (Abstand vom Blattansatz 0..1, Phase).
uniform sampler2D farbe_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_t : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;     // RG Normale, B Rauheit
uniform vec3 ton = vec3(1.0);
uniform vec3 ton2 = vec3(1.0);             // Farbabweichung einzelner Blätter
uniform vec3 umfaerben = vec3(0.0);        // fremde Laubfarbe: Helligkeit des Scans mal diese Farbe
uniform float umfaerben_k = 0.0;
uniform float gelb_weg = 0.0;              // welke, gelbe Blätter des Scans begrünen
uniform float durch = 0.55;                // wie stark Sonne durchs Blatt scheint
uniform float stiff = 1.0;
uniform float flattern = 1.0;
uniform float schnee = 0.0;                // Reif und Schnee auf der Oberseite
uniform float kohle = 0.0;                 // verkohlt (Vulkan)
uniform vec3 licht_f = vec3(0.05, 0.95, 0.75);
uniform float licht = 0.0;                 // Eigenleuchten
uniform float licht_tag = 0.22;            // davon bei Tageslicht zu sehen
uniform int licht_art = 0;                 // 0 Blattspitzen, 1 Adern, 2 Perlen auf Ranken, 3 Glut an den Rändern
uniform float night = 0.0;
uniform float schwelle = 0.45;
uniform float druck = 0.0;                 // Unterholz weicht der Figur aus
#include "res://scripts/view3d/fade.gdshaderinc"
varying vec3 wpos;
varying vec4 vc;
varying vec2 w2;
varying float hoch;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 o = wind_offset(VERTEX, origin, stiff);
	float ph = UV2.y * 6.2832 + origin.x * 1.7 + origin.z * 2.3;
	float fl = UV2.x * flattern * min(wind, 2.5);
	o += NORMAL * sin(TIME * (3.6 + UV2.y * 2.2) + ph) * 0.016 * fl;
	o.y += sin(TIME * 2.3 + ph * 1.7) * 0.012 * fl;
	VERTEX += o;
	if (druck > 0.0) {
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 weg = w0.xz - player_pos.xz;
		float nah = 1.0 - smoothstep(0.10, 0.75, length(weg));
		nah *= smoothstep(0.02, 0.30, VERTEX.y) * step(abs(w0.y - player_pos.y), 1.6);
		vec3 stoss = vec3(normalize(weg + vec2(0.001)) * nah * druck, -nah * druck * 0.75).xzy;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * stoss;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR;
	w2 = UV2;
	vec3 hn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	hoch = hn.y / max(length(hn), 0.0001);
}

void fragment() {
	vec4 t = texture(farbe_t, UV);
	if (t.a < schwelle || (!IN_SHADOW_PASS && ausgeblendet(wpos, FRAGCOORD.xy))) discard;
	vec3 c = HINTED(t.rgb);
	float gelb = smoothstep(0.80, 1.05, c.r / max(c.g, 0.001)) * smoothstep(0.25, 0.45, (c.g - c.b) / max(c.g, 0.001)) * gelb_weg;
	c = mix(c, c.g * vec3(0.34, 0.66, 0.13), gelb);
	c = mix(c, dot(c, vec3(0.35, 0.55, 0.10)) * umfaerben, umfaerben_k);
	float lum = dot(c, vec3(0.35, 0.55, 0.10));
	c = mix(c, lum * vec3(0.42, 0.36, 0.34), kohle);
	c *= mix(vec3(1.0), ton2, vc.g) * ton * (0.86 + 0.28 * vc.b);
	vec3 n = texture(normal_t, UV).rgb;
	float ao = vc.r;
	if (schnee > 0.0) {
		float s = schnee * smoothstep(-0.25, 0.45, hoch + (vc.g - 0.5) * 0.9 + (lum - 0.08) * 2.0);
		c = mix(c * vec3(0.80, 0.92, 1.05), vec3(0.60, 0.67, 0.76) * (0.62 + lum * 2.2) * (0.80 + 0.35 * vc.g), s);
	}
	ALBEDO = OUT(c * mix(0.75, 1.12, ao));
	// Die Normale zeigt aus der Krone heraus und gilt für beide Blattseiten (die Rückseite kippt nur leicht)
	vec2 nm = (n.rg * 2.0 - 1.0) * 0.8;
	vec3 aus = NORMAL / max(length(NORMAL), 0.0001) * (FRONT_FACING ? 1.0 : -1.0);
	NORMAL = normalize(TANGENT * nm.x + BINORMAL * nm.y + aus * sqrt(max(0.05, 1.0 - dot(nm, nm))));
	if (!(dot(NORMAL, NORMAL) > 0.5)) NORMAL = VIEW;            // ungültig (winziges Blatt): sonst bläht der Leuchteffekt den Punkt auf
	ROUGHNESS = clamp(n.b * 1.15, 0.48, 1.0);
	SPECULAR = 0.28 * ao;
	AO = mix(0.50, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = c * vec3(1.25, 1.30, 0.55) * durch * ao;
	if (licht > 0.0) {
		float puls = 0.72 + 0.28 * sin(TIME * 0.9 + vc.b * 40.0 + w2.y * 6.0);
		float k;
		if (licht_art == 0) {
			k = pow(max(w2.x, 0.0), 4.0) * smoothstep(0.02, 0.16, lum) + 0.03;
		} else if (licht_art == 1) {
			k = smoothstep(0.07, 0.17, lum);
		} else if (licht_art == 2) {
			// Perlen: laufen langsam die Ranke hinab, unten dichter
			float weg = (1.0 - vc.a) * 26.0 - TIME * 0.35 + w2.y * 50.0;
			float z = fract(sin(floor(weg) * 12.9898 + floor(w2.y * 977.0)) * 43758.5453);
			k = smoothstep(0.42, 0.05, abs(fract(weg) - 0.5)) * step(0.74 - 0.34 * (1.0 - vc.a), z) * smoothstep(0.03, 0.12, lum) * 2.0 + 0.03;
		} else {
			k = (0.10 + 0.90 * pow(max(w2.x, 0.0), 3.0)) * smoothstep(0.55, 0.95, fract(w2.y * 7.31 + vc.g * 3.1)) * smoothstep(0.01, 0.07, lum);
		}
		EMISSION = OUT(licht_f * k * licht * puls * mix(licht_tag, 1.7, night));
	}
}
