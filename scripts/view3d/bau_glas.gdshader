shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/bau_schnitt.gdshaderinc"
// Glas der Fenster, Dächer und Geländer
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec4 geist = vec4(0.0);
varying vec3 wp;
varying flat vec4 inst;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inst = INSTANCE_CUSTOM;
}

void fragment() {
	if (weggeschnitten(wp, inst.a, FRAGCOORD.xy)) discard;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	float s = texture(macro, vec2(wp.x + wp.z, wp.y) * 0.21).r;
	ALBEDO = OUT(mix(vec3(0.10, 0.17, 0.19), geist.rgb, geist.a));
	NORMAL = n;
	ROUGHNESS = mix(0.04, 0.16, s);
	METALLIC = 0.0;
	SPECULAR = 0.75;
	ALPHA = mix(clamp(0.16 + fr * 0.55 + smoothstep(0.55, 0.9, s) * 0.10, 0.0, 0.85), 0.45, geist.a);
}
