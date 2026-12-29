extends "res://scripts/world/case_base.gd"
## Vitrina de relojes nuevos: guarda hasta `capacity` relojes de un único modelo.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
## Altura (fracción) de la superficie donde se apoyan los relojes en cada modelo realista;
## lo que sobresale por encima es marco o remate.
const MODEL_TOP := {"case_small": 0.96}
## Estantes del modelo realista de la vitrina de pared (alturas en metros).
const WALL_MODEL_SHELVES := [0.71, 1.09, 1.53]

var capacity := 4
var tolerance := 0.0  ## los clientes aceptan este % más de precio
var watch_id := ""
var count := 0
var on_price: Callable = Callable()  ## abre la ventana del precio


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
		# El vidrio delantero va desde el primer estante hasta el techo del mueble.
		var levels: Array = WALL_MODEL_SHELVES if ModelLibrary.has("mueble_case_wall") else [0.55, 1.2]
		var glass_y: float = levels[0] - 0.05
		_add_panes(glass_y, size.y - 0.04)
		_make_slots(levels, 1)
	else:
		var cab_h := size.y - GLASS_H
		var body_color := Color(0.1, 0.1, 0.12) if type_id == "case_island" else wood
		Geo.box_mesh(self, Vector3(size.x, cab_h, size.z), Vector3(0, cab_h / 2, 0), body_color)
		_add_lid(cab_h)
		if type_id == "case_island":
			Geo.box_mesh(self, Vector3(size.x + 0.02, 0.03, size.z + 0.02), Vector3(0, cab_h, 0), Color(0.85, 0.68, 0.3))
		_make_slots([cab_h + 0.02], 2 if size.z >= 0.75 else 1)
	refresh()


## El mueble realista ocupa el cuerpo; arriba queda la urna de vidrio con los relojes.
func _model_fit() -> Vector3:
	if type_id == "case_wall":
		return size
	return Vector3(size.x, (size.y - GLASS_H) / float(MODEL_TOP.get(type_id, 1.0)), size.z)


## Reparte los huecos en estantes (alturas `levels`) y filas.
func _make_slots(levels: Array, rows: int) -> void:
	var per_level := int(ceil(float(capacity) / levels.size()))
	var cols := int(ceil(float(per_level) / rows))
	var sx := size.x / cols
	var sz := minf(0.34, size.z * 0.85 / rows)
	for y in levels:
		for r in rows:
			for c in cols:
				if _holders.size() >= capacity:
					break
				var pos := Vector3(-size.x / 2 + sx * (c + 0.5), y, (r - (rows - 1) / 2.0) * sz)
				Geo.box_mesh(self, Vector3(sx * 0.8, 0.02, sz * 0.9), pos, Color(0.92, 0.9, 0.85)).set_meta("keep", true)
				_add_holder(pos + Vector3(0, 0.01, 0))


func can_accept(id: String) -> bool:
	return id != "" and count < capacity and (watch_id == "" or watch_id == id)


## `from`: desde dónde llega volando (posición global), por ejemplo la caja del jugador.
func add_one(id: String, from := Vector3.INF) -> bool:
	if not can_accept(id):
		return false
	watch_id = id
	count += 1
	_show(count - 1, id, Catalog.watch_color(id), from)
	return true


## `to`: la mano que se lo lleva (null: desaparece sin más).
func take_one(to: Node3D = null, wait := 0.45) -> String:
	if count <= 0:
		return ""
	var id := watch_id
	count -= 1
	_fly_out(count, to, wait)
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
	add_one(box.take_one(), box.global_position + Vector3(0, 0.2, 0))
	if box.count <= 0:
		player.release_box(box)
		box.vanish()


func take_watch(player) -> void:
	player.carry.take_new(self)


func place_watch(player) -> void:
	player.carry.put_new(self)


func refresh() -> void:
	for i in _holders.size():
		_show(i, watch_id if i < count else "", Catalog.watch_color(watch_id))


func to_save() -> Dictionary:
	var d := super.to_save()
	if count > 0:
		d["stock_id"] = watch_id
		d["stock_count"] = count
	return d


func get_prompt(player) -> String:
	attend(player)
	if player.held_box:
		if not player.held_box.is_stock():
			return ""
		if player.held_box.count > 0 and can_accept(player.held_box.watch_id):
			return "Clic: Colocar"
		if player.held_box.count <= 0:
			return ""
		return "Llena" if count >= capacity else "Tiene otro modelo"
	if player.held_watch:
		var err: String = player.carry.new_case_error(self)
		return "Clic: Colocar" if err == "" else err
	if count == 0:
		return "M: Mover · B: Guardar"
	var p := GameState.get_price(watch_id)
	return "Clic: Agarrar · E: Precio · M: Mover · B: Guardar · %s · %s (%s) · %d/%d" % [Catalog.watch_name(watch_id), Pricing.format_money(p),
		Pricing.versus(p, int(Catalog.get_watch(watch_id)["market"])), count, capacity]


func interact(player) -> void:
	if count > 0 and player.held_box == null and player.held_watch == null and on_price.is_valid():
		on_price.call(self)
