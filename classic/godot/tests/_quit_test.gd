extends SceneTree
# poprawka wycieków (po Etapie 64): wczytanie sceny (domyślnie menu) i wyjście przez OaDisplay.quit po 4 s —
# jak „Wyjście” z menu; ostrzeżenie „ObjectDB instances were leaked” oznacza wyciek
func _initialize():
	var sc := OS.get_environment("OA_QUIT_SCENE")
	change_scene_to_file(sc if sc != "" else "res://scenes/frontend.tscn")
	create_timer(4.0, true, false, true).timeout.connect(func(): OaDisplay.quit(self))
