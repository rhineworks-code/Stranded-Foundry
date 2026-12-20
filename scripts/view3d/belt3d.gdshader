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
	ALBEDO = c.rgb;
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
}
