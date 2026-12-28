extends Control
## Dibujo animado y suave que va detrás del contenido de las webs de las marcas.

var kind := "rejilla"
var color := Color.WHITE
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _a(alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


## Número fijo entre 0 y 1 para el elemento `i`.
func _r(i: int, salt := 0.0) -> float:
	return fposmod(sin(i * 127.1 + salt * 311.7) * 43758.5453, 1.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	match kind:
		"rejilla":
			var off := fmod(_t * 8.0, 40.0)
			for i in int(w / 40.0) + 2:
				draw_line(Vector2(i * 40.0 - off, 0), Vector2(i * 40.0 - off, h), _a(0.1), 1.0)
			for i in int(h / 40.0) + 1:
				draw_line(Vector2(0, i * 40.0), Vector2(w, i * 40.0), _a(0.1), 1.0)
		"rayas":
			for i in 14:
				var x := fposmod(_r(i) * w + _t * (90.0 + 160.0 * _r(i, 1.0)), w + 400.0) - 300.0
				var y := _r(i, 2.0) * h
				draw_line(Vector2(x, y), Vector2(x + 120.0 + 160.0 * _r(i, 3.0), y), _a(0.1 + 0.2 * _r(i, 4.0)), 2.0 + 4.0 * _r(i, 5.0))
		"burbujas":
			for i in 22:
				var y := h + 30.0 - fposmod(_r(i) * h + _t * (14.0 + 24.0 * _r(i, 1.0)), h + 60.0)
				var p := Vector2(_r(i, 2.0) * w + sin(_t + i) * 9.0, y)
				var r := 6.0 + 22.0 * _r(i, 3.0)
				draw_circle(p, r, _a(0.07))
				draw_arc(p, r, 0, TAU, 32, _a(0.25), 1.5, true)
		"petalos":
			for i in 20:
				var y := fposmod(_r(i) * h + _t * (12.0 + 16.0 * _r(i, 1.0)), h + 40.0) - 20.0
				draw_set_transform(Vector2(_r(i, 2.0) * w + sin(_t * 0.7 + i) * 24.0, y), _t * (0.3 + _r(i, 3.0)) + i, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 8.0 + 8.0 * _r(i, 4.0), _a(0.16))
			draw_set_transform(Vector2.ZERO)
		"nubes":
			for i in 9:
				var x := fposmod(_r(i) * w + _t * (10.0 + 14.0 * _r(i, 1.0)), w + 300.0) - 150.0
				var y := h * (0.1 + 0.8 * _r(i, 2.0))
				for k in 4:
					draw_circle(Vector2(x + k * 26.0, y - (12.0 if k in [1, 2] else 0.0)), 20.0 + 9.0 * _r(i + k, 3.0), _a(0.05))
		"rombos":
			var off := fmod(_t * 5.0, 56.0)
			for x in range(-1, int(w / 56.0) + 2):
				for y in range(-1, int(h / 56.0) + 2):
					var c := Vector2(x * 56.0 + (28.0 if y % 2 else 0.0), y * 28.0 * 2.0 - off + 28.0)
					draw_polyline(PackedVector2Array([c + Vector2(0, -16), c + Vector2(16, 0), c + Vector2(0, 16), c + Vector2(-16, 0), c + Vector2(0, -16)]), _a(0.16), 1.0, true)
		"olas":
			for k in 5:
				var pts := PackedVector2Array()
				for s in 61:
					var x := w * s / 60.0
					pts.append(Vector2(x, h * (0.35 + 0.14 * k) + sin(x * 0.012 + _t * (0.7 + 0.15 * k) + k) * 14.0))
				pts.append(Vector2(w, h))
				pts.append(Vector2(0, h))
				draw_colored_polygon(pts, _a(0.05))
		"estrellas":
			for i in 70:
				var tw := 0.5 + 0.5 * sin(_t * (0.8 + 2.0 * _r(i, 1.0)) + i)
				draw_circle(Vector2(_r(i, 2.0) * w, _r(i, 3.0) * h), 0.8 + 1.6 * _r(i, 4.0), _a(0.15 + 0.6 * tw))
		"rayos":
			var c := Vector2(w / 2.0, h * 0.55)
			for i in 24:
				var a := TAU * i / 24.0 + _t * 0.05
				draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * w, c + Vector2.from_angle(a + TAU / 48.0) * w]), _a(0.05))
