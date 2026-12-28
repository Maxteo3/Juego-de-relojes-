class_name PersonLook
extends RefCounted
## Los clientes: veinte personas distintas (diez mujeres y diez hombres), cada una con su cuerpo,
## cara, pelo y ropa. `pick` reparte sin repetir a ninguna de las últimas que entraron.

const DIR := "res://assets/people/"
const REMEMBER := 12  ## (caben menos a la vez en la tienda: nunca hay dos iguales dentro)

## Altura de cada una, en metros.
const PEOPLE := {
	"persona_mujer_01": 1.67, "persona_mujer_02": 1.70, "persona_mujer_03": 1.60, "persona_mujer_04": 1.58,
	"persona_mujer_05": 1.68, "persona_mujer_06": 1.64, "persona_mujer_07": 1.62, "persona_mujer_08": 1.74,
	"persona_mujer_09": 1.66, "persona_mujer_10": 1.73,
	"persona_hombre_01": 1.88, "persona_hombre_02": 1.76, "persona_hombre_03": 1.73, "persona_hombre_04": 1.71,
	"persona_hombre_05": 1.77, "persona_hombre_06": 1.84, "persona_hombre_07": 1.81, "persona_hombre_08": 1.79,
	"persona_hombre_09": 1.86, "persona_hombre_10": 1.80,
}

static var _recent: Array[String] = []
static var _data := {}
static var _loading := {}


## La próxima persona: al azar entre las que hace más que no vienen.
static func pick() -> String:
	var free := PEOPLE.keys().filter(func(id: String) -> bool: return not _recent.has(id))
	var id: String = free.pick_random()
	_recent.append(id)
	if _recent.size() > REMEMBER:
		_recent.pop_front()
	return id


## Crea a la persona (null si falta su archivo).
static func create(id: String) -> PersonRig:
	var d := data(id)
	if d == null:
		return null
	var rig := PersonRig.new()
	rig.setup(d)
	rig.scale = Vector3.ONE * (float(PEOPLE[id]) / d.height)
	return rig


static func data(id: String) -> PersonData:
	if not _data.has(id):
		var p := DIR + id + ".res"
		if _loading.has(id):  # (si aún se está cargando, espera a que acabe)
			_loading.erase(id)
			_data[id] = ResourceLoader.load_threaded_get(p)
		else:
			_data[id] = load(p) if ResourceLoader.exists(p) else null
	return _data[id]


## Las carga en segundo plano al abrir el juego: la tienda aparece enseguida y, cuando entra cada
## una por primera vez, ya está lista y no hay un tirón.
static func warm() -> void:
	for id: String in PEOPLE:
		var p := DIR + id + ".res"
		if not _data.has(id) and not _loading.has(id) and ResourceLoader.exists(p):
			if ResourceLoader.load_threaded_request(p) == OK:
				_loading[id] = true
