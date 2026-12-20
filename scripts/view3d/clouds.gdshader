shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
// Wolkendecke über unerforschtem Gebiet; fog_tex: 1 = aufgedeckt (je Chunk, weich gefiltert).

uniform sampler2D fog_tex : filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 map_size = vec2(768.0, 768.0);
uniform float chunk = 16.0;
uniform float light = 1.0;

void fragment() {
	vec2 tp = UV * map_size;
	vec2 warp = (texture(noise, tp / 70.0 + vec2(TIME * 0.004, 0.0)).rg - 0.5) * 14.0;
	float fv = texture(fog_tex, (tp + warp) / map_size).r;
	float n1 = texture(noise, tp / 48.0 + vec2(TIME * 0.006, TIME * 0.003)).b;
	float n2 = texture(noise, tp / 15.0 - vec2(TIME * 0.011, TIME * 0.004)).g;
	float cover = 1.0 - smoothstep(0.32, 0.72, fv + (n1 - 0.5) * 0.45 + (n2 - 0.5) * 0.15);
	vec3 dark = vec3(0.10, 0.12, 0.15);
	vec3 lite = vec3(0.50, 0.54, 0.60);
	vec3 c = mix(dark, lite, clamp(n1 * 0.8 + n2 * 0.45 - 0.15, 0.0, 1.0));
	// Rand der Wolken heller
	c += vec3(0.18) * smoothstep(0.35, 0.9, 1.0 - cover) * cover;
	ALBEDO = c * light;
	ALPHA = cover * 0.97;
}
