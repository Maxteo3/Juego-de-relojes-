extends Control
## Fondo de pantalla de la tablet y del ordenador: un reloj enorme que marca la hora de la tienda.

var tone := Color(0.16, 0.3, 0.5)
var minutes := 540.0  ## hora de la tienda


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var a := tone
	var b := tone.darkened(0.72)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([a, a.lerp(b, 0.45), b, a.lerp(b, 0.7)]))
	var c := Vector2(size.x * 0.82, size.y * 0.6)
	var r := size.y * 0.72
	var ink := Color(1, 1, 1, 0.055)
	draw_arc(c, r, 0, TAU, 128, ink, 14.0, true)
	draw_arc(c, r * 0.9, 0, TAU, 128, ink, 2.0, true)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		draw_line(c + d * r * (0.74 if i % 5 == 0 else 0.82), c + d * r * 0.87, ink, 9.0 if i % 5 == 0 else 3.0, true)
	var sec := fmod(Time.get_ticks_msec() / 1000.0, 60.0)
	for h in [[minutes / 720.0, 0.45, 16.0], [fmod(minutes, 60.0) / 60.0, 0.68, 10.0], [sec / 60.0, 0.78, 3.0]]:
		draw_line(c, c + Vector2.from_angle(TAU * h[0] - PI / 2.0) * r * h[1], Color(1, 1, 1, 0.1), h[2], true)
	draw_circle(c, 16, Color(1, 1, 1, 0.12), true, -1, true)
