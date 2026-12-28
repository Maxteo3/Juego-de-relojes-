shader_type spatial;
render_mode cull_disabled;
// Tiñe por zonas a una persona: abrigo, pantalón, pelo y piel salen de una máscara; zapatos,
// gorra y camiseta, de la altura del cuerpo en reposo (UV2.x). UV2.y es la zona de la barba.
// Todo en sRGB: así llegan las texturas en el renderizador Compatibility.
// En cada color, el alfa es cuánto manda (0 = se queda como venía).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform sampler2D zones : filter_linear_mipmap;
uniform vec4 top : source_color = vec4(0.0);
uniform vec4 stripe : source_color = vec4(0.0);
uniform float stripe_size = 0.0; // 0: liso; < 0: una franja en el pecho
uniform vec4 pants : source_color = vec4(0.0);
uniform vec4 hair : source_color = vec4(0.0);
uniform vec4 shoes : source_color = vec4(0.0);
uniform vec4 cap : source_color = vec4(0.0);
uniform vec4 shirt : source_color = vec4(0.0);
uniform vec3 skin = vec3(1.0);
uniform float top_detail = 0.7; // cuánto se notan los pliegues y el tejido
uniform float beard = 0.0;
uniform float hat_line = 2.0; // con gorro, el pelo de aquí para arriba no se dibuja
uniform vec4 means = vec4(0.01, 0.08, 0.04, 0.1); // brillo medio de abrigo, pantalón, pelo, resto
// Uniforme de los empleados: media imagen es el delantero y la otra media la espalda.
uniform sampler2D uniform_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float uniform_on = 0.0;
varying vec3 rest_at; // x y z en reposo (en alturas del cuerpo) y cuánto es del brazo

void vertex() {
	rest_at = CUSTOM0.xyz;
}

vec3 dye(vec3 base, vec4 color, float l, float mean, float detail) {
	return mix(base, color.rgb * min(pow(max(l, 0.004) / mean, detail), 1.45), color.a);
}

void fragment() {
	if (UV2.x > hat_line) {
		discard;
	}
	vec3 a = texture(albedo_tex, UV).rgb;
	vec4 z = texture(zones, UV);
	float l = dot(a, vec3(0.3, 0.59, 0.11));
	float h = UV2.x;
	vec4 t = top;
	if (stripe_size > 0.0) {
		float w = fwidth(h / stripe_size) + 0.001;
		float s = abs(fract(h / stripe_size) - 0.5) - 0.32;
		t.rgb = mix(top.rgb, stripe.rgb, smoothstep(-w, w, s));
	} else if (stripe_size < 0.0) {
		t.rgb = mix(top.rgb, stripe.rgb, smoothstep(0.692, 0.694, h) * (1.0 - smoothstep(0.748, 0.750, h)));
	}
	float rest = clamp(1.0 - z.r - z.g - z.b - z.a, 0.0, 1.0);
	vec3 o = a;
	o = mix(o, dye(a, shoes, l, means.w, 0.8), step(h, 0.075));
	o = mix(o, dye(a, cap, l, 0.40, 0.8), step(0.925, h) * step(0.12, l));
	o = mix(o, dye(a, shirt, l, 0.075, 0.35), step(0.537, h) * step(h, 0.87));
	vec3 s = a * skin;
	float grain = fract(sin(dot(floor(UV * 1400.0), vec2(12.9898, 78.233))) * 43758.5453);
	s = mix(s, hair.rgb * 0.7, beard * UV2.y * (0.6 + 0.4 * grain));
	vec3 c = o * rest + dye(a, t, l, means.x, top_detail) * z.r + dye(a, pants, l, means.y, 0.8) * z.g
		+ dye(a, hair, l, means.z, 0.75) * z.b + s * z.a;
	ALBEDO = c / max(rest + z.r + z.g + z.b + z.a, 0.001);
	float worn = 0.0;
	if (uniform_on > 0.0) {
		float side = rest_at.y > 0.0 ? rest_at.x : -rest_at.x;
		vec2 at = vec2((side + 0.15) / 0.3, (0.9 - h) / 0.6);
		vec2 dx = dFdx(vec2(rest_at.x / 0.6, at.y));
		vec2 dy = dFdy(vec2(rest_at.x / 0.6, at.y));
		vec4 u = textureGrad(uniform_tex, vec2(clamp(at.x, 0.002, 0.998) * 0.5 + (rest_at.y > 0.0 ? 0.0 : 0.5), at.y), dx, dy);
		worn = u.a * (1.0 - smoothstep(0.35, 0.6, rest_at.z)) * (1.0 - clamp(z.a + z.b, 0.0, 1.0));
		worn *= step(abs(at.x - 0.5), 0.5) * step(0.0, at.y) * step(at.y, 1.0);
		// Los pliegues de la ropa de debajo se notan también en la tela de encima.
		float under = l / max(means.x * z.r + means.y * z.g + means.w * rest, 0.02);
		ALBEDO = mix(ALBEDO, u.rgb * clamp(pow(max(under, 0.05), 0.3), 0.72, 1.15), worn);
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	ROUGHNESS = mix(orm.g, 0.72, worn);
	METALLIC = orm.b * rest * (1.0 - worn);
}
