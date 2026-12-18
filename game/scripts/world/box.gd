extends StaticBody3D
## Caja de cartón con relojes de un solo modelo.

const Geo = preload("res://scripts/world/geo.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const SIZE := Vector3(0.5, 0.4, 0.4)

var watch_id := ""
var count := 0
var _label: Label3D


func setup(id: String, qty: int) -> void:
	watch_id = id
	count = qty
	add_to_group("boxes")
	Geo.box_mesh(self, SIZE, Vector3.ZERO, Color(0.72, 0.55, 0.33))
	Geo.box_mesh(self, Vector3(0.52, 0.06, 0.1), Vector3(0, 0.18, 0), Catalog.watch_color(id))
	Geo.box_shape(self, SIZE)
	_refresh()


func set_held(held: bool) -> void:
	collision_layer = 0 if held else 1


func take_one() -> String:
	if count <= 0:
		return ""
	count -= 1
	_refresh()
	return watch_id


func _refresh() -> void:
	pass


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	return "Caja: %s x%d · E: coger" % [Catalog.watch_name(watch_id), count]


func interact(player) -> void:
	player.pick_up(self)
