extends SceneTree
func _init():
	var HE = load("res://scripts/house_editor.gd")
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 2000:
		var a := Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(-3.1, 3.1), rng.randf_range(-3.1, 3.1))
		var b := OaMission.game_basis(a)
		var a2: Vector3 = HE._game_angles(b)
		var b2 := OaMission.game_basis(a2)
		for k in 3:
			worst = maxf(worst, (b[k] - b2[k]).length())
	print("E266 kąty: najgorsza różnica bazy %.9f" % worst)
	quit()
