extends Control
## Pantalla "Subastas": primero el catálogo, donde revisas algún lote; después la sala en vivo, con la
## subastadora, los rivales y el martillo que cae si nadie más puja.

const Pricing = preload("res://scripts/core/pricing.gd")
const Auction = preload("res://scripts/core/auction.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Room = preload("res://scripts/ui/auction_room.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const MOODS := ["Tranquilo", "Lo piensa", "Duda mucho", "Se retiró"]
const MOOD_COLORS := [Color(0.6, 1, 0.7), Color(1, 0.9, 0.5), Color(1, 0.6, 0.4), Color(1, 1, 1, 0.45)]
const CALL_TEXT := ["", "A la una…", "A las dos…", "¡Adjudicado!"]
const GOLD := Color(1.0, 0.82, 0.42)

signal message(text: String)

var game := Auction.new()
var live := false      ## hay un lote en juego
var passing := false   ## lo dejaste pasar: va más rápido
var _between := false  ## terminó un lote; falta pasar al siguiente
var _shown_day := -1
var _entered := -1     ## día en que ya se vio la entrada del catálogo
var _root: Control
var room
var cards: Array = []  ## tarjetas del catálogo
var _price: Label
var _call: Label
var _bar: ProgressBar
var _bar_fill: StyleBoxFlat
var _bid: Button
var _hard: Button
var _pass: Button
var _next: Button
var _rows: Array = []  ## por rival: [cartel, estado, nombre]
var _shown_price := 0.0
var _price_tw: Tween
var sfx := Sfx.new()


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	add_child(sfx)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)


func refresh() -> void:
	if (live or _between) and _shown_day == GameState.day:
		_update_live()
		return
	live = false
	_between = false
	_shown_day = GameState.day
	if not is_visible_in_tree():
		return
	_clear()
	var err := GameState.auction_error()
	if err != "":
		_closed(err)
	else:
		_lobby()


func _clear() -> void:
	_rows = []
	cards = []
	room = null
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()


func _full(n: Control) -> Control:
	n.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(n)
	return n


# ---------- Cerrada ----------

