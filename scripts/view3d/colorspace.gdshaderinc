// Farbraum: Der OpenGL-Renderer (Compatibility) erwartet ALBEDO und EMISSION als sRGB-Werte, Vulkan linear.
// Diese Shader rechnen überall linear: Texturen mit LIN(...) lesen, am Ende OUT(...) schreiben.
vec3 cs_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 cs_enc(vec3 c) { return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)); }
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) cs_enc((c) * 0.75)
#define HINTED(c) cs_lin(c)
#else
#define OUT(c) (c)
#define HINTED(c) (c)
#endif
