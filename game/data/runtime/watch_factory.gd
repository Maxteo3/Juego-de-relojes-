class_name WatchFactory
extends RefCounted
## Genera relojes de segunda mano con estado aleatorio y, a veces, un defecto oculto.

const DEFECTS := {
	PartDef.Category.MOVEMENT: "Eje del volante roto",
	PartDef.Category.CRYSTAL: "Grieta interna en el cristal",
	PartDef.Category.DIAL: "Esfera con manchas de humedad bajo el barniz",
	PartDef.Category.HANDS: "Aguja minutera doblada",
	PartDef.Category.CROWN: "Tija partida",
	PartDef.Category.CASEBACK: "Rosca del fondo dañada",
	PartDef.Category.BEZEL: "Muelle del bisel roto",
	PartDef.Category.STRAP: "Correa agrietada por dentro",
}


static func create(model: WatchModel, seed_value: int = 0, defect_chance: float = 0.7) -> WatchInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := WatchInstance.new(model)
	w.uid = "%s-%d" % [model.id, seed_value]
	for s in model.slots:
		var c := PartCondition.new()
		c.integrity = rng.randf_range(45.0, 100.0)
		c.apparent_integrity = c.integrity
		c.dirt = rng.randf_range(10.0, 85.0)
		c.polish = rng.randf_range(25.0, 90.0)
		c.lubrication = rng.randf_range(0.0, 70.0)
		w.parts[s.slot] = PartInstance.new(s.default_part, c)
	if rng.randf() < defect_chance:
		var candidates: Array = []
		for s in model.slots:
			if s.removable:
				candidates.append(s.slot)
				if s.default_part.category == PartDef.Category.MOVEMENT:
					candidates.append(s.slot)  # el movimiento es el sospechoso habitual
		var slot: StringName = candidates[rng.randi_range(0, candidates.size() - 1)]
		var c: PartCondition = w.parts[slot].condition
		c.hidden_defect = true
		c.apparent_integrity = c.integrity
		c.integrity = rng.randf_range(3.0, 14.0)
		c.defect_note = DEFECTS.get(w.parts[slot].def.category, "Daño interno")
	w.randomize_rate(rng)
	return w
