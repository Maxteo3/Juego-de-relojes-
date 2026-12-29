class_name WatchCarry
extends Node
## El reloj que llevas en la mano: se coge de una vitrina, de la caja fuerte o del banco de
## relojero, y se deja en cualquiera de ellos. Mientras tanto su sitio es "hand".

const WatchFactoryScript = preload("res://data/runtime/watch_factory.gd")
const Geo = preload("res://scripts/world/geo.gd")
## Dónde se apoya sobre el banco (desde el centro del mueble; el tapete está a 85,5 cm).
const BENCH_SPOT := Vector3(-0.2, 0.855, 0.12)

var store                       ## main.gd
var watch: WatchInstance = null
var _from = null                ## vitrina de la que salió (WeakRef), para G
var _on_bench: Node3D           ## el reloj que se ve sobre el banco
var _on_bench_watch: WatchInstance = null


func setup(p_store) -> void:
	store = p_store
	store.player.carry = self
	GameState.inventory_changed.connect(sync_bench)


# ---------- Coger ----------

func can_take() -> bool:
	return watch == null and store.player.held_box == null


## Un reloj nuevo de su vitrina: deja de ser "uno de tantos" y pasa a ser un reloj concreto.
func take_new(case_node) -> bool:
	if not can_take() or case_node.count <= 0:
		return false
	var at: Transform3D = case_node.watch_xf(case_node.count - 1)
	var w := WatchFactoryScript.brand_new(case_node.take_one())
	w.list_price = maxi(100, GameState.get_price(w.model_key()))
	case_node.open_glass(0.7)
	_hold(w, at, case_node)
	GameState.used_inventory.append(w)
	GameState.inventory_changed.emit()
	return true


func take_used(case_node, i: int) -> bool:
	if not can_take() or i < 0 or case_node.slots[i] == null:
		return false
	var at: Transform3D = case_node.watch_xf(i)
	var w: WatchInstance = case_node.remove_at(i)
	case_node.open_glass(0.7)
	_hold(w, at, case_node)
	GameState.inventory_changed.emit()
	return true


## Uno guardado en la caja fuerte (`at`: el estante).
func take_stored(w: WatchInstance, at: Transform3D) -> bool:
	if not can_take() or not GameState.storage_watches().has(w):
		return false
	_leave_bench(w)
	_hold(w, at, null)
	GameState.inventory_changed.emit()
	return true


func take_from_bench() -> bool:
	var w := bench_watch()
	if not can_take() or w == null or not GameState.used_inventory.has(w):
		return false
	var at := _on_bench.global_transform if is_instance_valid(_on_bench) else Transform3D(Basis.IDENTITY, store.workbench().global_position + Vector3.UP)
	return take_stored(w, at)


func _hold(w: WatchInstance, at: Transform3D, from) -> void:
	watch = w
	w.location = "hand"
	_from = weakref(from) if from else null
	store.player.hold_watch(w, at)
	if not GameState.has_workbench():
		store.hud.toast("Para abrirlo te hace falta un banco de relojero (en la tablet, Muebles).", 4.0)


## La mano queda vacía. Devuelve el reloj; `shrink`: se guarda en el bolsillo.
func _release(shrink := false) -> WatchInstance:
	var w := watch
	watch = null
	_from = null
	store.player.release_watch(shrink)
	return w


# ---------- Dejar ----------

## Por qué un reloj no puede ir a esta vitrina de nuevos ("" = puede).
func new_case_error(case_node) -> String:
	if watch == null or not watch.is_new():
		return "Solo relojes nuevos"
	if case_node.can_accept(watch.model_key()):
		return ""
	return "Llena" if case_node.count >= case_node.capacity else "Tiene otro modelo"


func put_new(case_node) -> bool:
	if watch == null or new_case_error(case_node) != "":
		return false
	var at: Vector3 = store.player.hand_position()
	var w := _release()
	GameState.used_inventory.erase(w)
	GameState.vault.erase(w.uid)
	w.location = "sold"
	case_node.add_one(w.model_key(), at)
	GameState.inventory_changed.emit()
	return true


func used_case_error(case_node) -> String:
	if watch == null or not watch.is_complete():
		return "Le faltan piezas"
	return "" if case_node.free_slot() >= 0 else "Llena"


