shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Haz de luz con polvo: se apaga a lo largo (UV.y) y hacia los bordes (UV.x).
uniform sampler2D noise_tex : filter_linear, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float power = 0.1;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
	float along = (1.0 - UV.y) * smoothstep(0.0, 0.08, UV.y);
	float dust = texture(noise_tex, world.xy * 0.35 + vec2(TIME * 0.012, -TIME * 0.018)).r;
	float near = smoothstep(0.3, 1.5, length(VERTEX));
	ALBEDO = tint;
	ALPHA = power * COLOR.a * edge * along * (0.5 + dust) * near;
}
