shader_type sky;
// Estudio de fotos para reflejar en el metal: cuarto oscuro con tres pantallas de luz suave.

float panel(vec3 d, vec3 at, vec3 up, vec2 half_size, float soft) {
	vec3 z = normalize(at);
	vec3 x = normalize(cross(up, z));
	vec3 y = cross(z, x);
	float k = dot(d, z);
	if (k <= 0.0) return 0.0;
	vec2 p = abs(vec2(dot(d, x), dot(d, y)) / k) - half_size;
	return 1.0 - smoothstep(-soft, soft, max(p.x, p.y));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.34, 0.33, 0.32), vec3(0.6, 0.61, 0.64), smoothstep(-0.2, 0.9, d.y));
	c += vec3(1.0, 0.97, 0.92) * 1.7 * panel(d, vec3(-0.7, 0.9, -0.35), vec3(0.0, 0.0, 1.0), vec2(0.5, 0.28), 0.06);
	c += vec3(0.86, 0.93, 1.0) * 1.3 * panel(d, vec3(0.9, 0.6, 0.2), vec3(0.0, 1.0, 0.0), vec2(0.16, 0.6), 0.05);
	c += vec3(1.0, 0.95, 0.88) * 0.8 * panel(d, vec3(0.0, 0.8, 0.8), vec3(0.0, 1.0, 0.0), vec2(0.9, 0.12), 0.05);
	COLOR = c;
}
