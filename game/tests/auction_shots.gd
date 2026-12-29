extends SceneTree
## Fotos de la subasta. Godot --path game -s res://tests/auction_shots.gd -- <carpeta>
func _initialize() -> void:
	_run.call_deferred()
func shot(n: String) -> void:
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(n + ".png"))
func _run() -> void:
	seed(4)
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	gs.reset()
	gs.xp = gs.LEVEL_XP[gs.GATES[9] - 1]
	gs.money = 900000
	gs.equipment = ["auth_kit"]
	main._open_computer()
	main.computer_ui.tabs.current_tab = 2
	var tab = main.computer_ui.auction
	gs.inspect_lot(0)
	gs.inspect_lot(2)
	tab.refresh()
	await shot("sub_lotes")
	gs.auction["next"] = 2
	tab.start_lot()
	tab.set_process(false)
	for i in 60:
		tab.step_live(0.1)
	tab.bid(true)
	await shot("sub_vivo")
	while tab.live:
		tab.step_live(0.1)
		if tab.game.leader != -1:
			tab.bid(false)
	await shot("sub_fin")
	quit()
