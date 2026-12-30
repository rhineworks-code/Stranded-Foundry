shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Lichtbündel hinter einer Glasscheibe: Einheitswürfel, x/y = Scheibe, z = Weg des Lichts. Gezeichnet werden die Rückseiten,
// der Weg des Blicks durch das Bündel bestimmt die Helligkeit – so stimmt es auch, wenn man mitten darin steht.
uniform sampler2D tiefe : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec3 farbe = vec3(1.0, 0.9, 0.7);
uniform float kraft = 0.0;
uniform vec3 sonne = vec3(0.0, 1.0, 0.0);      // Richtung zur Sonne
varying flat vec3 ro;
varying flat vec4 inst;                          // x = Sprossen, y = Länge (Kacheln), z = Stärke, w = Zufall
varying vec3 lp;
varying vec3 wp;

void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ro = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	inst = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 rd = lp - ro;                           // t = 1 liegt auf der Rückseite
	vec3 a = (vec3(0.0) - ro) / rd;
	vec3 b = (vec3(1.0) - ro) / rd;
	vec3 lo = min(a, b);
	float t0 = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float d = textureLod(tiefe, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 q = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float weit = length(wp - CAMERA_POSITION_WORLD);
	float t1 = min(1.0, length(q.xyz / q.w) / weit);
	if (t1 <= t0) discard;
	float dt = (t1 - t0) / 10.0;
	float t = t0 + dt * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float s = 0.0;
	for (int i = 0; i < 10; i++) {
		vec3 p = ro + rd * t;
		float weich = 0.03 + 0.07 * p.z;            // Ränder werden mit dem Weg unschärfer
		vec2 e = smoothstep(vec2(0.0), vec2(weich), p.xy) * smoothstep(vec2(0.0), vec2(weich), 1.0 - p.xy);
		float f = abs(fract(p.x * inst.x) - 0.5) * 2.0;
		float nr = fract(sin(floor(p.x * inst.x) * 12.9898 + inst.w * 78.233) * 43758.5453);      // jede Bahn etwas anders hell
		float spr = (1.0 - smoothstep(0.50, 0.50 + 0.22 + 0.25 * p.z, f)) * mix(0.35, 1.25, nr);
		vec3 w = mix(CAMERA_POSITION_WORLD, wp, t);
		float staub = 0.45 + 1.1 * texture(macro, w.xz * 0.11 + vec2(TIME * 0.006, w.y * 0.13 - TIME * 0.004)).r;
		s += e.x * e.y * spr * staub * (1.0 - 0.65 * p.z);
		t += dt;
	}
	float blick = max(dot(normalize(wp - CAMERA_POSITION_WORLD), sonne), 0.0);
	float k = 1.0 - exp(-s * dt * weit * 0.085 * inst.z * (1.0 + 0.7 * blick * blick * blick));
	ALBEDO = OUT(farbe * k * kraft);
}
