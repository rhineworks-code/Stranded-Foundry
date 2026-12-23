shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Triebwerksstrahl: heller Kern, Stoßdiamanten, flackernder Rand. UV.y = 0 an der Düse, 1 am Ende
uniform float power = 1.0;
uniform vec3 tone = vec3(0.35, 0.55, 1.0);
uniform float seed = 0.0;
varying vec3 vp;
void vertex() {
	float t = UV.y;
	VERTEX.x *= power * (0.95 + 0.05 * sin(TIME * 47.0 + seed * 9.0));
	VERTEX.yz *= 1.0 + 0.05 * sin(TIME * 63.0 + t * 30.0 + seed);
}
void fragment() {
	float t = clamp(UV.y, 0.0, 1.0);          // Kantenglättung rechnet knapp über den Rand hinaus, pow() braucht aber Werte >= 0
	float f = clamp(abs(dot(normalize(NORMAL + vec3(0.0, 0.0, 1e-5)), normalize(VIEW))), 0.0, 1.0);
	float core = pow(f, 3.0) * exp(-t * 3.2);
	float dia = pow(0.5 + 0.5 * cos(t * 46.0 - 0.6), 5.0) * exp(-t * 4.5) * pow(f, 2.0);
	float body = pow(f, 1.6) * pow(1.0 - t, 2.2);
	ALBEDO = (tone * tone * body * 0.55 + vec3(0.70, 0.84, 1.0) * core * 0.85 + vec3(0.75, 0.75, 1.0) * dia * 1.1) * min(power * 1.4, 1.0) * (1.0 - smoothstep(0.85, 1.0, t));
}
