shader_type spatial;
// Suelo con reflejo planar y, si llueve, mojado: charcos, brillo y ondas de las gotas.
// Solo sirve para suelos horizontales.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : filter_linear_mipmap, repeat_enable, hint_normal;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D mirror_tex : source_color, filter_linear, hint_default_black;
uniform float rough = 0.9;
uniform float mirror = 0.0;  // cuánto se ve el reflejo planar
uniform float wet = 0.0;     // 0 seco, 1 empapado
uniform float rain = 0.0;    // gotas cayendo ahora
uniform bool ripples = true;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

// Un anillo que crece y se apaga en cada casilla, con su propio ritmo.
vec2 ring(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	float age = fract(t + h.x);
	vec2 d = fract(p) - 0.3 - 0.4 * h.yx;
	float r = length(d);
	float w = (r - age * 0.3) * 42.0;
	return d / max(r, 0.001) * sin(w) * exp(-w * w * 0.12) * (1.0 - age) * (1.0 - age);
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * COLOR.rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = rough;
	float puddle = 0.0;
	vec2 bend = vec2(0.0);
	if (wet > 0.0) {
		float n = texture(noise_tex, world.xz * 0.11).r;
		puddle = smoothstep(0.62 - 0.14 * wet, 0.7 - 0.14 * wet, n) * wet;
		float near = 1.0 - smoothstep(6.0, 14.0, length(VERTEX));
		if (ripples && rain > 0.0 && near > 0.0) {
			bend = (ring(world.xz * 3.1, TIME * 1.3) + ring(world.xz * 4.7 + 7.3, TIME * 1.7)) * rain * near * (0.25 + 0.75 * puddle);
		}
		ALBEDO *= mix(1.0, 0.55, wet * 0.75 + puddle * 0.25);
		ROUGHNESS = mix(mix(rough, 0.42, wet), 0.05, puddle);
		NORMAL_MAP_DEPTH = 1.0 - 0.92 * puddle;
		NORMAL_MAP.xy += bend * vec2(0.5, -0.5);
	}
	if (mirror > 0.0) {
		float facing = clamp(dot(vec3(0.0, 1.0, 0.0), (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), 0.0, 1.0);
		float fresnel = 0.14 + 0.86 * pow(1.0 - facing, 3.0);
		float amount = mirror * mix(1.0, 0.25 + 0.75 * puddle, step(0.001, wet)) * fresnel;
		vec2 uv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + (NORMAL_MAP.xy - 0.5) * 0.03 + bend * 0.05;
		vec2 soft = vec2(0.0035) * (1.0 - puddle);
		vec3 m = texture(mirror_tex, uv + soft).rgb + texture(mirror_tex, uv - soft).rgb
			+ texture(mirror_tex, uv + soft * vec2(1.0, -1.0)).rgb + texture(mirror_tex, uv - soft * vec2(1.0, -1.0)).rgb;
		EMISSION = m * 0.25 * amount;
		ALBEDO *= 1.0 - amount;
		SPECULAR = 0.2;  // el cielo ya viene en el reflejo
	}
}
