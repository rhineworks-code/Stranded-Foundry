shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Alterung über den Maschinen: Staub von unten, Ruß und Rostläufer. k = Abnutzung 0..1.
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform float k = 0.0;
uniform bool fest = false;      // bewegte Teile: Das Muster haftet am Teil, sonst wandert es beim Drehen über das Blech
uniform vec3 dust = vec3(0.20, 0.15, 0.10);
varying vec3 op;
varying vec3 on;
void vertex() {
	op = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 q = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (fest) {
		vec3 m = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		op = VERTEX * m + vec3(3.7, 1.3, 7.1);
		q = NORMAL;
	}
	float ql = length(q);
	on = ql > 0.0001 ? q / ql : vec3(0.0, 1.0, 0.0);
	if (ql > 0.0001) { VERTEX += NORMAL * 0.0012; }
}
void fragment() {
	vec3 w = pow(abs(on) + 0.001, vec3(3.0));
	w /= w.x + w.y + w.z;
	float a = texture(macro, op.zy * 0.33).r * w.x + texture(macro, op.xz * 0.33).r * w.y + texture(macro, op.xy * 0.33).r * w.z;
	float b = texture(macro, op.zy * 1.35).g * w.x + texture(macro, op.xz * 1.35).g * w.y + texture(macro, op.xy * 1.35).g * w.z;
	// Läufer: senkrecht gestreckt
	float s = texture(macro, vec2((op.x + op.z) * 1.6, op.y * 0.16)).b * (1.0 - w.y);
	float d = smoothstep(0.62 - k * 0.22, 0.86 - k * 0.20, a * 0.55 + b * 0.35 + w.y * 0.16 * step(0.0, on.y));
	float r = smoothstep(0.70 - k * 0.20, 0.84 - k * 0.16, a * 0.40 + s * 0.55 + b * 0.10);
	vec3 rust = mix(vec3(0.20, 0.060, 0.018), vec3(0.42, 0.155, 0.045), b);
	vec3 col = mix(dust * mix(0.6, 1.2, b), rust, r);
	float al = max(d * 0.62, r * 0.88) * smoothstep(0.02, 0.45, k);
	ALBEDO = OUT(col);
	ALPHA = clamp(al, 0.0, 0.92);
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
