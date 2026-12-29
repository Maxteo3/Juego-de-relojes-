class_name ModesPanel
extends "res://scripts/ui/panel_base.gd"
## Ventana de los modos del banco (tecla M).

const Kit = preload("res://scripts/ui/ui_kit.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const TABS := ["Construcción libre", "Reparación", "Desmontaje", "Desafíos", "Colección"]
const ABOUT := [
	"Arma un reloj desde cero. Elige el calibre, combina piezas de tus otros relojes y móntalas una por una.",
	"Un reloj parado con fallas escondidas. Desármalo, búscalas con la lupa y cambia lo que esté roto. Sin apuro y sin gastar.",
	"Una muestra impecable: sácale todas las piezas y vuelve a armarla. Se guarda tu mejor tiempo.",
	"Un reloj roto contra el reloj. Uno por rareza; el premio se cobra la primera vez.",
	"Entran los relojes con licencia y los usados que pasaron por tus manos. Tócalos para verlos por dentro.",
]
const DIM := Color(1, 1, 1, 0.55)

var bench  ## Workbench
var tab := 0
var _tabs: Array[Button] = []
var _about: Label
var _list: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	build("Modos del banco", Vector2(800, 500))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	var group := ButtonGroup.new()
	for i in TABS.size():
		var b := Kit.button(row, TABS[i], show_tab.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		_tabs.append(b)
	_about = Kit.label(body, "", 13, Color(1, 1, 1, 0.7))
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	_scroll.add_child(_list)


func open_panel() -> void:
	for t: String in BenchModes.collect():
		bench.hud.toast(t, false, 6.0)
	show_tab(tab)
	super.open_panel()


func show_tab(i: int) -> void:
	tab = i
	_tabs[i].button_pressed = true
	_about.text = ABOUT[i]
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	[_build, _repair, _strip, _challenges, _collection][i].call()


# ---------- Pestañas ----------

func _build() -> void:
	var m: BenchModes = bench.modes
	if m.kind == BenchModes.BUILD:
		_head("En el banco: " + m.build["name"])
		var row := _row()
		var name := LineEdit.new()
		name.text = m.build["name"]
		name.max_length = 24
		name.custom_minimum_size.x = 260
		name.text_changed.connect(func(t: String) -> void:
			if t.strip_edges() != "":
				m.build["name"] = t.strip_edges())
		row.add_child(name)
		Kit.label(row, "Calibre: " + m.watch.model.full_name(), 13, DIM)
		for g: String in BenchModes.GROUPS:
			_choice(m, g)
	if not GameState.creations.is_empty():
		_head("Tus creaciones (%d de %d)" % [GameState.creations.size(), BenchModes.MAX_BUILDS])
		for made: Dictionary in GameState.creations:
			if made == m.build:
				continue
			var w: WatchInstance = made["watch"]
			var row := _row()
			_name(row, made["name"], Color.WHITE)
			Kit.label(row, "%d/%d piezas" % [w.parts.size(), w.model.slots.size()], 13, DIM)
			Kit.button(row, "Al banco", func() -> void: bench.start_mode(m.open_build(made)))
			var del := Kit.button(row, "Borrar", Callable())
			del.pressed.connect(func() -> void:
				if del.text == "Borrar":
					del.text = "¿Seguro?"
					return
				BenchModes.delete_build(made)
				show_tab(tab))
	_head("Reloj nuevo: elige el calibre")
	if GameState.creations.size() >= BenchModes.MAX_BUILDS:
		Kit.label(_list, "Ya tienes %d creaciones: borra alguna para empezar otra." % BenchModes.MAX_BUILDS, 14, Color(1, 0.8, 0.6))
		return
	_watches(func(id: String) -> void: bench.start_mode(m.start_build(id)), func(_id: String) -> String: return "")


## Una fila con flechas para pasar de un diseño a otro.
func _choice(m: BenchModes, group: String) -> void:
	var opts := m.options(group)
	if opts.is_empty():
		return
	var row := _row()
	_name(row, group, Color.WHITE)
	var at := opts.find(m.current(group))
	var text := Kit.label(row, "", 14)
	text.custom_minimum_size.x = 230
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.text = title_of(opts[maxi(at, 0)])
	for step: int in [-1, 1]:
		var b := Kit.button(row, "◀" if step < 0 else "▶", func() -> void:
			bench.swap_parts(group, opts[posmod(opts.find(m.current(group)) + step, opts.size())])
			text.text = title_of(m.current(group)))
		b.disabled = opts.size() < 2
		if step < 0:
			row.move_child(b, text.get_index())


func _repair() -> void:
	var waiting: int = GameState.jobs.size()
	if waiting > 0:
		Kit.label(_list, "Además tienes %d encargo%s de clientes en «Cambiar reloj»: esos sí pagan." % [waiting, "" if waiting == 1 else "s"], 14, Color(1, 0.9, 0.6))
	for t in Rarity.TIERS.size():
		var c: Dictionary = BenchModes.CHALLENGES[t]
		var info := "%d rota%s" % [c["broken"], "" if c["broken"] == 1 else "s"]
		if c["dry"]:
			info += " · sin aceite"
		_tier(t, info, "reparar:%d" % t, func() -> void: bench.start_mode(bench.modes.start_repair(t)))


func _strip() -> void:
	_watches(func(id: String) -> void: bench.start_mode(bench.modes.start_strip(id)), func(id: String) -> String:
		var out := ""
		for k: Array in [["desmontar:", "sacar "], ["armar:", "armar "]]:
			if GameState.records.has(k[0] + id):
				out += ("  ·  " if out != "" else "") + k[1] + BenchModes.clock(GameState.records[k[0] + id])
		return out)


func _challenges() -> void:
	for t in Rarity.TIERS.size():
		var c: Dictionary = BenchModes.CHALLENGES[t]
		var info := "%s · %d rota%s" % [BenchModes.clock(c["time"]), c["broken"], "" if c["broken"] == 1 else "s"]
		if c["loose"] > 0:
			info += " · %d sueltas" % c["loose"]
		if c["dry"]:
			info += " · sin aceite"
		if not GameState.rewards.has("desafio:%d" % t):
			info += " · %s y %d XP" % [BenchModes.Pricing.format_money(c["money"]), c["xp"]]
		_tier(t, info, "desafio:%d" % t, func() -> void: bench.start_mode(bench.modes.start_challenge(t)))


func _collection() -> void:
	for t in Rarity.TIERS.size():
		var ids := BenchModes.all_of(t)
		var have := ids.filter(func(id: String) -> bool: return GameState.in_collection(id))
		_head("%s  %d/%d" % [Rarity.TIERS[t]["name"], have.size(), ids.size()], Rarity.TIERS[t]["color"])
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 6)
		_list.add_child(grid)
		for id: String in ids:
			var mine := have.has(id)
			var d := Catalog.get_watch(id)
			var text := title_of(id) if mine or t < Rarity.SECRET else "???"
			var b := Kit.button(grid, text, func() -> void: bench.start_mode(BenchModes.sample(id)))
			b.disabled = not mine
			b.custom_minimum_size.x = 182
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 13)
			if mine:
				b.add_theme_color_override("font_color", Rarity.TIERS[t]["color"])
			b.tooltip_text = "Míralo en el banco" if mine else ("Solo aparece usado" if d.is_empty() else "Licencia desde el nivel %d" % d["license_level"])


