shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Laub-Karten (Alpha): Wind, Farbe pro Instanz, Durchlicht.
// Blendet Laub über der Spielfigur aus, damit man sie unter Bäumen sieht.

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 player_pos = vec3(-1000.0);
uniform float fade_r = 0.0;
varying float h;
varying vec3 wpos;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float w = max(VERTEX.y - 1.2, 0.0);
	float sway = sin(TIME * 1.2 + origin.x * 0.7 + origin.z * 0.5) * 0.025 + sin(TIME * 2.9 + origin.z + VERTEX.x * 2.0) * 0.012;
	VERTEX.x += sway * w;
	VERTEX.z += sway * 0.6 * w;
	// Blattflattern
	VERTEX += NORMAL * sin(TIME * 6.0 + VERTEX.x * 9.0 + VERTEX.y * 7.0) * 0.015;
	h = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float a = t.a;
	if (fade_r > 0.0) {
		float d = length(wpos.xz - player_pos.xz);
		float f = smoothstep(fade_r * 0.55, fade_r, d);
		// gerastert ausblenden, nur oberhalb der Figur
		float dither = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (wpos.y > player_pos.y + 0.9 && f < dither) {
			a = 0.0;
		}
	}
	ALBEDO = t.rgb * tint.rgb * COLOR.rgb;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.35, 0.42, 0.15) * COLOR.rgb;
}
