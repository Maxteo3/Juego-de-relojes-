class_name Disassembly
extends RefCounted
## Comprueba si se puede quitar o montar una pieza con la herramienta elegida.
## Devuelve "" si se puede, o el motivo que se enseña al jugador.


static func check_remove(w: WatchInstance, slot: StringName, tool: String) -> String:
	var s := w.slot_def(slot)
	if s == null or not w.is_installed(slot):
		return "Esa pieza no está montada"
	if not s.removable:
		return "Es la base del reloj: no se desmonta"
	var on_top := w.removal_blockers(slot)
	if not on_top.is_empty():
		return "Primero retira: " + _names(w, on_top)
	return _tool_error(w.part(slot), tool)


static func check_install(w: WatchInstance, slot: StringName, tool: String) -> String:
	if not w.loose.has(slot):
		return "Esa pieza no está en la bandeja"
	var missing := w.missing_supports(slot)
	if not missing.is_empty():
		return "Primero monta: " + _names(w, missing)
	var on_top := w.removal_blockers(slot)
	if not on_top.is_empty():
		return "Primero retira: " + _names(w, on_top)
	return _tool_error(w.part(slot), tool)


static func _tool_error(p: PartInstance, tool: String) -> String:
	var req := String(p.def.tool_required)
	if req != "" and tool != req:
		return "Necesitas: " + WorkTools.name_of(req)
	return ""


static func _names(w: WatchInstance, slots: Array[StringName]) -> String:
	var n: PackedStringArray = []
	for s in slots:
		var p := w.part(s)
		n.append(p.display_name() if p else String(s))
	return ", ".join(n)
