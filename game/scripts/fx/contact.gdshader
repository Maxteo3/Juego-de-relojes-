shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Oclusión de contacto: una mancha suave con la forma de la base (medio ancho y medio fondo).
varying flat vec4 base;
varying vec2 at;
const float SOFT = 0.28;

void vertex() {
	base = INSTANCE_CUSTOM;
	vec2 half_size = base.xy + SOFT;
	at = VERTEX.xz * 2.0 * half_size;
	VERTEX.xz = at;
}

void fragment() {
	vec2 q = abs(at) - base.xy * 0.82;
	float d = length(max(q, vec2(0.0)));
	float k = 1.0 - clamp(d / SOFT, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = k * k * base.z;
}
