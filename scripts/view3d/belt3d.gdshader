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
	// Stil 2100: dunkles Magnetschwebeband, Markierungen leuchten cyan
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float marker = clamp((c.r + c.g - 2.0 * c.b) * 2.0 - 0.6, 0.0, 1.0);
	vec3 base = vec3(lum) * vec3(0.55, 0.6, 0.68) * 0.85;
	ALBEDO = mix(base, vec3(0.05, 0.25, 0.35), marker);
	EMISSION = vec3(0.3, 0.88, 1.0) * marker * 1.6;
	ROUGHNESS = 0.4;
	METALLIC = 0.5;
}
