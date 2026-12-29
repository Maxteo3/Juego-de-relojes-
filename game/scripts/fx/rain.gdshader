shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Todas las gotas en un solo dibujo: caen y siguen a la cámara dentro de una caja, en el sombreador.
uniform vec4 roof = vec4(-6.2, -10.0, 6.2, 6.3);  // x0 z0 x1 z1 de la tienda: ahí no llueve
uniform float amount = 1.0;
const float BOX = 22.0;
const float TALL = 9.0;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p;
	p.xz = mod(seed.xz * BOX - eye.xz, BOX) - BOX * 0.5 + eye.xz;
	p.y = mod(seed.y * TALL - TIME * (8.0 + INSTANCE_CUSTOM.w * 3.0), TALL);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), p - eye + vec3(0.001)));
	bool dry = p.x > roof.x && p.x < roof.z && p.z > roof.y && p.z < roof.w;
	float s = (dry || INSTANCE_CUSTOM.w > amount) ? 0.0 : 1.0;
	vec3 w = p + (side * VERTEX.x * 0.011 + vec3(0.05, 1.0, 0.02) * VERTEX.y * 0.42) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.78, 0.84, 0.92);
	ALPHA = 0.3 * (1.0 - abs(UV.x * 2.0 - 1.0)) * (1.0 - UV.y);
}
