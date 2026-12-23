shader_type canvas_item;
// Schriftzug: wird von links nach rechts freigeschrieben, Lichtkante läuft voraus
uniform float reveal = 0.0;
uniform float sweep = -1.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float f = reveal * 1.2 - 0.08;
	float a = smoothstep(f + 0.03, f - 0.05, UV.x);
	float edge = exp(-pow((UV.x - f) * 26.0, 2.0)) * step(reveal, 0.999);
	float d = UV.x + UV.y * 0.15 - sweep;
	COLOR = vec4(t.rgb + vec3(0.6, 0.85, 1.0) * edge * 1.4 + exp(-d * d * 260.0) * 0.6, t.a * a) * COLOR;
}