func put_used(case_node, i: int) -> bool:
	if used_case_error(case_node) != "":
		return false
	if i < 0 or case_node.slots[i] != null:
		i = case_node.free_slot()
	var at: Vector3 = store.player.hand_position()
	var w := _release()
	if w.list_price <= 0:
		w.list_price = maxi(100, Valuation.estimate(w))
	case_node.place(w, i, at)
	GameState.inventory_changed.emit()
	return true


## Lo apoya en el banco; el que hubiera encima vuelve a la caja fuerte. `then` se llama al llegar.
func put_on_bench(then := Callable()) -> bool:
	var table = store.workbench()
	if watch == null or table == null:
		return false
	var at: Vector3 = store.player.hand_position()
	var before := bench_watch()
	if before:
		_leave_bench(before)
		if GameState.used_inventory.has(before):
			store.hud.toast("%s queda %s." % [before.display_name(), GameState.place_name(before)])
	if store.bench.watch:  # una muestra de la marca, por ejemplo
		store.bench.set_watch(null)
	var w := _release()
	w.location = "bench"
	GameState.inventory_changed.emit()
	sync_bench()
	# Va de la mano al cojín, girándose desde donde estás tú hacia el frente del banco.
	var m: Node3D = _on_bench.get_child(0)
	var end := m.position
	var start := _on_bench.to_local(at)
	var turn := wrapf(store.player.global_rotation.y - table.global_rotation.y, -PI, PI)
	var go := func(t: float) -> void:
		m.position = start.lerp(end, t) + Vector3(0, 0.12 * sin(PI * t), 0)
		m.rotation = Vector3(0, turn * (1.0 - t), 0)
	go.call(0.0)
	var tw := m.create_tween()
	tw.tween_method(go, 0.0, 1.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if then.is_valid():
		tw.tween_callback(then)
	return true


## Al cajón del mostrador o, con la oficina, a la caja fuerte: donde se diga (`to_safe`) o de donde vino;
## si ahí no cabe, al otro.
func put_in_safe(to_safe = null) -> WatchInstance:
	if watch == null:
		return null
	var w := _release(true)
	var safe: bool = GameState.vault.has(w.uid) if to_safe == null else to_safe
	if (GameState.safe_free() if safe else GameState.drawer_free()) <= 0 and GameState.used_free() > 0:
		safe = not safe
	GameState.vault.erase(w.uid)
	if safe and GameState.has_room("office"):
		GameState.vault.append(w.uid)
	w.location = "storage"
	GameState.inventory_changed.emit()
	return w


## Tecla G: vuelve a la vitrina de donde salió, y si ya no se puede, a la caja fuerte.
func put_back() -> void:
	if watch == null:
		return
	var c = _from.get_ref() if _from else null
	if c and is_instance_valid(c) and not c.is_queued_for_deletion() and c.visible:
		if c.is_in_group("cases") and put_new(c):
			return
		if c.is_in_group("used_cases") and put_used(c, -1):
			return
	var w := put_in_safe()
	store.hud.toast("%s está %s." % [w.display_name(), GameState.place_name(w)])


# ---------- El reloj sobre el banco ----------

## El que está en el banco, tuyo o de un encargo (null si no hay).
func bench_watch() -> WatchInstance:
	for w: WatchInstance in GameState.bench_watches():
		if w.location == "bench":
			return w
	return null


## ¿Hay en el banco un reloj tuyo que te puedas llevar?
func can_take_bench() -> bool:
	return _on_bench_watch != null and GameState.used_inventory.has(_on_bench_watch)


func _leave_bench(w: WatchInstance) -> void:
	if store.bench.watch == w:
		store.bench.set_watch(null)
	if w.location == "bench":
		w.location = "storage"


## Pone o quita el reloj que se ve sobre el banco de la tienda.
func sync_bench() -> void:
	var table = store.workbench()
	var w := bench_watch() if table else null
	if w == _on_bench_watch and (w == null or (is_instance_valid(_on_bench) and _on_bench.get_parent() == table)):
		return
	if is_instance_valid(_on_bench):
		_on_bench.queue_free()
	_on_bench = null
	_on_bench_watch = w
	if w == null:
		return
	_on_bench = Node3D.new()
	_on_bench.name = "RelojEnBanco"
	var m := Geo.watch_model(_on_bench, w.case_color(), w.model_key(), true)
	if m.has_meta("cojin"):
		_on_bench.add_child(WatchDisplay.cushion())
	table.add_child(_on_bench)
	_on_bench.position = BENCH_SPOT