func _closed(err: String) -> void:
	room = _full(Room.new())
	room.modulate = Color(0.45, 0.45, 0.5)
	var c := _full(CenterContainer.new())
	var card := Kit.card(c, Color(0.08, 0.06, 0.07, 0.9), GOLD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	Kit.label(v, "Casa de subastas", 28, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.label(v, err, 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop(card, 0.0)


## Aparece creciendo.
func _pop(n: Control, wait: float) -> void:
	n.modulate.a = 0.0
	n.scale = Vector2.ONE * 0.85
	n.resized.connect(func() -> void: n.pivot_offset = n.size / 2.0)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "modulate:a", 1.0, 0.2).set_delay(wait)
	tw.tween_property(n, "scale", Vector2.ONE, 0.35).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------- Catálogo ----------

func _lobby() -> void:
	var a := GameState.today_auction()
	var left := GameState.auction_looks_left()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_full(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	Kit.label(titles, "Subasta de hoy", 26, GOLD)
	Kit.label(titles, "Ojo: puede haber réplicas y piezas rotas. Revisar un lote te lo dice antes de pujar.", 15, Color(1, 1, 1, 0.75))
	var eye := Kit.card(head, Color(0.16, 0.2, 0.28))
	Kit.label(eye, "Revisiones: %d" % left if left > 0 else "Sin revisiones", 17, Color(0.65, 0.85, 1.0) if left > 0 else Color(1, 1, 1, 0.5))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var fresh := _entered != GameState.day
	_entered = GameState.day
	for i in range(int(a["next"]), a["lots"].size()):
		var c := _lot_card(row, a, i, left)
		if fresh:
			_pop(c, 0.08 * cards.size())
		cards.append(c)
	var go := Kit.button(v, "Entrar a la sala" if int(a["next"]) == 0 else "Volver a la sala", start_lot)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.custom_minimum_size = Vector2(300, 50)
	go.add_theme_font_size_override("font_size", 20)


func _lot_card(row: Control, a: Dictionary, i: int, left: int) -> PanelContainer:
	var w: WatchInstance = a["lots"][i]
	var special := w.edition > 0
	var card := Kit.card(row, Color(0.2, 0.165, 0.09) if special else Color(0.13, 0.145, 0.19), GOLD if special else Color(0.3, 0.34, 0.42))
	card.custom_minimum_size.x = 200
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_entered.connect(func() -> void: _lift(card, 1.03))
	card.mouse_exited.connect(func() -> void: _lift(card, 1.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	Kit.label(v, "LOTE %d%s" % [i + 1, "  ★ Edición especial" if special else ""], 14, GOLD if special else Color(0.65, 0.85, 1.0))
	var p = Preview.new()
	p.spin = true
	p.setup(Vector2(150, 84))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	p.show_watch(w.model_key())
	_wrap(v, w.display_name(), 17, Color.WHITE)
	Kit.label(v, Rarity.name_of(w.model.id), 13, Rarity.color_of(w.model.id))
	_wrap(v, "%s · parece valer %s" % ["Anda" if w.is_running() else "No anda", Pricing.format_money(Valuation.estimate(w))], 14, Color(1, 1, 1, 0.75))
	var seen: bool = a["seen"].has(i)
	if seen:
		var t := GameState.auction_report(w)
		_wrap(v, t[0], 14, t[1])
	var b := Kit.button(v, "Revisado" if seen else "Revisar de cerca", func():
		GameState.inspect_lot(i)
		sfx.play_sfx("tool")
		refresh()
		if i - int(a["next"]) < cards.size():
			_pop(cards[i - int(a["next"])], 0.0))
	b.custom_minimum_size.y = 36
	b.disabled = seen or left <= 0
	return card


func _lift(card: Control, k: float) -> void:
	card.pivot_offset = card.size / 2.0
	card.create_tween().tween_property(card, "scale", Vector2.ONE * k, 0.12)


func _wrap(parent: Node, text: String, px: int, color: Color) -> Label:
	var l := Kit.label(parent, text, px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------- En vivo ----------

func start_lot() -> void:
	var a := GameState.today_auction()
	if a.is_empty() or int(a["next"]) >= a["lots"].size():
		_between = false
		refresh()
		return
	if GameState.used_free() <= 0:
		message.emit(GameState.NO_ROOM)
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
	_build_live(w, i, a)
	_update_live()


func _build_live(w: WatchInstance, i: int, a: Dictionary) -> void:
	var keep = room if room and is_instance_valid(room) else null
	if keep:
		_root.remove_child(keep)
	_clear()
	room = _full(keep if keep else Room.new())
	room.set_lot(w, game.rivals)
	# Ficha del lote, en una franja arriba (abajo están las caras).
	var card := Kit.card(_root, Color(0.07, 0.06, 0.08, 0.85), GOLD if w.edition > 0 else Color(0, 0, 0, 0))
	(card.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(7)
	card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	card.offset_left = 8
	card.offset_right = -8
	card.offset_top = 8
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)
	Kit.label(v, "LOTE %d DE %d" % [i + 1, a["lots"].size()], 15, GOLD)
	Kit.label(v, w.display_name(), 17)
	Kit.label(v, Rarity.name_of(w.model.id), 14, Rarity.color_of(w.model.id))
	Kit.label(v, "Parece valer %s" % Pricing.format_money(Valuation.estimate(w)), 15, Color(1, 1, 1, 0.8))
	var t := GameState.auction_report(w) if a["seen"].has(i) else ["No lo revisaste", Color(1, 1, 1, 0.5)]
	var info := _wrap(v, t[0], 14, t[1])
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pop(card, 0.0)
	# Un cartel sobre la cabeza de cada rival.
	for r in game.rivals:
		var d: Dictionary = Auction.RIVALS[r["who"]]
		var c := Kit.card(_root, Color(0.07, 0.06, 0.08, 0.8))
		(c.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(6)
		c.tooltip_text = d["note"]
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", -2)
		c.add_child(rv)
		var name_l := Kit.label(rv, d["name"], 15)
		var mood := Kit.label(rv, "", 13)
		for l: Label in [name_l, mood]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.append([c, mood, d["name"]])
	# Precio, tiempo y botones, abajo.
	var low := VBoxContainer.new()
	low.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.offset_bottom = -8
	low.add_theme_constant_override("separation", 4)
	_root.add_child(low)
	_price = Kit.label(low, "", 46)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.resized.connect(func() -> void: _price.pivot_offset = _price.size / 2.0)
	_call = Kit.label(low, "", 19)
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [_price, _call]:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.04))
		l.add_theme_constant_override("outline_size", 12)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(520, 10)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar_fill = StyleBoxFlat.new()
	_bar_fill.set_corner_radius_all(5)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.03, 0.04, 0.8)
	back.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("fill", _bar_fill)
	_bar.add_theme_stylebox_override("background", back)
	low.add_child(_bar)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	low.add_child(row)
	_bid = Kit.button(row, "", func(): bid(false))
	_hard = Kit.button(row, "", func(): bid(true))
	_pass = Kit.button(row, "Dejarlo pasar", pass_lot)
	_next = Kit.button(row, "", start_lot)
	for b in [_bid, _hard, _pass, _next]:
		b.custom_minimum_size = Vector2(210, 48)
		b.add_theme_font_size_override("font_size", 17)
	_shown_price = game.price
	_bubble(room.host_pos(), "¡Lote %d! Sale en %s" % [i + 1, Pricing.format_money(game.price)], GOLD)


## Globo de diálogo que sube y se borra solo.
func _bubble(at: Vector2, text: String, color: Color) -> void:
	var c := Kit.card(_root, Color(0.98, 0.97, 0.94), color)
	(c.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.label(c, text, 17, Color(0.12, 0.1, 0.12))
	var s := c.get_combined_minimum_size()
	c.position = (at - Vector2(s.x / 2.0, s.y)).clamp(Vector2(4, 4), (size - s - Vector2(4, 4)).max(Vector2(4, 4)))
	c.pivot_offset = Vector2(s.x / 2.0, s.y)
	c.scale = Vector2.ONE * 0.3
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.1)
	tw.tween_property(c, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(c, "position:y", c.position.y - 18.0, 0.3)
	tw.tween_callback(c.queue_free)


## Sello grande en el centro al terminar.
func _stamp(text: String, sub: String, color: Color) -> void:
	var c := Kit.card(_root, Color(0.07, 0.05, 0.07, 0.9), color)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	c.add_child(v)
	Kit.label(v, text, 36, color).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.label(v, sub, 17).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := c.get_combined_minimum_size()
	c.position = Vector2((size.x - s.x) / 2.0, size.y * 0.3 - s.y / 2.0)
	c.pivot_offset = s / 2.0
	c.rotation = -0.05
	c.scale = Vector2.ONE * 2.4
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "modulate:a", 1.0, 0.15)


func bid(hard: bool) -> void:
	if not live or passing or not game.bid(GameState.money, hard):
		return
	room.bid(Auction.PLAYER)
	_bubble(Vector2(size.x * 0.66, size.y * 0.56), "Tú: %s%s" % [Pricing.format_money(game.price), "  ¡puja fuerte!" if hard else ""], Color(0.3, 0.75, 0.4))
	sfx.play_sfx("install")
	_update_live()


func pass_lot() -> void:
	if live and game.leader != Auction.PLAYER:
		passing = true
		_update_live()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return  # con la pantalla cerrada, la subasta te espera
	if live:
		step_live(delta * (5.0 if passing else 1.0))
	_follow()


## Los carteles siguen a las cabezas y la barra se vacía hasta que cae el martillo.
func _follow() -> void:
	if room and not _rows.is_empty():
		for i in _rows.size():
			var c: Control = _rows[i][0]
			c.position = room.head_pos(i) - Vector2(c.size.x / 2.0, c.size.y)
		var k := game.silence()
		_bar.value = 1.0 - k
		_bar_fill.bg_color = Color(0.4, 0.85, 0.5).lerp(Color(1, 0.3, 0.22), k)


func step_live(delta: float) -> void:
	var ev := game.advance(delta)
	for e in ev:
		match e["type"]:
			"bid":
				room.bid(e["who"])
				_bubble(room.head_pos(e["who"]) + Vector2(0, -42), "¡%s!" % Pricing.format_money(game.price), Color(0.9, 0.55, 0.25))
				sfx.play_sfx("tool")
			"out":
				room.out(e["who"])
				_bubble(room.head_pos(e["who"]) + Vector2(0, -42), "Me retiro", Color(0.6, 0.6, 0.6))
			"call":
				room.hammer()
				_bubble(room.host_pos(), CALL_TEXT[e["n"]], GOLD)
				sfx.play_sfx("install")
			"end":
				_finish()
	if not ev.is_empty():
		_update_live()


func _finish() -> void:
	live = false
	_between = true
	room.finish(game.leader)
	if game.leader == Auction.PLAYER:
		var xp := GameState.win_lot(game.watch, game.price)
		_stamp("¡Es tuyo!", "%s · +%d XP · Está %s" % [Pricing.format_money(game.price), xp, GameState.place_name(game.watch)], Color(0.5, 1, 0.6))
		sfx.play_sfx("reveal")
		message.emit("Ganaste la subasta: %s por %s." % [game.watch.display_name(), Pricing.format_money(game.price)])
	elif game.leader == Auction.NOBODY:
		_stamp("Sin ofertas", "El lote se retira", Color(0.75, 0.75, 0.8))
	else:
		_stamp("¡Vendido!", "Se lo lleva %s por %s" % [_rows[game.leader][2], Pricing.format_money(game.price)], GOLD)


func _set_price(x: float) -> void:
	_shown_price = x
	_price.text = Pricing.format_money(int(round(x / 100.0) * 100.0) if absf(x - game.price) > 1.0 else game.price)


func _update_live() -> void:
	_follow()
	var mine := game.leader == Auction.PLAYER
	if not is_equal_approx(_shown_price, game.price):  # el precio sube contando y da un salto
		if _price_tw:
			_price_tw.kill()
		_price_tw = _price.create_tween().set_parallel(true)
		_price_tw.tween_method(_set_price, _shown_price, float(game.price), 0.3)
		_price.scale = Vector2.ONE * 1.25
		_price_tw.tween_property(_price, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif _price.text == "":
		_set_price(game.price)
	_price.modulate = Color(0.5, 1, 0.6) if mine else Color.WHITE
	var who := "Precio de salida" if game.leader == Auction.NOBODY else ("Vas ganando" if mine else "Va ganando " + str(_rows[game.leader][2]))
	_call.text = "%s   %s" % [who, CALL_TEXT[game.call]]
	_call.modulate = Color(1, 0.85, 0.4) if game.call > 0 else Color.WHITE
	for i in _rows.size():
		var m := game.mood(i)
		_rows[i][1].text = MOODS[m]
		_rows[i][1].modulate = MOOD_COLORS[m]
		_rows[i][0].modulate.a = 0.5 if m == 3 else 1.0
		var box: StyleBoxFlat = _rows[i][0].get_theme_stylebox("panel")
		box.border_color = GOLD
		box.set_border_width_all(2 if game.leader == i else 0)
	for b in [_bid, _hard, _pass]:
		b.visible = not _between
	_bar.visible = not _between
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
