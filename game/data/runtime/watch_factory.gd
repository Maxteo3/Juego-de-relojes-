class_name WatchFactory
extends RefCounted
## Genera relojes de segunda mano con estado aleatorio y, a veces, un defecto oculto.

const DEFECTS := {
	PartDef.Category.MOVEMENT: "Eje del volante roto",
	PartDef.Category.CRYSTAL: "Grieta interna en el cristal",
	PartDef.Category.DIAL: "Esfera con manchas de humedad bajo el barniz",
	PartDef.Category.HANDS: "Aguja minutera doblada",
	PartDef.Category.CROWN: "Rosca de la corona gastada",
	PartDef.Category.CASEBACK: "Rosca del fondo dañada",
	PartDef.Category.BEZEL: "Muelle del bisel roto",
	PartDef.Category.STRAP: "Correa agrietada por dentro",
	PartDef.Category.BARREL: "Muelle real partido",
	PartDef.Category.GEARS: "Dientes gastados en la tercera rueda",
	PartDef.Category.BRIDGE: "Rubí rajado en un puente",
	PartDef.Category.ESCAPEMENT: "Paleta del áncora astillada",
	PartDef.Category.BALANCE: "Eje del volante roto",
	PartDef.Category.ROTOR: "Cojinete del rotor flojo",
	PartDef.Category.MODULE: "Palanca del módulo torcida",
	PartDef.Category.HOUR_HAND: "Tubo de la aguja horaria flojo",
	PartDef.Category.MINUTE_HAND: "Aguja minutera doblada",
	PartDef.Category.SECOND_HAND: "Segundero partido en el eje",
	PartDef.Category.STEM: "Tija partida",
	PartDef.Category.MOTION: "Cañón de minutos que resbala",
	PartDef.Category.MAINSPRING: "Muelle real partido",
	PartDef.Category.CENTER_WHEEL: "Eje de la rueda de centro torcido",
	PartDef.Category.THIRD_WHEEL: "Dientes gastados en la tercera rueda",
	PartDef.Category.FOURTH_WHEEL: "Pivote de la cuarta rueda roto",
	PartDef.Category.SCREW: "Tornillo con la rosca pasada",
	PartDef.Category.FORK: "Paleta del áncora astillada",
	PartDef.Category.HAIRSPRING: "Espiral enredada",
	PartDef.Category.REGULATOR: "Cuello de cisne vencido",
	PartDef.Category.REMONTOIR: "Muelle de fuerza constante partido",
	PartDef.Category.RING: "Aro del movimiento rajado",
}


## Uno recién salido de su caja. Ya viene ajustado de fábrica, sin afinar: en el cronocomparador se
## puede dejar mejor.
static func brand_new(id: String) -> WatchInstance:
	var w := WatchInstance.new(load("res://data/watches/%s.tres" % id))
	w.uid = "nuevo-%s-%d-%d" % [id, Time.get_ticks_usec(), randi() % 100000]
	w.factory = true
	w.wound = 0.9
	w.auth_checked = 3
	w.regulated = true
	w.rate = randf_range(4.0, 9.0) * (1.0 if randf() < 0.5 else -1.0)
	w.beat = randf_range(0.2, 0.6)
	for s in w.model.slots:
		var c := PartCondition.new()
		c.revealed = true
		w.parts[s.slot] = PartInstance.new(s.default_part, c)
	return w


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
	w.wound = rng.randf_range(0.15, 0.7)
	return w
