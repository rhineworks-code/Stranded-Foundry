shader_type spatial;
render_mode cull_disabled, unshaded;
// Gegenstände auf Bändern: Icon aus einem Atlas, zur Kamera gedreht. INSTANCE_CUSTOM.r = Atlas-Zelle.

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float cols = 8.0;
uniform float light = 1.0;
varying float cell;

void vertex() {
	cell = INSTANCE_CUSTOM.r;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float c = floor(cell + 0.5);
	vec2 cuv = (vec2(mod(c, cols), floor(c / cols)) + UV) / cols;
	vec4 t = texture(atlas, cuv);
	if (t.a < 0.45) {
		discard;
	}
	ALBEDO = t.rgb * light;
}
