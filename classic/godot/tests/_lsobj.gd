extends SceneTree
func _init():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			OaUi.game_dir = a.substr(7)
	for f in OaHouseLevel._game_files("Game\\Objects\\Static", ".object"):
		if String(f).to_lower().contains("bed"):
			print(f)
	quit()
