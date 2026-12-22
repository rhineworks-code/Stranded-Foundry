shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scripts/view3d/colorspace.gdshaderinc"
uniform sampler2D albedo_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D data_map : filter_linear_mipmap_anisotropic, repeat_enable;     // r = Höhe, g = Wolken, b = Wasser
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
varying vec3 on;
varying vec3 wn;
void vertex() { on = NORMAL; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }

float h(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 n = normalize(on);
	vec2 uv = vec2(atan(n.z, n.x) / TAU + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
	vec2 dx = dFdx(uv); vec2 dy = dFdy(uv);
	if (abs(dx.x) > 0.5) dx.x = 0.0;
	if (abs(dy.x) > 0.5) dy.x = 0.0;
	vec3 col = cs_lin(textureGrad(albedo_map, uv, dx, dy).rgb);
	vec3 d = textureGrad(data_map, uv, dx, dy).rgb;
	vec3 nn = normalize(wn);
	vec3 L = normalize(sun_dir);
	float mu = dot(nn, L);
	// feine Struktur, wenn die Kamera nah ist
	float det = vn(n * 900.0) * 0.5 + vn(n * 2100.0) * 0.3 + vn(n * 4700.0) * 0.2;
	col *= mix(0.72 + 0.56 * det, 1.0, d.b);
	// Relief aus der Höhe
	vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-5, 0.0, 0.0));
	vec3 north = cross(n, east);
	vec2 e = vec2(1.0 / 4096.0, 1.0 / 2048.0) * 1.5;
	float hx = textureGrad(data_map, uv + vec2(e.x, 0.0), dx, dy).r - textureGrad(data_map, uv - vec2(e.x, 0.0), dx, dy).r;
	float hy = textureGrad(data_map, uv + vec2(0.0, e.y), dx, dy).r - textureGrad(data_map, uv - vec2(0.0, e.y), dx, dy).r;
	vec3 tn = normalize(n + (east * hx + north * hy) * 1.7 * (1.0 - d.b));
	// Wolken mit weichem Schatten auf dem Boden
	vec2 cu = uv + vec2(TIME * 0.00012, 0.0);
	float fr = (vn(n * 1300.0) * 0.6 + vn(n * 3100.0) * 0.4 - 0.5) * 0.45;
	float c = clamp(textureGrad(data_map, cu, dx, dy).g, 0.0, 1.0);
	c = clamp(c + fr * smoothstep(0.02, 0.3, c) * (1.0 - c), 0.0, 1.0);
	float sh = textureGrad(data_map, cu + vec2(0.0012, 0.0008), dx, dy).g;
	col *= 1.0 - 0.6 * sh * (1.0 - c);
	col = mix(col, vec3(0.88, 0.90, 0.93), c);
	col *= mix(vec3(1.0), vec3(1.0, 0.50, 0.24), smoothstep(0.30, 0.0, mu) * 0.85);      // Dämmerung
	ALBEDO = OUT(col);
	ROUGHNESS = mix(mix(0.95, 0.32, d.b), 1.0, c);
	SPECULAR = mix(0.1, 0.5, d.b * (1.0 - c));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(mix(tn, n, c * 0.8), 0.0)).xyz);
	// Dunst über der Tagseite, zum Rand hin dichter
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float rim = pow(1.0 - max(dot(nn, V), 0.0), 2.6);
	float day = smoothstep(-0.18, 0.35, mu);
	EMISSION = OUT(mix(vec3(0.95, 0.38, 0.16), vec3(0.20, 0.46, 0.95), smoothstep(-0.05, 0.35, mu)) * (0.030 + rim * 0.95) * day);
}
