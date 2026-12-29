extends SceneTree
## Saca de las texturas que ya hay un mapa de rugosidad (_r.png) y, donde falta, uno de relieve (_n.png).
##   Godot --headless --path game -s res://tools/crear_pbr.gd   (y después --import)

const DIR := "res://assets/textures/"
## textura: [cuánto varía la rugosidad, si lo claro es más áspero, relieve a crear (0: ya tiene o no lleva)]
const MAPS := {
	"ladrillo": [0.35, 1.0, 0.0], "baldosas": [0.5, -1.0, 0.0], "asfalto": [0.4, 1.0, 0.0], "tablas": [0.6, -1.0, 0.0],
	"decorado/espiga": [0.6, -1.0, 0.0], "decorado/paneles": [0.5, -1.0, 0.0], "decorado/damero": [0.4, -1.0, 1.0],
	"decorado/marmol": [0.4, -1.0, 0.6], "decorado/cemento": [0.7, 1.0, 1.5],
}
const N := 256


func _initialize() -> void:
	for id: String in MAPS:
		var d: Array = MAPS[id]
		var src := Image.load_from_file(ProjectSettings.globalize_path(DIR + id + ".png"))
		src.convert(Image.FORMAT_RGB8)
		if d[2] > 0.0:
			var h := src.duplicate() as Image
			h.convert(Image.FORMAT_RGBA8)
			h.bump_map_to_normal_map(d[2])
			h.convert(Image.FORMAT_RGB8)
			h.save_png(DIR + id + "_n.png")
		src.resize(N, N, Image.INTERPOLATE_LANCZOS)
		_rough(src, d[0] * d[1]).save_png(DIR + id + "_r.png")
	# Metal liso: rayitas de uso, sin textura de color.
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 0.03
	n.fractal_octaves = 4
	_rough(n.get_seamless_image(N, N), 0.8).save_png(DIR + "metal_r.png")
	quit()


## Gris con media 0,625 (1/1,6) y contraste `k` según el brillo del original.
func _rough(src: Image, k: float) -> Image:
	var lum := PackedFloat32Array()
	var mean := 0.0
	for y in N:
		for x in N:
			var l := src.get_pixel(x, y).get_luminance()
			lum.append(l)
			mean += l
	mean /= N * N
	var out := Image.create(N, N, false, Image.FORMAT_L8)
	for i in N * N:
		var v := clampf(0.625 + (lum[i] - mean) * k, 0.2, 1.0)
		out.set_pixel(i % N, i / N, Color(v, v, v))
	return out
