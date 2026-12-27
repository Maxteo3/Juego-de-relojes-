extends Control
## Punto de mira: un puntito que se abre en un aro al apuntar a algo que se puede usar.

var active := false
var _t := 0.0


func _process(delta: float) -> void:
	var to := 1.0 if active else 0.0
	if _t != to:
		_t = move_toward(_t, to, delta * 8.0)
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, 2.6, Color(0, 0, 0, 0.45))
	draw_circle(c, 1.6, Color(1, 1, 1, 0.9))
	if _t > 0.0:
		var r := lerpf(2.0, 7.0, smoothstep(0.0, 1.0, _t))
		draw_arc(c, r, 0.0, TAU, 28, Color(0, 0, 0, 0.4 * _t), 3.0, true)
		draw_arc(c, r, 0.0, TAU, 28, Color(1, 1, 1, 0.95 * _t), 1.5, true)
