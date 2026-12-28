shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

// Aufschlag eines Tropfens: ein flacher Ring breitet sich aus, ein kleines Krönchen springt hoch.
// Je Exemplar: INSTANCE_CUSTOM.x = Beginn (s), .y = Größe, .z = 1 auf Wasser (dort läuft der Ring weiter), 0 am Boden
uniform float zeit;
uniform float dauer = 0.32;
uniform float staerke = 0.5;
uniform float groesse = 1.0;        // 1 = aus der Nähe (Ring höchstens gut 10 cm breit), von oben etwas größer, sonst sieht man nichts
uniform vec3 licht = vec3(0.75, 0.82, 0.92);

varying float alter;
varying float krone;
varying float ring;

void vertex() {
	alter = clamp((zeit - INSTANCE_CUSTOM.x) / dauer, 0.0, 1.0);
	krone = COLOR.r;
	ring = mix(0.30, 1.0, INSTANCE_CUSTOM.z);
	float g = INSTANCE_CUSTOM.y * groesse;
	if (krone > 0.5) {
		vec3 o = MODEL_MATRIX[3].xyz;
		vec3 zur = normalize(CAMERA_POSITION_WORLD - o);
		vec3 re = normalize(vec3(zur.z, 0.0, -zur.x) + vec3(0.0001, 0.0, 0.0));
		float h = sin(alter * 3.1416) * 0.030 * g;
		VERTEX = re * VERTEX.x * (0.010 + 0.018 * alter) * g + vec3(0.0, VERTEX.y * h, 0.0);
	} else {
		VERTEX = VERTEX * (0.006 + mix(0.022, 0.055, INSTANCE_CUSTOM.z) * sqrt(alter)) * g + vec3(0.0, 0.008, 0.0);
	}
	if (alter >= 1.0 || alter <= 0.0) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	float d;
	if (krone > 0.5) {
		// drei Tröpfchen und ein dünner Schleier
		vec2 p = UV * 2.0 - 1.0;
		float t = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 m = vec2(float(i) * 0.55 - 0.82, 0.25 - abs(float(i) - 1.5) * 0.35);
			t = max(t, smoothstep(0.20, 0.05, length((p - m) * vec2(1.0, 0.8))));
		}
		float schleier = smoothstep(1.0, 0.3, abs(p.x)) * smoothstep(-0.2, 1.0, p.y) * 0.35;
		d = max(t, schleier) * (1.0 - alter);
	} else {
		float r = length(UV * 2.0 - 1.0);
		float w = 0.10 + 0.10 * alter;
		d = smoothstep(w, 0.0, abs(r - 0.82)) * (1.0 - alter) * 0.8 * ring;
	}
	ALBEDO = licht * 1.15;
	ALPHA = d * staerke;
}
