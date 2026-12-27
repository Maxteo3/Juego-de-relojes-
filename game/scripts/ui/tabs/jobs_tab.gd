extends VBoxContainer
## Pantalla "Encargos": lo que falta en cada uno, el plazo y el botón de entregar.

const Pricing = preload("res://scripts/core/pricing.gd")
const Jobs = preload("res://scripts/core/jobs.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal message(text: String)

var _list: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	add_child(_list)


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var lv := GameState.level()
	if lv < Jobs.MIN_LEVEL or not GameState.has_workbench():
		Kit.label(_list, "Los clientes te traen relojes para arreglar desde el nivel 2, cuando tienes el banco de relojero.", 15, Color(1, 1, 1, 0.75))
		return
	Kit.label(_list, "Encargos: %d de %d. Arréglalos en el banco (C: elegir reloj) y entrégalos aquí o allí." % [GameState.jobs.size(), Jobs.max_active(lv)], 14, Color(1, 1, 1, 0.75))
	if GameState.jobs.is_empty():
		Kit.label(_list, "Ahora no tienes ninguno. Atiende a los clientes que lleguen con un reloj en la mano.", 15)
	for j in GameState.jobs:
		_card(j)


func _card(j: Dictionary) -> void:
	var left: Array = Jobs.missing(j)
	var card := Kit.card(_list, Color(0.12, 0.2, 0.14) if left.is_empty() else Color(0.15, 0.16, 0.2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	Kit.label(v, "%s · %s" % [j["client"], j["watch"].display_name()], 18)
	for id in j["needs"]:
		var ok := Jobs.need_done(j["watch"], id)
		Kit.label(v, ("Hecho: " if ok else "Falta: ") + Jobs.need_name(id), 14, Color(0.5, 1, 0.6) if ok else Color(1, 0.8, 0.6))
	if not j["watch"].is_complete():
		Kit.label(v, "Falta: Montar todas las piezas", 14, Color(1, 0.8, 0.6))
	var days: int = int(j["due"]) - GameState.day
	var due := "Vence hoy" if days <= 0 else ("Queda 1 día" if days == 1 else "Quedan %d días" % days)
	Kit.label(h, due, 15, Color(1, 0.55, 0.45) if days <= 0 else Color.WHITE)
	Kit.label(h, "%s\n+%d XP" % [Pricing.format_money(j["pay"]), j["xp"]], 15)
	var b := Kit.button(h, "Entregar", func(): _deliver(j))
	b.custom_minimum_size = Vector2(120, 0)
	b.disabled = not left.is_empty()


func _deliver(j: Dictionary) -> void:
	if GameState.deliver_job(j):
		message.emit("Encargo de %s entregado: %s y +%d XP." % [j["client"], Pricing.format_money(j["pay"]), j["xp"]])
	refresh()
