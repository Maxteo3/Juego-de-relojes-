extends VBoxContainer
## Pantalla "Subastas": primero ves los lotes y revisas alguno; después se subastan en vivo, uno por uno.

const Pricing = preload("res://scripts/core/pricing.gd")
const Auction = preload("res://scripts/core/auction.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const MOODS := ["Tranquilo", "Lo piensa", "Duda mucho", "Se retiró"]
const MOOD_COLORS := [Color(0.6, 1, 0.7), Color(1, 0.9, 0.5), Color(1, 0.6, 0.4), Color(1, 1, 1, 0.4)]
const CALL_TEXT := ["", "A la una…", "A las dos…", "¡Adjudicado!"]

signal message(text: String)

var game := Auction.new()
var live := false      ## hay un lote en juego
var passing := false   ## lo dejaste pasar: va más rápido
var _between := false  ## terminó un lote; falta pasar al siguiente
var _shown_day := -1
var _root: VBoxContainer
var _price: Label
var _call: Label
var _log: Label
var _bid: Button
var _hard: Button
var _pass: Button
var _next: Button
var _rows: Array = []
var _stand: Node3D
var _lines: Array = []
var sfx := Sfx.new()


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(sfx)
	_root = VBoxContainer.new()
	_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root.add_theme_constant_override("separation", 10)
	add_child(_root)


func refresh() -> void:
	if (live or _between) and _shown_day == GameState.day:
		_update_live()
		return
	live = false
	_between = false
	_shown_day = GameState.day
	_clear()
	var err := GameState.auction_error()
	if err != "":
		Kit.label(_root, "Casa de subastas", 20, Color(0.7, 0.85, 1.0))
		Kit.label(_root, err, 16)
		return
	_lobby()


func _clear() -> void:
	_rows = []
	_stand = null
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()


# ---------- Antes de empezar ----------

func _lobby() -> void:
	var a := GameState.today_auction()
	var left := GameState.auction_looks_left()
	Kit.label(_root, "Subasta de hoy", 20, Color(0.7, 0.85, 1.0))
	Kit.label(_root, "Puedes revisar de cerca %s antes de empezar. Ojo: puede haber réplicas y piezas rotas." % (
		"1 lote" if left == 1 else "%d lotes" % left) if left > 0 else "Ya no te quedan revisiones para hoy.", 14, Color(1, 1, 1, 0.75))
	for i in a["lots"].size():
		if i >= int(a["next"]):
			_lot_card(a, i, left)
	var go := Kit.button(_root, "Empezar la subasta" if int(a["next"]) == 0 else "Seguir con la subasta", start_lot)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.custom_minimum_size = Vector2(260, 42)


func _lot_card(a: Dictionary, i: int, left: int) -> void:
	var w: WatchInstance = a["lots"][i]
	var card := Kit.card(_root, Color(0.24, 0.2, 0.1) if w.edition > 0 else Color(0.15, 0.16, 0.2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	Kit.label(v, "Lote %d · %s" % [i + 1, w.display_name()], 17)
	Kit.label(v, Rarity.name_of(w.model.id), 13, Rarity.color_of(w.model.id))
	Kit.label(v, "%s · parece valer %s" % ["Anda" if w.is_running() else "No anda", Pricing.format_money(Valuation.estimate(w))], 14, Color(1, 1, 1, 0.75))
	var seen: bool = a["seen"].has(i)
	if seen:
		var t := GameState.auction_report(w)
		Kit.label(v, t[0], 14, t[1])
	var b := Kit.button(h, "Revisado" if seen else "Revisar", func():
		GameState.inspect_lot(i)
		refresh())
	b.custom_minimum_size = Vector2(120, 0)
	b.disabled = seen or left <= 0


# ---------- En vivo ----------

func start_lot() -> void:
	var a := GameState.today_auction()
	if a.is_empty() or int(a["next"]) >= a["lots"].size():
		_between = false
		refresh()
		return
	if GameState.safe_free() <= 0:
		message.emit(GameState.SAFE_FULL)
		_between = false
		refresh()
		return
	var i := int(a["next"])
	GameState.auction["next"] = i + 1
	var w: WatchInstance = a["lots"][i]
	game.start(w, int(a["level"]), int(a["seed"]) + i * 7919)
	live = true
	passing = false
	_between = false
	_lines = ["Sale el lote %d: %s." % [i + 1, w.display_name()]]
	_build_live(w, i, a)
	_update_live()


func _build_live(w: WatchInstance, i: int, a: Dictionary) -> void:
	_clear()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	_root.add_child(h)
	h.add_child(_view(w))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	Kit.label(mid, "Lote %d de %d · %s" % [i + 1, a["lots"].size(), w.display_name()], 17)
	Kit.label(mid, Rarity.name_of(w.model.id), 13, Rarity.color_of(w.model.id))
	var info := "Parece valer %s" % Pricing.format_money(Valuation.estimate(w))
	Kit.label(mid, info, 14, Color(1, 1, 1, 0.75))
	if a["seen"].has(i):
		var t := GameState.auction_report(w)
		Kit.label(mid, t[0], 14, t[1])
	_price = Kit.label(mid, "", 40)
	_call = Kit.label(mid, "", 20)
	_log = Kit.label(mid, "", 13, Color(1, 1, 1, 0.7))
	_log.custom_minimum_size = Vector2(0, 78)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	h.add_child(side)
	for r in game.rivals:
		var d: Dictionary = Auction.RIVALS[r["who"]]
		var c := Kit.card(side, Color(0.15, 0.16, 0.2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		c.add_child(v)
		var name_l := Kit.label(v, d["name"], 16)
		var note := Kit.label(v, d["note"], 12, Color(1, 1, 1, 0.6))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		_rows.append([name_l, Kit.label(v, "", 14), d["name"]])
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_root.add_child(row)
	_bid = Kit.button(row, "", func(): bid(false))
	_hard = Kit.button(row, "", func(): bid(true))
	_pass = Kit.button(row, "Dejarlo pasar", pass_lot)
	_next = Kit.button(row, "", start_lot)
	for b in [_bid, _hard, _pass, _next]:
		b.custom_minimum_size = Vector2(190, 44)


## El reloj girando despacio, en su propio mundo 3D pequeño.
func _view(w: WatchInstance) -> Control:
	var box := SubViewportContainer.new()
	box.custom_minimum_size = Vector2(230, 260)
	box.stretch = true
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.14, 0.18)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28
	cam.near = 0.01
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.18, 0.22), Vector3(0, 0.045, 0))
	_stand = Node3D.new()
	vp.add_child(_stand)
	var m := WatchDisplay.create(w.model_key(), true)
	if m:
		_stand.add_child(m)
		m.add_child(WatchDisplay.cushion())
	return box


func bid(hard: bool) -> void:
	if not live or passing or not game.bid(GameState.money, hard):
		return
	_say("Tú: %s%s" % [Pricing.format_money(game.price), "  ¡puja fuerte!" if hard else ""])
	sfx.play_sfx("install")
	_update_live()


func pass_lot() -> void:
	if live and game.leader != Auction.PLAYER:
		passing = true
		_say("Lo dejas pasar.")
		_update_live()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return  # con el ordenador cerrado, la subasta te espera
	if _stand and is_instance_valid(_stand):
		_stand.rotation.y = sin(Time.get_ticks_msec() * 0.0006) * 0.6
	if live:
		step_live(delta * (5.0 if passing else 1.0))


func step_live(delta: float) -> void:
	var ev := game.advance(delta)
	for e in ev:
		match e["type"]:
			"bid":
				_say("%s: %s" % [_rows[e["who"]][2], Pricing.format_money(game.price)])
				sfx.play_sfx("tool")
			"out":
				_say("%s se retira." % _rows[e["who"]][2])
			"call":
				sfx.play_sfx("install")
			"end":
				_finish()
	if not ev.is_empty():
		_update_live()


func _finish() -> void:
	live = false
	_between = true
	if game.leader == Auction.PLAYER:
		var xp := GameState.win_lot(game.watch, game.price)
		_say("¡Es tuyo por %s! +%d XP. Está en tu caja fuerte." % [Pricing.format_money(game.price), xp])
		sfx.play_sfx("reveal")
		message.emit("Ganaste la subasta: %s por %s." % [game.watch.display_name(), Pricing.format_money(game.price)])
	elif game.leader == Auction.NOBODY:
		_say("Nadie pujó: el lote se retira.")
	else:
		_say("Se lo lleva %s por %s." % [_rows[game.leader][2], Pricing.format_money(game.price)])


func _say(t: String) -> void:
	_lines.append(t)
	if _lines.size() > 4:
		_lines.pop_front()


func _update_live() -> void:
	var mine := game.leader == Auction.PLAYER
	_price.text = Pricing.format_money(game.price)
	_price.modulate = Color(0.5, 1, 0.6) if mine else Color.WHITE
	var who := "Precio de salida" if game.leader == Auction.NOBODY else ("Vas ganando" if mine else "Va ganando " + str(_rows[game.leader][2]))
	_call.text = "%s   %s" % [who, CALL_TEXT[game.call]]
	_call.modulate = Color(1, 0.85, 0.4) if game.call > 0 else Color.WHITE
	_log.text = "\n".join(_lines)
	for i in _rows.size():
		var m := game.mood(i)
		_rows[i][1].text = MOODS[m] if game.leader != i else MOODS[m] + " · va ganando"
		_rows[i][1].modulate = MOOD_COLORS[m]
		_rows[i][0].modulate.a = 0.45 if m == 3 else 1.0
	for b in [_bid, _hard, _pass]:
		b.visible = not _between
	_bid.text = "Pujar %s (Espacio)" % Pricing.format_money(game.next_price())
	_hard.text = "Puja fuerte %s" % Pricing.format_money(game.next_price(true))
	_bid.disabled = passing or not game.can_bid(GameState.money)
	_hard.disabled = passing or not game.can_bid(GameState.money, true)
	_pass.disabled = passing or mine
	_next.visible = _between
	var a := GameState.today_auction()
	_next.text = "Siguiente lote" if not a.is_empty() and int(a["next"]) < a["lots"].size() else "Terminar"


func _input(event: InputEvent) -> void:
	if live and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		bid(false)
		get_viewport().set_input_as_handled()
