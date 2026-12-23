shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Bildschirm im Cockpit: gezeichnete Anzeige, Einschalten, Zeilenversatz, Flackern; einer hat einen Sprung
uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D scheibe : filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform int nr = 0;
uniform float life = 1.0;
uniform float blick = 0.0;         // Tageslicht auf dem Glas
float h1(float x) { return fract(sin(x * 91.17) * 43758.55); }
void fragment() {
	float k = float(nr);
	vec2 u = UV;
	float t = TIME + k * 7.3;
	float st = nr == 3 || nr == 0 ? 1.0 : 0.35;
	float sch = step(0.955, h1(floor(t * 7.0) + k)) * st;                       // kurze Störung
	float z = floor(u.y * 46.0);
	u.x += sch * (h1(z + floor(t * 24.0)) - 0.5) * 0.16 * step(0.5, h1(z * 1.7 + floor(t * 24.0)));
	u.y += step(0.985, h1(floor(t * 2.3) + k * 3.0)) * 0.06 * st;
	vec2 cell = vec2(float(nr % 2), float(nr / 2));
	vec2 q = (cell + clamp(u, 0.002, 0.998)) / vec2(2.0, 3.0);
	vec3 c = vec3(HINTED(texture(bild, q + vec2(0.0011 * (0.3 + sch * 3.0), 0.0)).rgb).r, HINTED(texture(bild, q).rgb).g, HINTED(texture(bild, q - vec2(0.0011 * (0.3 + sch * 3.0), 0.0)).rgb).b);
	// Einschalten: Zeile für Zeile, davor kurzes Rauschen
	float an = smoothstep(0.0, 0.55, life - u.y * 0.45);
	float rau = texture(noise_tex, UV * vec2(3.0, 2.0) + vec2(h1(floor(t * 30.0)), h1(floor(t * 30.0) + 5.0))).r;
	c = mix(vec3(0.05, 0.07, 0.08) * rau, c, an) * smoothstep(0.02, 0.12, life);
	c *= 0.90 + 0.10 * sin(t * 47.0) * st;
	c *= mix(1.0, 0.86 + 0.14 * sin(UV.y * 1632.0), clamp(1.0 - fwidth(UV.y) * 700.0, 0.0, 1.0));
	c *= 1.0 - 0.35 * pow(length(UV - 0.5) * 1.35, 3.0);
	float riss = 0.0;
	if (nr == 1) {                    // Sprung im Glas, dahinter tote Zeilen
		vec2 s = texture(scheibe, vec2(0.1333, 0.80) + (UV - vec2(0.70, 0.26)) * vec2(0.16, 0.17)).rb;
		riss = s.x;
		c *= 1.0 - 0.55 * step(0.86, s.y);
		c = mix(c, c.brg * 1.4, step(0.92, fract(s.y * 7.0)));
	}
	vec3 g = vec3(0.010, 0.012, 0.014) + blick * vec3(0.045, 0.050, 0.060) * (0.4 + 0.6 * smoothstep(1.2, 0.0, UV.x + UV.y));
	ALBEDO = OUT(c * 1.55 + g + riss * vec3(0.30, 0.33, 0.36));
}
