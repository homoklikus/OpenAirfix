# Narzędzie: wymiary obrazów GTI (OA_GTI_DIR = katalog względem Resource, np. Graphics/Frontend/Window)
extends SceneTree
func _init() -> void:
	var game := OS.get_environment("OA_GAME")
	OaUi.setup(game, "Polski")
	var root := ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource").simplify_path()
	for dir in OS.get_environment("OA_GTI_DIR").split(";"):
		var d := DirAccess.open(root.path_join(dir))
		if d == null:
			print("brak ", dir); continue
		for f in d.get_files():
			if f.ends_with(".gti"):
				var img: Image = OaMission.gti_image(FileAccess.get_file_as_bytes(root.path_join(dir).path_join(f)))
				print("%s/%s %s" % [dir, f, str(img.get_size()) if img else "?"])
	quit()
