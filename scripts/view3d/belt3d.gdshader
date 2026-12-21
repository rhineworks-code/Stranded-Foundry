shader_type spatial;
render_mode cull_disabled;
// Förderband-Oberfläche: animierter Sprite-Bogen (16 Bilder nebeneinander).

uniform sampler2D sheet : source_color, filter_linear_mipmap;
uniform float speed = 2.0;

void fragment() {
	float frame = floor(mod(TIME * 32.0 * speed, 16.0));
	vec2 uv = vec2((frame + clamp(UV.x, 0.01, 0.99)) / 16.0, UV.y);
	vec4 c = texture(sheet, uv);
	if (c.a < 0.4) {
		discard;
	}
	// Stil 2100: Chevrons leuchten leicht (helle, gesättigte Pixel)
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float marker = smoothstep(0.82, 0.92, mx) * smoothstep(0.35, 0.55, mx - mn);
	ALBEDO = c.rgb;
	EMISSION = c.rgb * marker * 1.4;
	ROUGHNESS = 0.5;
	METALLIC = 0.3;
}
