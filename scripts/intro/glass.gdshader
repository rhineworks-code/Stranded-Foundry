shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// geborstene Cockpitscheibe: Risse strahlen vom Einschlag aus, Staub und Ruß am Rand
uniform vec2 hit = vec2(0.62, 0.58);
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float n1(float x, float s) { float i = floor(x); float f = fract(x); return mix(h1(i + s), h1(i + 1.0 + s), f); }
float cracks(vec2 uv, vec2 c, float s, float amt) {
	vec2 d = (uv - c) * vec2(2.4, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x) / TAU + 0.5;
	float e = 0.0;
	float n = 13.0;
	float aw = a * n + (n1(r * 13.0, s) - 0.5) * 0.22;
	float k = floor(aw);
	float ln = abs(fract(aw) - 0.5) * r * TAU / n;
	float reach = 0.25 + 0.75 * h1(k + s * 3.0);
	e = max(e, smoothstep(0.0024, 0.0005, ln) * smoothstep(reach, reach * 0.6, r));
	for (int i = 1; i < 5; i++) {
		float rr = float(i) * 0.075 + (h1(float(i) * 7.0 + k + s) - 0.5) * 0.07;
		e = max(e, smoothstep(0.0022, 0.0005, abs(r - rr - (fract(aw) - 0.5) * 0.05 * (h1(k * 3.0 + s) - 0.5))) * step(h1(k + float(i) * 13.0 + s), 0.62));
	}
	e = max(e, smoothstep(0.05, 0.0, r) * 0.7);
	return e * amt;
}
void fragment() {
	float c = max(cracks(UV, hit, 1.0, 1.0), cracks(UV, vec2(0.18, 0.30), 21.0, 0.75));
	vec3 d = texture(dirt, UV * vec2(1.3, 0.6)).rgb;
	float edge = smoothstep(0.30, 0.0, UV.y) * 0.5 + smoothstep(0.12, 0.0, min(UV.x, 1.0 - UV.x)) * 0.5;
	float dust = smoothstep(0.35, 0.85, d.g * 0.7 + edge * 0.8) * 0.55 + d.r * 0.05;
	ALBEDO = mix(vec3(0.24, 0.15, 0.11), vec3(0.95, 0.93, 1.0), c);
	ALPHA = clamp(dust + c * 0.85 + 0.03, 0.0, 1.0);
	ROUGHNESS = 0.08;
	EMISSION = vec3(0.45, 0.36, 0.50) * c * 0.5;
}
