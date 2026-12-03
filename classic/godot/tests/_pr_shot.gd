extends SceneTree
# Zrzut pokoju malowania (Etap 118): OA_SHOT=<plik png>, czeka ~3 s na wczytanie modelu.
func _init() -> void:
	var sc: PackedScene = load("res://scenes/paintroom.tscn")
	root.add_child(sc.instantiate())
	for i in 180:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("OA_SHOT"))
	quit()
