shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_mix;
#include "res://scripts/view3d/colorspace.gdshaderinc"

// Sandsturm: ein Rechteck über dem ganzen Bild. Je Bildpunkt läuft der Blick durch die staubige Luft und sammelt
// ein, was dort treibt (3D-Rauschen, das mit dem Wind zieht). Dazu Treibsand, der flach über den Boden schießt.
uniform sampler2D tiefe : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler3D staub : repeat_enable, filter_linear;                // R Ballen, G feine Wirbel
uniform sampler2D rausch : repeat_enable, filter_linear_mipmap;
uniform vec3 versatz;                   // Lage der Ansicht in der Welt
uniform float an = 0.0;
uniform vec2 wind = vec2(0.94, 0.34);   // Richtung am Boden, normiert
uniform float weg = 0.0;                // zurückgelegte Strecke (Kacheln)
uniform float zeit = 0.0;
uniform float boden = 0.0;              // Höhe bei der Figur
uniform float decke = 16.0;             // Dicke der Staubschicht
uniform float dichte = 0.10;
uniform float grob = 1.0;               // Größe der Schwaden; von weit oben größer, sonst flimmert es
uniform float fern = 110.0;
uniform int schritte = 10;
uniform bool schatten = true;
uniform vec3 hell = vec3(0.86, 0.66, 0.42);
uniform vec3 dunkel = vec3(0.40, 0.27, 0.16);
uniform vec3 lampe = vec3(0.0);         // Helmlampe bei Nacht
uniform vec3 sonne = vec3(0.4, 0.8, 0.3);
uniform float sand_boden = 1.0;
uniform sampler2D dach : filter_nearest, repeat_disable, hint_default_black;
uniform vec4 dach_lage = vec4(0.0, 0.0, 64.0, 0.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float unter_dach(vec3 p) {
	if (dach_lage.w < 0.5) {
		return 0.0;
	}
	vec2 t = (floor(p.xz) + 0.5 - dach_lage.xy) / dach_lage.z;
	if (t.x <= 0.0 || t.y <= 0.0 || t.x >= 1.0 || t.y >= 1.0) {
		return 0.0;
	}
	float h = textureLod(dach, t, 0.0).r;
	return h > 0.5 && p.y < h - 0.3 ? 1.0 : 0.0;
}

// in Windrichtung gestreckt, zieht mit dem Wind; oben schneller als unten, dadurch neigen sich die Schwaden
vec3 lage(vec3 p) {
	float h = max(p.y - boden, 0.0);
	vec2 quer = vec2(-wind.y, wind.x);
	return vec3(dot(p.xz, wind) - weg - h * 0.55, h, dot(p.xz, quer));
}

float ballen(vec3 q) {
	return textureLod(staub, vec3(q.x / (58.0 * grob), q.y / (26.0 * grob) - zeit * 0.010, q.z / (34.0 * grob)), 0.0).r;
}

float menge(vec3 q, float gr) {
	float fein = textureLod(staub, vec3((q.x - weg * 0.35) / (21.0 * grob), q.y / (11.0 * grob) - zeit * 0.05, q.z / (11.0 * grob)), 0.0).g;
	return smoothstep(0.50, 0.98, gr * 0.72 + fein * 0.30);
}

vec3 ort(vec2 uv, mat4 inv_p, mat4 inv_v) {
	float d = textureLod(tiefe, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_p * vec4(ndc, 1.0);
	return (inv_v * vec4(v.xyz / v.w, 1.0)).xyz - versatz;
}

// kleinerer der beiden Schritte: bleibt an Kanten auf derselben Fläche
vec3 schritt(vec3 a, vec3 m, vec3 b) {
	vec3 u = m - a;
	vec3 w = b - m;
	return dot(u, u) < dot(w, w) ? u : w;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD - versatz;
	vec3 ziel = ort(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 r = ziel - cam;
	float weit = length(r);
	r /= max(weit, 0.0001);
	bool himmel = textureLod(tiefe, SCREEN_UV, 0.0).r < 0.0000001;
	// Abschnitt des Blicks, der durch die Staubschicht geht
	float t0 = 0.0;
	float t1 = min(weit, fern);
	float oben = boden + decke;
	if (cam.y > oben) {
		t0 = r.y < -0.001 ? (oben - cam.y) / r.y : fern * 8.0;
		t1 = min(weit, t0 + fern);
	} else if (r.y > 0.001) {
		t1 = min(t1, (oben - cam.y) / r.y);
	}
	float durch = 1.0;                  // was vom Hintergrund noch durchkommt
	vec3 farbe = vec3(0.0);
	float gl = 0.5 + 0.5 * dot(r, sonne);
	vec3 licht = hell * (0.86 + 0.55 * pow(gl, 6.0));
	if (t1 > t0) {
		float lang = t1 - t0;
		float vorher = 0.0;
		float n = float(schritte);
		for (int i = 0; i < schritte; i++) {
			float a = (float(i) + 1.0) / n;
			float ende = lang * a * mix(a, 1.0, 0.35);          // nahe am Auge kleine Schritte
			float dt = ende - vorher;
			float t = t0 + vorher + dt * 0.5;
			vorher = ende;
			vec3 p = cam + r * t;
			if (unter_dach(p) > 0.5) {
				continue;
			}
			vec3 q = lage(p);
			float gr = ballen(q);
			float m = menge(q, gr);
			float hoch = exp(-q.y / (decke * 0.55)) * (1.0 - smoothstep(decke * 0.7, decke, q.y));
			float s = (m * 1.10 + 0.07) * hoch * dichte * an;
			float auf = 1.0 - exp(-s * dt);
			float sch = 1.0;
			if (schatten) {
				// Schwaden werfen Schatten auf sich selbst: zur Sonne hin dichter = dunkler
				float g2 = ballen(lage(p + sonne * 3.5));
				sch = clamp(0.62 + (gr - g2) * 1.7, 0.0, 1.0);
			}
			sch *= mix(1.0, 0.55, m * exp(-q.y * 0.22));
			vec3 c = mix(dunkel, licht, sch) + lampe * exp(-t * 0.22);
			farbe += durch * auf * c;
			durch *= 1.0 - auf;
		}
	}
	if (himmel) {                       // über der Schicht hängt feiner Staub bis in den Himmel
		float a = 0.88 * an * (1.0 - 0.25 * max(r.y, 0.0));
		farbe += durch * a * mix(dunkel, licht, 0.85);
		durch *= 1.0 - a;
	}
	// Treibsand: Schlangen aus Sand ziehen dicht über allem, was nach oben zeigt
	if (!himmel && weit < 150.0) {
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vec3 nx = schritt(ort(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX), ziel, ort(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX));
		vec3 ny = schritt(ort(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX), ziel, ort(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX, INV_VIEW_MATRIX));
		vec3 nn = normalize(cross(nx, ny) + vec3(0.0, 1e-9, 0.0));
		float flach = smoothstep(0.72, 0.95, abs(nn.y)) * (1.0 - smoothstep(70.0, 150.0, weit));
		if (flach > 0.01 && unter_dach(ziel + vec3(0.0, 0.1, 0.0)) < 0.5) {
			vec3 q = lage(ziel);
			float biegen = (textureLod(rausch, vec2(q.x / 90.0, q.z / 90.0), 4.0).r - 0.5) * 9.0;
			float x = dot(ziel.xz, wind);
			float lod = clamp(log2(weit / 14.0), 0.0, 5.0);
			float b1 = textureLod(rausch, vec2((x - weg * 1.7) / 95.0, (q.z + biegen) / 13.0), lod).r;
			float b2 = textureLod(rausch, vec2((x - weg * 2.3) / 44.0, (q.z + biegen * 1.2) / 5.0 + 0.4), max(lod, 0.8)).r;
			float boe = smoothstep(0.35, 0.85, ballen(q));
			float str = smoothstep(0.50, 0.74, b1 * 0.62 + b2 * 0.42) * (0.35 + 0.65 * boe);
			float a = an * sand_boden * flach * (str * 0.55 + 0.06);
			farbe += durch * a * mix(dunkel, licht, 0.72 + 0.25 * b2) ;
			durch *= 1.0 - a;
		}
	}
	float alpha = 1.0 - durch;
	ALBEDO = OUT(farbe / max(alpha, 0.0005));
	ALPHA = alpha;
}
