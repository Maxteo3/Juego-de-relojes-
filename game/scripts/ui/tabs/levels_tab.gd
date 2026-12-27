extends VBoxContainer
## Pantalla "Niveles": el camino completo y lo que trae cada nivel.

const Unlocks = preload("res://scripts/core/unlocks.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal message(text: String)

var _cards: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	for n in range(1, GameState.LEVEL_XP.size() + 1):
		var card := Kit.card(self, Color(0.15, 0.16, 0.2))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		card.add_child(h)
		var l := Kit.label(h, "Nivel %d" % n, 17)
		l.custom_minimum_size = Vector2(80, 0)
		var items := Kit.label(h, " · ".join(Unlocks.for_level(n)), 14)
		items.autowrap_mode = TextServer.AUTOWRAP_WORD
		items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var need := Kit.label(h, "", 14)
		_cards.append([card, need])


func refresh() -> void:
	var lv := GameState.level()
	for i in _cards.size():
		var n := i + 1
		_cards[i][0].modulate = Color.WHITE if n <= lv + 1 else Color(1, 1, 1, 0.55)
		var need: Label = _cards[i][1]
		need.modulate = Color(0.5, 1, 0.6) if n <= lv else Color(1, 0.85, 0.5)
		need.text = "Hecho" if n < lv else ("Estás aquí" if n == lv else "Faltan %d XP" % (int(GameState.LEVEL_XP[i]) - GameState.xp))
	if is_visible_in_tree():
		_show_current.call_deferred()


func _show_current() -> void:
	var sc := get_parent() as ScrollContainer
	if sc:
		sc.ensure_control_visible(_cards[mini(GameState.level() + 1, _cards.size() - 1)][0])
