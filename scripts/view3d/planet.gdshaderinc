// „Neue Heimat“: Wie weit der Planet schon verändert ist (heimat_view.gd setzt die Werte, sonst 0).
// planet_gruen: Mitte (x, y in Kacheln), Reichweite, Stärke. planet_wasser: -1 trüb … 0 wie immer … 1 glasklar
global uniform vec4 planet_gruen;
global uniform float planet_wasser;

// Anteil des ergrünten Landes an einer Stelle; r = Zufall für einen unregelmäßigen Rand
float ergruent(vec2 p, float r) {
	return planet_gruen.w * smoothstep(planet_gruen.z, planet_gruen.z * 0.55, distance(p, planet_gruen.xy) + (r - 0.5) * 26.0);
}
