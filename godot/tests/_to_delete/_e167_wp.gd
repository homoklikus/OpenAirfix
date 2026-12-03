extends SceneTree
func _init():
	var m := OaMission.new()
	m.set_game_dir(OS.get_cmdline_user_args()[0], "English")
	var d: Dictionary = m.world_portals("Game\\Worlds\\allied_1.world")
	print(d.keys(), " rooms=", d["rooms"])
	print(d["portals"][0])
	for k in d["portals"][0]: print(k, " ", typeof(d["portals"][0][k]))
	m.free(); quit()
