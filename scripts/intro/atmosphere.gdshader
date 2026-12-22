shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// leuchtender Saum der Lufthülle: Helligkeit nach dem kleinsten Abstand des Sehstrahls zum Planeten
uniform float radius = 900.0;
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
varying vec3 wp;
varying vec3 ctr;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ctr = MODEL_MATRIX[3].xyz; }
void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD - ctr;
	vec3 rd = normalize(wp - CAMERA_POSITION_WORLD);
	float tca = -dot(ro, rd);
	vec3 q = ro + rd * max(tca, 0.0);
	float b = length(q);
	float a = (b - radius) / radius;
	float dens = exp(-max(a, 0.0) * 75.0) * 0.85 + exp(-max(a, 0.0) * 260.0) * 1.1;
	float mu = dot(normalize(q), normalize(sun_dir));
	float day = smoothstep(-0.25, 0.30, mu);
	vec3 col = mix(vec3(1.0, 0.36, 0.12), vec3(0.24, 0.52, 1.0), smoothstep(-0.10, 0.28, mu));
	ALBEDO = OUT(col * dens * day * 1.25);
}
