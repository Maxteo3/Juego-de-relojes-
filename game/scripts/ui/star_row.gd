extends Control
## Fila de cinco estrellas dibujadas; las primeras `value` van llenas.

var value := 0
var star := 16.0
var full := Color("e0a21b")
var empty := Color("d5d2cb")


func setup(p_value: int, p_size := 16.0) -> void:
	value = p_value
	star = p_size
	custom_minimum_size = Vector2(star * 5.0 + star * 0.2 * 4.0, star)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in 5:
		var c := Vector2(star * 0.5 + i * star * 1.2, size.y / 2.0 + star * 0.04)
		var pts := PackedVector2Array()
		for k in 10:
			pts.append(c + Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * star * (0.53 if k % 2 == 0 else 0.23))
		draw_colored_polygon(pts, full if i < value else empty)
