// Tiere: gemeinsame Teile für Haut und Fell
#include "res://scripts/view3d/colorspace.gdshaderinc"
uniform sampler2D haut_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D haar : repeat_enable, filter_linear_mipmap;
uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec4 ton_oben : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform vec4 ton_unten : source_color = vec4(0.9, 0.85, 0.75, 1.0);
uniform vec4 ton_zeich : source_color = vec4(0.1, 0.08, 0.07, 1.0);
uniform vec4 ton_horn : source_color = vec4(0.2, 0.17, 0.15, 1.0);
uniform vec4 ton_panzer : source_color = vec4(0.5, 0.3, 0.15, 1.0);
uniform vec4 ton_feder : source_color = vec4(0.8, 0.85, 0.9, 1.0);
uniform vec4 ton_auge : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 ton_glut : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float glut = 1.0;                // Stärke der leuchtenden Stellen
uniform float fell = 1.0;                // 1 = Fell, 0 = Schuppen
uniform float korn = 5.0;                // Größe der Oberflächenstruktur
uniform float rau = 0.8;
instance uniform float treffer = 0.0;    // Aufleuchten bei einem Treffer
uniform float zeich_glut = 0.0;          // Zeichnung leuchtet
uniform float schleim = 0.0;              // durchscheinende, weiche Haut
