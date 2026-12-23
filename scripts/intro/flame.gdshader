shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Offenes Feuer: aufsteigende, zerrissene Flammenzungen; die Fläche dreht sich um die Hochachse zur Kamera
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float seed = 0.0;
void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 f = INV_VIEW_MATRIX[3].xyz - c;
	f = normalize(vec3(f.x, 0.0, f.z) + vec3(1e-5));
	vec3 r = vec3(f.z, 0.0, -f.x);
	vec3 w = c + r * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 uv = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 0.62 + seed * 7.0;
	float w1 = texture(noise_tex, vec2(uv.x * 0.20 + seed, uv.y * 0.16 - t * 0.34)).r - 0.5;
	float w2 = texture(noise_tex, vec2(uv.x * 0.52 + seed * 1.7, uv.y * 0.36 - t * 0.71)).g - 0.5;
	uv.x += (w1 * 0.62 + w2 * 0.30) * smoothstep(0.02, 0.75, uv.y);
	// drei Zungen, die unabhängig hochschlagen
	float f = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float hh = 0.55 + 0.45 * texture(noise_tex, vec2(k * 0.37 + seed * 0.3, t * (0.11 + 0.03 * k))).b * 1.6 - 0.12 * k;
		float x0 = (k - 1.0) * 0.17 + 0.05 * sin(t * (2.1 + k) + k * 2.0);
		float y = uv.y / hh;
		float br = 0.20 * pow(max(1.0 - y, 0.0), 0.72) * smoothstep(-0.10, 0.16, y + 0.05);
		f = max(f, 1.0 - abs(uv.x - x0) / max(br, 0.001));
	}
	f = clamp(f, 0.0, 1.0);
	float n = texture(noise_tex, vec2(uv.x * 0.9 + seed, uv.y * 0.55 - t * 1.05)).g * 0.6 + texture(noise_tex, vec2(uv.x * 2.1, uv.y * 1.2 - t * 1.7 + seed)).r * 0.4;
	float d = smoothstep(0.0, 0.62, f * 1.25 - (1.0 - n) * (0.42 + 0.75 * uv.y));
	d *= smoothstep(0.0, 0.07, uv.y);
	vec3 c = mix(vec3(0.42, 0.028, 0.002), vec3(1.05, 0.23, 0.018), smoothstep(0.05, 0.50, d));
	c = mix(c, vec3(1.50, 0.62, 0.13), smoothstep(0.45, 0.95, d) * (1.0 - uv.y * 0.65));
	// weicher Übergang, wo die Flamme in Teile eintaucht
	float z = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
#endif
	float soft = clamp((VERTEX.z - v.z / v.w) / 0.18, 0.0, 1.0);
	ALBEDO = c * d * soft;
	ALPHA = clamp(d * 1.2, 0.0, 1.0) * soft;
}
