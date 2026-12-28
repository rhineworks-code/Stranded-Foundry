shader_type spatial;
render_mode skip_vertex_transform, cull_back;
// Stromkabel als MultiMesh: x läuft von 0 (Anfang) bis 1 (Ende), y und z sind der Querschnitt.
// INSTANCE_CUSTOM: x = Durchhang in Kacheln, y = Halbmesser, z = Helligkeit, w = Art (0 Leitung, 1 Kontakt, 2 Vorschau gut, 3 Vorschau schlecht, 4 angewählt)
varying float v_t;
varying float v_hell;
varying float v_art;
varying float v_len;

void vertex() {
	float t = VERTEX.x;
	vec4 p = MODELVIEW_MATRIX * vec4(t, VERTEX.y * INSTANCE_CUSTOM.y, VERTEX.z * INSTANCE_CUSTOM.y, 1.0);
	p.xyz += (VIEW_MATRIX * vec4(0.0, -INSTANCE_CUSTOM.x * 4.0 * t * (1.0 - t), 0.0, 0.0)).xyz;
	VERTEX = p.xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(0.0, NORMAL.y, NORMAL.z, 0.0)).xyz);
	v_t = t;
	v_hell = INSTANCE_CUSTOM.z;
	v_art = INSTANCE_CUSTOM.w;
	v_len = length((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
}

void fragment() {
	ROUGHNESS = 0.55;
	if (v_art < 0.5) {
		ALBEDO = vec3(0.006, 0.006, 0.007);      // schwarze Gummihülle
		SPECULAR = 0.4;
	} else if (v_art < 1.5) {
		// leuchtet, solange Strom fließt; kleine helle Stöße wandern hindurch
		float w = fract(v_t * v_len * 0.55 - TIME * 0.7);
		float stoss = smoothstep(0.75, 0.97, w) * (1.0 - smoothstep(0.97, 1.0, w));
		ALBEDO = mix(vec3(0.03, 0.05, 0.04), vec3(0.01, 0.55, 0.09), v_hell);
		EMISSION = vec3(0.01, 0.95, 0.12) * v_hell * (0.75 + 1.1 * stoss);
	} else {
		vec3 f = v_art < 2.5 ? vec3(0.25, 1.0, 0.4) : (v_art < 3.5 ? vec3(1.0, 0.22, 0.14) : vec3(1.0, 0.68, 0.18));
		ALBEDO = f * 0.5;
		EMISSION = f * f * (0.7 + 0.2 * sin(TIME * 6.0));
	}
}
