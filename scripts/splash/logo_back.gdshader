shader_type canvas_item;
// Hintergrund: dunkler Stahlton, oben blaues Flusslicht, unten blauer Schein, dazu feine Körnung gegen Streifen
uniform float k = 0.0;
uniform float pulse = 0.0;
uniform float aspect = 1.7777;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.46)) * vec2(aspect, 1.0);
	float r = length(p);
	float s = n(p * 3.0 + vec2(TIME * 0.10, -TIME * 0.05)) * 0.6 + n(p * 7.0 - vec2(0.0, TIME * 0.12)) * 0.4;
	vec3 c = vec3(0.012, 0.015, 0.024);
	c += vec3(0.020, 0.090, 0.140) * exp(-r * r * 5.5) * (0.65 + 0.7 * s) * k;
	c += vec3(0.010, 0.050, 0.110) * exp(-pow((UV.y - 1.08) * 3.4, 2.0)) * (0.4 + 0.9 * s) * k;
	c += vec3(0.30, 0.55, 0.70) * exp(-r * r * 16.0) * pulse;
	c += (h(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.010;
	COLOR = vec4(c, 1.0);
}
