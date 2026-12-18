extends "res://scripts/world/furniture.gd"
## Vitrina de relojes nuevos: guarda hasta `capacity` relojes de un único modelo.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const GLASS_H := 0.28

var capacity := 4
var tolerance := 0.0  ## los clientes aceptan este % más de precio
var watch_id := ""
var count := 0
var _slots: Array = []


func _build_visual() -> void:
	add_to_group("cases")
	capacity = int(def.get("capacity", 4))
	tolerance = float(def.get("tolerance", 0.0))
	var wood := Color(0.35, 0.22, 0.14)
	if type_id == "case_wall":
		Geo.box_mesh(self, Vector3(size.x, 0.5, size.z), Vector3(0, 0.25, 0), wood)
		Geo.box_mesh(self, Vector3(size.x, size.y - 0.5, 0.04), Vector3(0, 0.5 + (size.y - 0.5) / 2, -size.z / 2 + 0.02), wood.lightened(0.15))
		for sx in [-1, 1]:
			Geo.box_mesh(self, Vector3(0.04, size.y - 0.5, size.z), Vector3(sx * (size.x / 2 - 0.02), 0.5 + (size.y - 0.5) / 2, 0), wood)
		Geo.box_mesh(self, Vector3(size.x, 0.04, size.z), Vector3(0, size.y - 0.02, 0), wood)
		for y in [0.5, 1.15]:
			Geo.box_mesh(self, Vector3(size.x - 0.08, 0.03, size.z - 0.06), Vector3(0, y + 0.015, 0), Color(0.9, 0.88, 0.82))
		Geo.box_mesh(self, Vector3(size.x - 0.08, size.y - 0.54, 0.02), Vector3(0, 0.5 + (size.y - 0.52) / 2, size.z / 2 - 0.01), Color(0.75, 0.9, 1.0, 0.1))
		_make_slots([0.55, 1.2], 1)
	else:
		var cab_h := size.y - GLASS_H
		var body_color := Color(0.1, 0.1, 0.12) if type_id == "case_island" else wood
		Geo.box_mesh(self, Vector3(size.x, cab_h, size.z), Vector3(0, cab_h / 2, 0), body_color)
		Geo.box_mesh(self, Vector3(size.x, GLASS_H, size.z), Vector3(0, cab_h + GLASS_H / 2, 0), Color(0.75, 0.9, 1.0, 0.1))
		if type_id == "case_island":
			Geo.box_mesh(self, Vector3(size.x + 0.02, 0.03, size.z + 0.02), Vector3(0, cab_h, 0), Color(0.85, 0.68, 0.3))
		_make_slots([cab_h + 0.02], 2 if size.z >= 0.75 else 1)
	refresh()


## Reparte los huecos en estantes (alturas `levels`) y filas.
func _make_slots(levels: Array, rows: int) -> void:
	var per_level := int(ceil(float(capacity) / levels.size()))
	var cols := int(ceil(float(per_level) / rows))
	var sx := size.x / cols
	var sz := minf(0.34, size.z * 0.85 / rows)
	for y in levels:
		for r in rows:
			for c in cols:
				if _slots.size() >= capacity:
					break
				var pos := Vector3(-size.x / 2 + sx * (c + 0.5), y, (r - (rows - 1) / 2.0) * sz)
				Geo.box_mesh(self, Vector3(sx * 0.8, 0.02, sz * 0.9), pos, Color(0.92, 0.9, 0.85))
				var slot := Node3D.new()
				slot.position = pos + Vector3(0, 0.02, 0)
				add_child(slot)
				_slots.append(slot)


func can_accept(id: String) -> bool:
	return count < capacity and (watch_id == "" or watch_id == id)


func add_one(id: String) -> bool:
	if not can_accept(id):
		return false
	watch_id = id
	count += 1
	refresh()
	return true


func take_one() -> String:
	if count <= 0:
		return ""
	var id := watch_id
	count -= 1
	if count == 0:
		watch_id = ""
	refresh()
	return id


func set_stock(id: String, qty: int) -> void:
	watch_id = id if qty > 0 else ""
	count = clampi(qty, 0, capacity)
	refresh()


func place_from_box(box, player) -> void:
	if box.count <= 0 or not can_accept(box.watch_id):
		return
	add_one(box.take_one())
	if box.count <= 0:
		player.release_box(box)
		box.queue_free()


func refresh() -> void:
	for i in _slots.size():
		var slot: Node3D = _slots[i]
		for c in slot.get_children():
			c.queue_free()
		if i < count:
			var w := Geo.watch_model(slot, Catalog.watch_color(watch_id))
			w.scale = Vector3.ONE * 1.4


func to_save() -> Dictionary:
	var d := super.to_save()
	if count > 0:
		d["stock_id"] = watch_id
		d["stock_count"] = count
	return d


func get_prompt(player) -> String:
	if player.held_box:
		if player.held_box.count > 0 and can_accept(player.held_box.watch_id):
			return "Clic: colocar reloj"
		return "Esta vitrina tiene otro modelo o está llena"
	if count == 0:
		return "%s vacía · M: mover" % def.get("name", "Vitrina")
	return "%s · %s · %d/%d · M: mover" % [Catalog.watch_name(watch_id),
		Pricing.format_money(GameState.get_price(watch_id)), count, capacity]
