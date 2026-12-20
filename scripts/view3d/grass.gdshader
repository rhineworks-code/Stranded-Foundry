shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Grasbüschel mit Wind; Instanzfarbe tönt, Normale zeigt nach oben (passt zum Boden).

uniform sampler2D tex : source_color, filter_linear_mipmap;

varying vec3 tint;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = 1.0 - UV.y;
	float s = sin(TIME * 1.7 + wp.x * 0.6 + wp.z * 0.45) * 0.07 + sin(TIME * 3.3 + wp.x * 1.7 - wp.z) * 0.025;
	VERTEX.x += s * h * h;
	VERTEX.z += s * 0.6 * h * h;
	tint = COLOR.rgb;
}

void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float ao = mix(0.55, 1.05, 1.0 - UV.y);
	ALBEDO = t.rgb * tint * ao;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
