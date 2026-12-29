class_name Prebaked
extends RefCounted
## Mallas que salen siempre iguales (relojes expuestos, camión, planta), ya calculadas en
## assets/prebaked para que el juego abra antes. Se rehacen con tests/bake_props.gd.
## Al desarrollar, si cambió algo de lo que dependen, no se usan: se calculan como siempre.

const DIR := "res://assets/prebaked/"
const SOURCES := {
	"watches": ["res://workshop/part_builder.gd", "res://workshop/calibre_builder.gd", "res://workshop/complications.gd",
		"res://workshop/brand_logo.gd", "res://workshop/ai_part.gd", "res://scripts/world/watch_hands.gd", "res://scripts/world/watch_display.gd",
		"res://data/watches", "res://data/parts", "res://data/defs",
		"res://assets/models/reloj_volante.glb", "res://assets/models/reloj_barrilete.glb",
		"res://assets/models/reloj_jaula.glb", "res://assets/models/reloj_bisel_sovrane.glb",
		"res://assets/models/reloj_bisel_orsavel.glb", "res://assets/models/reloj_rotor_telmaro.glb",
		"res://assets/models/reloj_rotor_norvaltis.glb", "res://assets/models/reloj_rotor_ilvane.glb",
		"res://assets/models/reloj_rotor_quorvex.glb", "res://assets/models/reloj_rotor_drakmor.glb",
		"res://assets/models/reloj_rotor_velquist.glb", "res://assets/models/reloj_rotor_sovrane.glb",
		"res://assets/models/reloj_rotor_orsavel.glb"],
	"truck": ["res://scripts/world/truck_rig.gd", "res://scripts/world/auto_rig.gd",
		"res://scripts/core/model_library.gd", "res://assets/models/camion.glb"],
	"plant": ["res://scripts/world/auto_rig.gd", "res://scripts/core/model_library.gd",
		"res://assets/models/mueble_plant.glb"],
}

static var skip := false  ## para calcular todo de nuevo (al prepararlas y en las pruebas)


## Los datos guardados, o {} si no están o ya no valen.
static func fetch(id: String) -> Dictionary:
	var p := DIR + id + ".res"
	if skip or not ResourceLoader.exists(p):
		return {}
	var d := load(p) as PrebakedData
	if d == null:
		return {}
	if OS.has_feature("editor") and d.stamp != stamp(id):
		push_warning("assets/prebaked/%s.res es viejo: ejecuta tests/bake_props.gd" % id)
		return {}
	return d.data


static func store(id: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var d := PrebakedData.new()
	d.stamp = stamp(id)
	d.data = data
	return ResourceSaver.save(d, DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)


static func stamp(id: String) -> String:
	var all := PackedStringArray()
	for s: String in SOURCES[id]:
		_add(s, all)
	return "\n".join(all).md5_text()


static func _add(path: String, all: PackedStringArray) -> void:
	if DirAccess.dir_exists_absolute(path):
		var files := Array(DirAccess.get_files_at(path))
		files.sort()
		for f: String in files:
			if f.get_extension() in ["gd", "tres"]:
				_add(path.path_join(f), all)
	elif path.get_extension() in ["gd", "tres"]:  # (git cambia los finales de línea)
		all.append(FileAccess.get_file_as_string(path).replace("\r", "").md5_text())
	else:
		all.append(FileAccess.get_md5(path))
