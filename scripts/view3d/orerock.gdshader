shader_type spatial;
#include "res://scripts/view3d/colorspace.gdshaderinc"
// Erzbrocken aus demselben Gestein wie der Boden darunter: Schicht 5 der Bodentexturen von drei Seiten
// projiziert, Adern in Erzfarbe. Die Instanzfarbe tönt.
uniform sampler2DArray ground_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray ground_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 host = vec3(1.0);
uniform vec3 vein = vec3(0.2);
uniform vec3 patina = vec3(0.0);
uniform float patina_amount = 0.0;
uniform float metal = 0.4;
uniform float vein_rough = 0.45;
uniform float glow = 0.0;
uniform float richness = 0.5;
uniform float host_rough = 0.0;      // > 0: feste Rauheit (glänzende Kohle)
uniform float night = 0.0;
uniform float scale = 0.62;

varying vec3 p;
varying vec3 on;
varying vec3 seed;

vec4 lin(vec4 c) { return vec4(cs_lin(c.rgb), c.a); }

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	p = VERTEX * s;
	on = NORMAL;
	seed = fract(o * vec3(0.37, 0.0, 0.53)) * 3.0;
}

void fragment() {
	vec3 n0 = normalize(on);
	vec3 w = pow(abs(n0), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 a = vec4(0.0);
	vec4 m = vec4(0.0);
	vec3 bump = vec3(0.0);
	vec2 uv = (p.zy + seed.xz) * scale;
	if (w.x > 0.05) { a += lin(texture(ground_a, vec3(uv, 5.0))) * w.x; vec4 t = texture(ground_n, vec3(uv, 5.0)); m += t * w.x; bump += vec3(0.0, t.g - 0.5, t.r - 0.5) * w.x; }
	uv = (p.xz + seed.xz) * scale;
	if (w.y > 0.05) { a += lin(texture(ground_a, vec3(uv, 5.0))) * w.y; vec4 t = texture(ground_n, vec3(uv, 5.0)); m += t * w.y; bump += vec3(t.r - 0.5, 0.0, 0.5 - t.g) * w.y; }
	uv = (p.xy + seed.xz) * scale;
	if (w.z > 0.05) { a += lin(texture(ground_a, vec3(uv, 5.0))) * w.z; vec4 t = texture(ground_n, vec3(uv, 5.0)); m += t * w.z; bump += vec3(t.r - 0.5, t.g - 0.5, 0.0) * w.z; }
	float fein = dot(a.rgb, vec3(0.333));
	float vm = smoothstep(0.50 - richness * 0.30, 0.95 - richness * 0.30, m.a * 0.85 + (fein - 0.16) * 1.2 + a.a * 0.12) * 0.9;
	vec3 col = a.rgb * host * 1.12;
	vec3 vc = vein * (0.25 + fein * 4.6) * 0.85;
	float pt = patina_amount * smoothstep(0.45, 0.70, fract(m.a * 2.7 + a.a));
	vc = mix(vc, patina, pt);
	col = mix(col, vc, vm) * COLOR.rgb;
	// Erde am Fuß, Staub auf den Oberseiten
	float foot = smoothstep(0.10, 0.0, p.y);
	col *= mix(1.0, 0.55, foot);
	ALBEDO = OUT(col);
	METALLIC = metal * vm * (1.0 - pt);
	ROUGHNESS = mix(host_rough > 0.0 ? host_rough : m.b, vein_rough, vm);
	SPECULAR = 0.45;
	EMISSION = OUT(vein * glow * vm + col * night * 0.13);
	AO = mix(1.0, 0.5, foot);
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n0 + bump * 1.5), 0.0)).xyz);
}
