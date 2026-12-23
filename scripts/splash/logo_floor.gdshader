shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Glänzender Boden: deckt das Spiegelbild größtenteils ab, nach vorn und zu den Seiten immer mehr
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = mix(0.80, 1.0, smoothstep(0.0, 7.0, abs(wp.z)));
	vec3 c = vec3(0.004, 0.008, 0.016) + vec3(0.004, 0.022, 0.050) * exp(-dot(wp.xz, wp.xz) * 0.006);
	ALBEDO = c;
	ALPHA = a * smoothstep(-28.0, -6.0, wp.z);
}
