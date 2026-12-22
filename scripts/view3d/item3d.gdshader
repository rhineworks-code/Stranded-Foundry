shader_type spatial;
// Gegenstände in 3D: Farbe je Eckpunkt. COLOR.a steuert das Material:
// 0.0 = Symbol-Aufdruck, 0.25 = leuchtend, 0.5 = matt, 0.75 = Lack/Glas, 1.0 = Metall

uniform sampler2D icon : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	float k = COLOR.a;
	vec3 c = COLOR.rgb;
	ROUGHNESS = 0.8;
	if (k < 0.12) {
		vec4 t = texture(icon, UV);
		c = mix(c, t.rgb, t.a);
		ROUGHNESS = 0.55;
	} else if (k < 0.37) {
		EMISSION = c * 1.1;
		ROUGHNESS = 0.2;
	} else if (k > 0.87) {
		METALLIC = 0.6;
		ROUGHNESS = 0.42;
	} else if (k > 0.62) {
		ROUGHNESS = 0.18;
		SPECULAR = 0.7;
	}
	ALBEDO = c;
}
