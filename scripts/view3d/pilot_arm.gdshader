shader_type spatial;
render_mode cull_back;
#include "colorspace.gdshaderinc"
#include "pilot.gdshaderinc"
// Arme der Ego-Ansicht: Der Schatten des eigenen (unsichtbaren) Körpers soll sie nicht schwarz färben.
// Draußen bleibt deshalb immer ein Teil des Sonnenlichts stehen, in Höhlen (innen = 1) nicht.
uniform float innen = 0.0;

// Arme liegen in der Tiefe immer vorn: nichts verschwindet in Felsen oder Wänden, an denen man dicht steht
void vertex() {
	Z_CLIP_SCALE = 0.3;
}

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
void light() {
	float a = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		a = max(a, 0.62 * (1.0 - innen));
	}
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float nv = max(dot(NORMAL, VIEW), 1e-4);
	float vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float r2 = max(ROUGHNESS * ROUGHNESS, 0.002);
	float d = nh * nh * (r2 * r2 - 1.0) + 1.0;
	float ndf = r2 * r2 / (PI * d * d);
	float k = r2 * 0.5;
	float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
	DIFFUSE_LIGHT += nl * a * LIGHT_COLOR / PI * (1.0 - METALLIC);
	SPECULAR_LIGHT += f * ndf * vis * nl * a * LIGHT_COLOR / PI * SPECULAR_AMOUNT * 2.0;
}
#endif
