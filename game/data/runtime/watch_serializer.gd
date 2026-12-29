class_name WatchSerializer
extends RefCounted
## Guarda relojes concretos en JSON (nunca como .tres) y los vuelve a cargar.
## Solo carga modelos y piezas de las carpetas del juego.

const MODEL_DIR := "res://data/watches/"
const PART_DIR := "res://data/parts/"


static func to_dict(w: WatchInstance) -> Dictionary:
	return {"uid": w.uid, "model": w.model.resource_path, "auth": w.authenticity,
		"auth_checked": w.auth_checked, "auth_detected": w.auth_detected, "auth_passed": w.auth_passed,
		"location": w.location, "price": w.list_price,
		"rate": w.rate, "beat": w.beat, "edition": w.edition, "wound": w.wound, "factory": w.factory, "regulated": w.regulated, "precision": w.precision,
		"parts": _parts_to_dict(w.parts), "loose": _parts_to_dict(w.loose)}


static func _parts_to_dict(d: Dictionary) -> Dictionary:
	var out := {}
	for slot in d:
		var p: PartInstance = d[slot]
		var c := p.condition
		out[String(slot)] = {"def": p.def.resource_path, "integrity": c.integrity, "dirt": c.dirt,
			"polish": c.polish, "lub": c.lubrication, "orig": c.is_original, "defect": c.hidden_defect,
			"note": c.defect_note, "apparent": c.apparent_integrity, "revealed": c.revealed}
	return out


## Devuelve null si los datos no son válidos.
static func from_dict(d) -> WatchInstance:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var model_path := str(d.get("model", ""))
	if not _safe_path(model_path, MODEL_DIR):
		return null
	var model := load(model_path) as WatchModel
	if model == null:
		return null
	var w := WatchInstance.new(model)
	w.uid = str(d.get("uid", ""))
	w.authenticity = clampi(_int(d.get("auth"), 0), 0, 3)
	w.auth_checked = clampi(_int(d.get("auth_checked"), 0), 0, 3)
	w.auth_detected = d.get("auth_detected", false) == true
	w.auth_passed = d.get("auth_passed", false) == true
	w.location = str(d.get("location", "storage"))
	w.factory = d.get("factory", false) == true
	w.edition = clampi(_int(d.get("edition"), 0), 0, WatchInstance.EDITIONS.size() - 1)
	w.wound = clampf(_float(d.get("wound"), 0.6), 0.0, 1.0)
	w.list_price = max(0, _int(d.get("price"), 0))
	if d.has("rate"):
		w.rate = clampf(_float(d.get("rate"), 0.0), -300.0, 300.0)
		w.beat = clampf(_float(d.get("beat"), 0.0), -10.0, 10.0)
		w.regulated = d.get("regulated", false) == true
		w.precision = clampf(_float(d.get("precision"), 0.0), 0.0, 1.0)
	else:  # partida anterior al cronocomparador
		var rng := RandomNumberGenerator.new()
		rng.seed = w.uid.hash()
		w.randomize_rate(rng)
	var parts = d.get("parts", {})
	var loose = d.get("loose", {})
	if typeof(parts) != TYPE_DICTIONARY or typeof(loose) != TYPE_DICTIONARY:
		return null
	for s in model.slots:
		var key := String(s.slot)
		var raw = parts.get(key, loose.get(key))
		var home := key
		if raw == null and s.default_part.category >= PartDef.Category.BARREL:
			# Guardado cuando esta pieza venía dentro de otra: está como estaba la otra.
			while raw == null and WatchInstance.INSIDE_OF.has(StringName(home)):
				home = String(WatchInstance.INSIDE_OF[StringName(home)])
				raw = parts.get(home, loose.get(home))
			raw = _inside(raw, s)
		var p := _part_from_dict(raw, s)
		if p == null:
			return null
		if parts.has(home):
			w.parts[s.slot] = p
		else:
			w.loose[s.slot] = p
	if not w.is_installed(&"case"):
		return null
	return w


## Si la pieza de antes estaba rota, el daño queda en una sola de las que ahora van por separado.
const HEIRS := [&"minute_hand", &"third_wheel"]


static func _inside(whole, s: SlotDef):
	if typeof(whole) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = whole.duplicate()
	d["def"] = s.default_part.resource_path
	if not s.slot in HEIRS:
		if d.get("defect", false) == true:
			d["integrity"] = d.get("apparent", 100.0)
		d.merge({"defect": false, "note": ""}, true)
	return d


static func _part_from_dict(raw, s: SlotDef) -> PartInstance:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var def: PartDef = s.default_part
	var def_path := str(raw.get("def", ""))
	if _safe_path(def_path, PART_DIR):
		var loaded := load(def_path) as PartDef
		if loaded and loaded.category == s.default_part.category:
			def = loaded
	var c := PartCondition.new()
	c.integrity = clampf(_float(raw.get("integrity"), 100.0), 0.0, 100.0)
	c.dirt = clampf(_float(raw.get("dirt"), 0.0), 0.0, 100.0)
	c.polish = clampf(_float(raw.get("polish"), 100.0), 0.0, 100.0)
	c.lubrication = clampf(_float(raw.get("lub"), 100.0), 0.0, 100.0)
	c.is_original = raw.get("orig", true) == true
	c.hidden_defect = raw.get("defect", false) == true
	c.defect_note = str(raw.get("note", ""))
	c.apparent_integrity = clampf(_float(raw.get("apparent"), c.integrity), 0.0, 100.0)
	c.revealed = raw.get("revealed", false) == true
	return PartInstance.new(def, c)


static func _safe_path(p: String, dir: String) -> bool:
	return p.begins_with(dir) and p.ends_with(".tres") and not p.contains("..") and ResourceLoader.exists(p)


static func _int(v, fallback: int) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback


static func _float(v, fallback: float) -> float:
	return float(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback
