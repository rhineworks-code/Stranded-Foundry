shader_type canvas_item;
// Der Rhein fließt von oben nach unten ein und bleibt in Bewegung
uniform float reveal = 0.0;
uniform float boost = 0.0;
void fragment() {
	vec2 uv = UV;
	uv.x += sin(uv.y * 9.0 - TIME * 2.2) * 0.0035;
	vec4 t = texture(TEXTURE, uv);
	float front = reveal * 1.15 - 0.06;
	float a = smoothstep(front + 0.02, front - 0.02, uv.y);
	float w = sin(uv.y * 26.0 - TIME * 6.0 + uv.x * 14.0) * 0.5 + 0.5;
	float w2 = sin(uv.y * 61.0 - TIME * 9.5 - uv.x * 30.0) * 0.5 + 0.5;
	vec3 c = t.rgb * (0.86 + 0.26 * w) + vec3(0.55, 0.85, 1.0) * pow(w * w2, 5.0) * 0.55;
	float head = exp(-pow((uv.y - front) * 16.0, 2.0)) * step(reveal, 0.999);
	c += vec3(0.7, 0.95, 1.0) * (head * 1.6 + boost);
	COLOR = vec4(c, t.a * a) * COLOR;
}
