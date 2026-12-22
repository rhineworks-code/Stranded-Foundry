shader_type sky;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Weltraum: gerechneter Nebel (nebula.jpg), scharfe Sterne in drei Größen, Sonne mit Korona. site = 1: Abendhimmel am Absturzort.
uniform sampler2D nebula : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(0.6, 0.2, -0.7);
uniform float glow = 1.0;
uniform float site = 0.0;

float h13(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

vec3 stars(vec3 d, float n, float thr, float size) {
	vec3 a = abs(d);
	float m = max(a.x, max(a.y, a.z));
	float face = m == a.x ? 0.0 : (m == a.y ? 1.0 : 2.0);
	vec2 uv = (face == 0.0 ? d.yz : (face == 1.0 ? d.xz : d.xy)) / m;
	if (dot(d, vec3(face == 0.0 ? 1.0 : 0.0, face == 1.0 ? 1.0 : 0.0, face == 2.0 ? 1.0 : 0.0)) < 0.0) face += 3.0;
	vec2 g = uv * n;
	vec2 c = floor(g);
	float r = h13(vec3(c, face * 17.0 + n));
	if (r < thr) return vec3(0.0);
	vec2 o = vec2(h13(vec3(c, face + 41.0)), h13(vec3(c, face + 83.0))) * 0.6 + 0.2;
	float px = max(length(fwidth(d)) * n, 0.0001);
	float dist = length(fract(g) - o);
	float s = max(size, 0.8 * px);
	float b = exp(-dist * dist / (s * s)) * min(1.0, size * size / (s * s) * 3.0);
	float t = h13(vec3(c, face + 7.0));
	vec3 col = mix(vec3(1.0, 0.72, 0.48), vec3(0.62, 0.78, 1.0), t);
	return col * b * (0.3 + 3.5 * pow((r - thr) / (1.0 - thr), 4.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.z, d.x) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = vec3(0.0);
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	if (site < 0.5) {
		vec3 n = cs_lin(textureLod(nebula, uv, 0.0).rgb);
		float l = dot(n, vec3(0.33));
		col = mix(vec3(l), n, 1.5) * smoothstep(0.012, 0.42, l) * 0.85;
		if (!AT_CUBEMAP_PASS) {
			col += stars(d, 420.0, 0.972, 0.08) * 0.55 + stars(d, 170.0, 0.982, 0.065) * 1.1 + stars(d, 46.0, 0.986, 0.035) * 4.0;
		}
		col += vec3(1.0, 0.80, 0.58) * (pow(sd, 380.0) * 1.1 + pow(sd, 40.0) * 0.14) * glow;
		col += vec3(1.0, 0.95, 0.88) * smoothstep(0.99955, 0.9998, sd) * 26.0 * glow;
	} else {
		float y = max(d.y, 0.0);
		vec3 zen = vec3(0.035, 0.060, 0.135);
		vec3 hor = mix(vec3(0.16, 0.17, 0.26), vec3(0.95, 0.36, 0.12), pow(max(dot(normalize(d.xz), normalize(sun_dir.xz)), 0.0), 2.2));
		col = mix(hor, zen, pow(1.0 - exp(-y * 4.6), 0.8));
		col += vec3(1.0, 0.45, 0.16) * (pow(sd, 12.0) * 0.55 + pow(sd, 160.0) * 1.6);
		// Zirren im Abendlicht
		if (d.y > 0.015) {
			vec2 cu = d.xz / (d.y + 0.10) * 0.050;
			float c = texture(nebula, cu * vec2(0.7, 1.7) + vec2(0.13, 0.27)).r * 0.6 + texture(nebula, cu * vec2(2.3, 4.1) + vec2(0.4, 0.1)).r * 0.4;
			c = smoothstep(0.24, 0.62, c) * smoothstep(0.015, 0.16, d.y);
			col = mix(col, mix(vec3(0.13, 0.11, 0.17), vec3(1.5, 0.52, 0.26), pow(sd, 1.6) * 0.9 + 0.08), c * 0.75);
		}
		if (!AT_CUBEMAP_PASS) col += (stars(d, 170.0, 0.965, 0.075) + stars(d, 46.0, 0.975, 0.045) * 2.0) * smoothstep(0.12, 0.6, d.y) * 0.8;
	}
	COLOR = OUT(col);
}
