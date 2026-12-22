shader_type canvas_item;
// Filmlook: Farbsäume am Rand, Vignette, Korn, Linsenlicht der Sonne, roter Alarmrand
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 sun_uv = vec2(-1.0);
uniform float sun_vis = 0.0;
uniform float alarm = 0.0;
uniform float shock = 0.0;
uniform float aspect = 1.78;
float hs(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float disc(vec2 uv, vec2 c, float r, float soft) { return smoothstep(r, r * soft, length((uv - c) * vec2(aspect, 1.0))); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 o = c * r2 * (0.010 + shock * 0.05);
	vec3 col = vec3(texture(screen, uv + o).r, texture(screen, uv).g, texture(screen, uv - o).b);
	if (sun_vis > 0.001) {
		vec2 d = (uv - sun_uv) * vec2(aspect, 1.0);
		float streak = exp(-abs(d.y) * 210.0) * exp(-abs(d.x) * 2.6);
		vec3 fl = vec3(0.35, 0.60, 1.0) * streak * 0.55;
		fl += vec3(1.0, 0.75, 0.50) * exp(-length(d) * 5.5) * 0.30;
		vec2 ax = vec2(0.5) - sun_uv;
		fl += vec3(0.30, 0.65, 0.50) * disc(uv, sun_uv + ax * 1.35, 0.055, 0.85) * 0.055;
		fl += vec3(0.65, 0.40, 0.85) * disc(uv, sun_uv + ax * 1.70, 0.095, 0.90) * 0.040;
		fl += vec3(1.00, 0.55, 0.25) * disc(uv, sun_uv + ax * 0.62, 0.022, 0.70) * 0.080;
		fl += vec3(0.35, 0.50, 1.00) * disc(uv, sun_uv + ax * 2.15, 0.160, 0.93) * 0.032;
		col += fl * sun_vis;
	}
	col += vec3(1.0, 0.06, 0.03) * alarm * smoothstep(0.12, 0.5, r2);
	col *= 1.0 - smoothstep(0.16, 0.62, r2) * 0.55;
	col += (hs(uv * 913.0 + fract(TIME) * 61.0) - 0.5) * 0.022;
	COLOR = vec4(col, 1.0);
}