# ---------- Filas ----------

static func title_of(id: String) -> String:
	return Catalog.watch_name(id) if not Catalog.get_watch(id).is_empty() else BenchModes.model_of(id).full_name()


func _head(text: String, color := Color(0.7, 0.85, 1.0)) -> void:
	Kit.label(_list, text, 16, color)


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	_list.add_child(r)
	return r


func _name(row: Node, text: String, color: Color) -> void:
	var l := Kit.label(row, text, 15, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true


func _tier(t: int, info: String, record: String, go: Callable) -> void:
	var row := _row()
	var open := GameState.level() >= BenchModes.tier_level(t)
	_name(row, Rarity.TIERS[t]["name"], Rarity.TIERS[t]["color"] if open else DIM)
	if GameState.records.has(record):
		Kit.label(row, "Mejor: " + BenchModes.clock(GameState.records[record]), 13, Color(0.6, 1, 0.7))
	Kit.label(row, info, 13, DIM)
	var b := Kit.button(row, "Empezar" if open else "Nivel %d" % BenchModes.tier_level(t), go)
	b.disabled = not open
	b.custom_minimum_size.x = 96


## Los relojes desbloqueados, con un botón cada uno.
func _watches(go: Callable, note: Callable) -> void:
	for id: String in BenchModes.unlocked():
		var row := _row()
		_name(row, title_of(id), Rarity.color_of(id))
		Kit.label(row, note.call(id), 13, Color(0.6, 1, 0.7))
		Kit.label(row, "%d piezas" % BenchModes.model_of(id).slots.size(), 13, DIM)
		Kit.button(row, "Empezar", go.bind(id)).custom_minimum_size.x = 96
