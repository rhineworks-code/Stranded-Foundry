shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap;
#include "res://scripts/view3d/colorspace.gdshaderinc"
#include "res://scripts/view3d/wind.gdshaderinc"
// Zweige aus Blattkarten. COLOR.r = Verschattung in der Krone, COLOR.g = Zufall, COLOR.b = Instanzton.
// Ast- und Blattbewegung aus dem Windfeld, dazu Flattern an den Blattspitzen.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec3 tint = vec3(1.0);
uniform vec3 alt = vec3(1.0);              // Farbabweichung einzelner Zweige
uniform vec3 through = vec3(0.45, 0.60, 0.22);
uniform float glow = 0.0;
uniform float stiff = 1.0;
uniform float flutter = 1.0;
uniform vec3 player_pos = vec3(-1000.0);
uniform float fade_r = 0.0;
varying vec3 wpos;
varying vec4 vc;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float tipk = 1.0 - UV.y;
	vec3 o = wind_offset(VERTEX, origin, stiff);
	o += NORMAL * sin(TIME * 5.3 + VERTEX.x * 7.0 + VERTEX.y * 9.0 + VERTEX.z * 5.0) * 0.020 * tipk * flutter * min(wind, 2.0);
	o.y += sin(TIME * 3.1 + VERTEX.z * 6.0 + COLOR.g * 20.0) * 0.022 * tipk * flutter * wind;
	VERTEX += o;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = COLOR;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	vec3 c = HINTED(t.rgb);
	float a = t.a;
	if (fade_r > 0.0) {
		float f = smoothstep(fade_r * 0.55, fade_r, length(wpos.xz - player_pos.xz));
		float dither = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (wpos.y > player_pos.y + 0.9 && f < dither) a = 0.0;
	}
	float ao = vc.r;
	c *= mix(vec3(1.0), alt, vc.g) * tint * mix(0.30, 1.12, ao) * (0.85 + 0.3 * vc.b);
	ALBEDO = OUT(c);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, ao);
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = c * through * 2.2 * ao;
	if (glow > 0.0) EMISSION = OUT(HINTED(texture(glow_tex, UV).rgb) * glow);
	if (!FRONT_FACING) NORMAL = normalize(mix(NORMAL, -NORMAL, 0.35));
}
