extends Control
## El emblema de una marca, dibujado con los mismos contornos que lleva el reloj.

var family := ""
var color := Color.WHITE


## `id`: reloj o familia ("ilvane_luna" o "ilvane").
static func make(id: String, side: float, tint: Color) -> Control:
	var m = new()
	m.family = id.get_slice("_", 0)
	m.color = tint
	m.custom_minimum_size = Vector2(side, side)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _draw() -> void:
	paint(self, family, size / 2.0, minf(size.x, size.y) / 2.0, color)


static func paint(on: CanvasItem, id: String, at: Vector2, r: float, tint: Color) -> void:
	for p in BrandLogo.scaled(id.get_slice("_", 0), r, at):
		on.draw_colored_polygon(p, tint)
		var edge: PackedVector2Array = p.duplicate()
		edge.append(p[0])
		on.draw_polyline(edge, tint, 1.0, true)
