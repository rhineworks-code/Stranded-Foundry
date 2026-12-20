shader_type spatial;
// Laub: Blatt-Textur (triplanar in Weltkoordinaten), Wind, Farbe pro Instanz.

uniform sampler2D leaf_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 wpos;
varying vec3 wnorm;
varying float h;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.3 + origin.x * 0.7 + origin.z * 0.5) * 0.04 + sin(TIME * 3.1 + origin.z) * 0.012;
	h = VERTEX.y;
	VERTEX.x += sway * max(VERTEX.y - 0.6, 0.0);
	VERTEX.z += sway * 0.6 * max(VERTEX.y - 0.6, 0.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 bl = pow(abs(wnorm), vec3(4.0));
	bl /= (bl.x + bl.y + bl.z);
	vec3 t = texture(leaf_tex, wpos.zy * 0.9).rgb * bl.x
		+ texture(leaf_tex, wpos.xz * 0.9).rgb * bl.y
		+ texture(leaf_tex, wpos.xy * 0.9).rgb * bl.z;
	// oben heller, unten dunkler (Selbstverschattung)
	float ao = clamp(0.45 + (h - 0.9) * 0.6, 0.35, 1.1);
	ALBEDO = t * tint.rgb * COLOR.rgb * ao;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.15, 0.2, 0.05);
}
