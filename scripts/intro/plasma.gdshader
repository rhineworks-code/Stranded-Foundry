shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// Wiedereintritt: glühende Stoßfront um den Rumpf (gleiches Mesh, aufgeblasen und nach hinten gezogen)
uniform float heat = 0.0;
uniform float grow = 0.05;
uniform float drag = 0.0;
uniform float soft = 0.0;                     // 1 = äußere Hülle, zum Rand hin ausgeblendet
uniform vec3 flow = vec3(-1.0, 0.25, 0.0);   // Anströmrichtung im Rumpfraum
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 op;
varying vec3 on;
void vertex() {
	op = VERTEX; on = NORMAL;
	vec3 fl = normalize(flow);
	float lee = smoothstep(-0.3, 0.9, dot(NORMAL, fl));
	float n = textureLod(noise_tex, vec2(VERTEX.x * 0.11 + TIME * 1.7, (VERTEX.y + VERTEX.z) * 0.33), 0.0).g;
	VERTEX += NORMAL * grow * (0.6 + n * 0.8) + fl * lee * drag * (0.3 + 1.5 * n);
}
void fragment() {
	vec3 fl = normalize(flow);
	float front = smoothstep(0.35, -0.75, dot(normalize(on), fl));
	float a = texture(noise_tex, vec2(op.x * 0.16 + TIME * 2.3, op.z * 0.55 + op.y * 0.4)).r;
	float b = texture(noise_tex, vec2(op.x * 0.37 + TIME * 3.9, op.z * 1.3 - op.y * 0.8)).b;
	float st = smoothstep(0.18, 0.75, a * 0.6 + b * 0.55);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float i = heat * (front * (0.35 + 1.0 * rim) * (0.55 + 0.7 * st) + rim * st * 0.55) * mix(1.0, smoothstep(0.02, 0.62, face) * (0.35 + 0.9 * st), soft);
	vec3 col = mix(vec3(1.0, 0.16, 0.03), vec3(1.0, 0.52, 0.14), clamp(i * 1.2, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.86, 0.66), clamp(i * 1.3 - 0.75, 0.0, 1.0));
	ALBEDO = col * i * 2.0;
}
