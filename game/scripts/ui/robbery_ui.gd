extends "res://scripts/ui/panel_base.gd"
## Aviso de la mañana siguiente a un robo: qué falta y cómo evitarlo.

const Kit = preload("res://scripts/ui/ui_kit.gd")

var _list: Label
var _tip: Label


func _ready() -> void:
	build("¡Te robaron anoche!", Vector2(560, 300))
	_title.add_theme_color_override("font_color", Color(1, 0.5, 0.42))
	label(body, "Forzaron la entrada mientras la tienda estaba cerrada. Se llevaron:", 17)
	_list = label(body, "", 19)
	_tip = Kit.label(body, "", 15, Color(1, 0.9, 0.65))
	for l: Label in [_list, _tip]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Kit.button(body, "Entendido", close_panel).custom_minimum_size.y = 38


func show_losses(lines: Array) -> void:
	_list.text = "\n".join(lines.map(func(t): return "•  " + t))
	var safe := []
	if GameState.has_room("office"):
		safe.append("a la caja fuerte de la oficina")
	if GameState.has_room("storage"):
		safe.append("al almacén")
	_tip.text = "Consejo: los ladrones no llegan %s." % " ni ".join(safe) if not safe.is_empty() \
		else "Consejo: el almacén (nivel 10) y la caja fuerte de la oficina (nivel 22) están a salvo de los ladrones."
	open_panel()
