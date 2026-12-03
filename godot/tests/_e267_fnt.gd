extends SceneTree
func _init():
	OaUi.setup(OS.get_environment("G"), "Polski")
	for n in ["Graphics/Fonts/System8.fnt", "Graphics/Fonts/system8.fnt", "Graphics/Fonts/typewriter.fnt", "Graphics/Fonts/typewriter_small.fnt"]:
		print("F ", n, " ", OaUi.read(n).size())
	var m = OaUi.mission
	if m:
		print("F list ", m.list_game_files("Graphics\\Fonts", ".fnt"))
	quit()
