extends SceneTree
func _init():
	var m := OaMission.new()
	m.set_game_dir(OS.get_cmdline_user_args()[0], "Polski")
	print("LS ", m.list_game_files("Game\\Objects\\AirCrafts", "object"))
	m.free(); quit()
