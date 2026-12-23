shader_type canvas_item;
// Zahnring und Klammern: gefräste Kante aus der Alphamaske, Lichtstreifen fährt einmal darüber
uniform float sweep = -1.0;           // Lage des Lichtstreifens
uniform float glow = 0.0;
uniform vec3 glow_col : source_color = vec3(1.0, 0.5, 0.1);
uniform float bevel = 1.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 p = TEXTURE_PIXEL_SIZE * 5.0;
	float l = textureLod(TEXTURE, UV - p * vec2(1.0, 1.0), 1.0).a;
	float r = textureLod(TEXTURE, UV + p * vec2(1.0, 1.0), 1.0).a;
	float e = (r - l) * bevel;                       // > 0: Kante zeigt zum Licht links oben
	vec3 c = t.rgb * (1.0 - 0.10 * bevel);
	c += max(e, 0.0) * 0.55;
	c *= 1.0 - max(-e, 0.0) * 0.55;
	c *= 0.97 + 0.06 * fract(sin(floor(UV.y * 700.0) * 91.7) * 4375.5) * bevel;      // feiner Bürststrich
	float d = UV.x * 0.8 + UV.y * 0.6 - sweep;
	c += vec3(1.0, 0.97, 0.9) * exp(-d * d * 180.0) * 0.9;
	c += glow_col * glow;
	COLOR = vec4(c, t.a) * COLOR;
}
