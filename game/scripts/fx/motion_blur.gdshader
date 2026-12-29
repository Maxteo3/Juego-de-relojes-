shader_type canvas_item;
// Desenfoque por giro de cámara: promedia unas muestras a lo largo del movimiento.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 velocity = vec2(0.0);
void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		c += texture(screen, SCREEN_UV + velocity * (float(i) / 5.0 - 0.5)).rgb;
	}
	COLOR = vec4(c / 6.0, 1.0);
}
