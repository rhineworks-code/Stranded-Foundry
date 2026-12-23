shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Riesenpilze: COLOR.r = Teil (0 Stiel, 0.5 Lamellen, 1 Hut), UV = (Winkel, Radiusanteil bzw. Stielhöhe).
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec3 cap = vec3(0.1, 0.36, 0.42);
uniform vec3 cap2 = vec3(0.36, 0.10, 0.44);
uniform vec3 glow = vec3(0.05, 0.95, 0.75);
uniform float dots = 1.0;
uniform float night = 0.0;
uniform vec3 player_pos = vec3(-1000.0);
uniform float fade_r = 0.0;
varying vec3 op;
varying vec3 wpos;
varying vec4 vc;
void vertex() {
	op = VERTEX;
	vc = COLOR;
	VERTEX += wind_offset(VERTEX, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 2.6);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (fade_r > 0.0 && wpos.y > player_pos.y + 0.9) {
		float f = smoothstep(fade_r * 0.55, fade_r, length(wpos.xz - player_pos.xz));
		if (f < fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453)) discard;
	}
	float part = vc.r;
	vec3 mac = texture(macro, op.xz * 0.23 + op.y * 0.11).rgb;
	vec3 mf = texture(macro, op.xz * 0.9 + op.y * 0.31).rgb;
	float pulse = 0.75 + 0.25 * sin(TIME * 0.9 + vc.b * 40.0);
	vec3 col; vec3 em = vec3(0.0); float rough = 0.55; vec3 through = vec3(0.0);
	if (part < 0.25) {
		// Stiel: faserig, unten dunkel
		float fib = texture(macro, vec2(UV.x * 1.5, op.y * 0.05)).g * 0.6 + texture(macro, vec2(UV.x * 5.0, op.y * 0.12)).r * 0.4;
		col = mix(vec3(0.34, 0.31, 0.33), vec3(0.70, 0.64, 0.60), smoothstep(0.3, 0.7, fib)) * mix(0.45, 1.0, smoothstep(0.0, 0.35, UV.y));
		col = mix(col, cap * 0.9, smoothstep(0.72, 1.0, UV.y) * 0.45);
		em = glow * smoothstep(0.35, 0.0, UV.y) * smoothstep(0.55, 0.75, mf.r) * 0.25;
		rough = 0.8;
	} else if (part < 0.75) {
		// Lamellen: strahlenförmig, leuchten von innen
		float ray = abs(fract(UV.x * 46.0) - 0.5) * 2.0;
		col = mix(cap * 0.35 + 0.05, vec3(0.62, 0.55, 0.56), ray) * 0.75;
		em = glow * (0.10 + 0.55 * pow(ray, 2.0)) * (0.35 + 0.65 * UV.y) * (0.25 + 0.75 * night) * pulse;
		rough = 0.9;
	} else {
		float ringy = smoothstep(0.35, 0.65, mac.r + (UV.y - 0.5) * 0.5);
		col = mix(cap2, cap, ringy) * mix(0.72, 1.18, mf.g);
		col = mix(col, col * 1.6 + 0.03, smoothstep(0.90, 1.0, UV.y));
		float warts = smoothstep(0.66, 0.74, texture(macro, op.xz * 0.55).b) * dots;
		col = mix(col, vec3(0.62, 0.66, 0.62), warts * 0.55);
		em = glow * (warts * 0.55 + smoothstep(0.93, 1.0, UV.y) * 0.45) * (0.10 + 0.90 * night) * pulse;
		rough = mix(0.32, 0.6, mf.r);
		through = col * 0.8;
	}
	ALBEDO = OUT(col * (0.85 + 0.3 * vc.b));
	ROUGHNESS = rough;
	SPECULAR = 0.45;
	BACKLIGHT = through;
	EMISSION = OUT(em * 1.5);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
