class_name Rarity
extends RefCounted
## Rareza de cada reloj, nuevo o de segunda mano. Cambia lo seguido que aparece usado, la
## experiencia que deja venderlo, lo que pagan por arreglarlo y el premio por tenerlo 100 % original.

enum { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

## weight: de cada 100 usados, cuántos (entre los que ya pueden salir). xp y job: por cuánto se
## multiplican la experiencia de la venta y el pago de un encargo. bonus: lo que suma ser original.
const TIERS := [
	{"name": "Común", "color": Color("b8c0cc"), "weight": 40.0, "xp": 1.0, "job": 1.0, "bonus": 0.0},
	{"name": "Poco común", "color": Color("6fce7a"), "weight": 30.0, "xp": 1.1, "job": 1.1, "bonus": 0.05},
	{"name": "Raro", "color": Color("5aa9ff"), "weight": 17.0, "xp": 1.2, "job": 1.2, "bonus": 0.1},
	{"name": "Épico", "color": Color("c07bff"), "weight": 9.0, "xp": 1.35, "job": 1.35, "bonus": 0.2},
	{"name": "Legendario", "color": Color("ffc146"), "weight": 4.0, "xp": 1.5, "job": 1.5, "bonus": 0.35},
]
const WATCHES := {
	"kronel_basic": COMMON, "vantor_sport": COMMON, "brisal_mini": COMMON,
	"lumea_rose": UNCOMMON, "telmaro_reserva": UNCOMMON, "atria_chrono": UNCOMMON, "corvane_aero": UNCOMMON,
	"field_1962": UNCOMMON, "dress_1975": UNCOMMON,
	"norvaltis_gmt": RARE, "ilvane_luna": RARE, "solenne_classic": RARE, "quorvex_abierto": RARE, "ondara_deep": RARE, "diver_1968": RARE,
	"drakmor_flyback": EPIC, "velquist_mundi": EPIC, "mareva_tourbillon": EPIC, "sovrane_perpetuo": EPIC, "haldric_regent": EPIC,
	"orsavel_sonata": LEGENDARY, "astrelle_noir": LEGENDARY, "obrion_grand": LEGENDARY,
}


static func of(id: String) -> int:
	return WATCHES.get(id, COMMON)


static func tier(id: String) -> Dictionary:
	return TIERS[of(id)]


static func name_of(id: String) -> String:
	return tier(id)["name"]


static func color_of(id: String) -> Color:
	return tier(id)["color"]
