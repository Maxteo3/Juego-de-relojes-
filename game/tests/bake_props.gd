extends SceneTree
## Calcula y guarda lo de assets/prebaked (relojes expuestos, camión y planta).
## Hay que repetirlo al cambiar los relojes, el camión o la planta (lo avisa tests/prebaked_test.gd).
## Godot --headless --path game -s res://tests/bake_props.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Prebaked.skip = true
	WatchDisplay.warm(WatchDisplay.all_ids())
	var ok := Prebaked.store("watches", WatchDisplay.pack())
	TruckRig.warm()
	ok += Prebaked.store("truck", TruckRig._data)
	ok += Prebaked.store("plant", AutoRig._data_for("mueble_plant", AutoRig.PLANT_FIT, "plant"))
	print("RESULTADO: ", "guardado" if ok == 0 else "error %d" % ok)
	quit(ok)
