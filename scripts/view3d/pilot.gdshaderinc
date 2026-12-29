// Raumanzug „Pilot“: ein Texturblatt, orange Akzente lassen sich auf die Spielerfarbe umfärben
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normale : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(0.80, 0.20, 0.02);
uniform float tint_on = 0.0;
uniform float hell = 1.0;                // Aufhellung des dunklen Stoffs, damit die Figur im Schatten lesbar bleibt
uniform float feucht = 0.0;
uniform float stoff = 0.0;               // Bewohner in „Neue Heimat“: der dunkle Stoff trägt die Farbe

void fragment() {
	vec3 c = HINTED(texture(farbe, UV).rgb);
	vec3 o = texture(orm, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.001);
	float m = smoothstep(0.24, 0.40, c.r) * smoothstep(0.55, 0.80, sat) * tint_on;
	c = mix(c, tint * (c.r / 0.80), m);
	float dk = 1.0 - smoothstep(0.03, 0.22, mx);
	c *= 1.0 + (hell - 1.0) * dk;
	c = mix(c, tint * clamp(0.20 + mx * 5.0, 0.0, 1.1), dk * (1.0 - o.b) * stoff);
	ALBEDO = OUT(c);
	AO = o.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(o.g * (1.0 - 0.35 * feucht), 0.05, 1.0);
	METALLIC = o.b;
	SPECULAR = 0.45;
	NORMAL_MAP = texture(normale, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}
