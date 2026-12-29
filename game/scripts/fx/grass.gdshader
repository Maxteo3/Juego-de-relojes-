shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
// Matas de pasto instanciadas, mecidas por el viento en el sombreador.
varying vec3 tone;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.6 + at.x * 0.7 + at.z) * 0.05 + sin(TIME * 3.7 + at.x * 2.3) * 0.02;
	VERTEX.x += sway * UV.y * UV.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
	tone = mix(vec3(0.05, 0.11, 0.025), vec3(0.17, 0.3, 0.07), UV.y) * (0.75 + 0.5 * INSTANCE_CUSTOM.x);
}
void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
