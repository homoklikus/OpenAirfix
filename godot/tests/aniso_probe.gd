# Etap 280 (E3): czy sterownik wykonuje filtrowanie anizotropowe — płaszczyzna z szachownicą pod ostrym kątem,
# zrzut z filtrem liniowym z mipmapami i z anizotropowym (16×); wypisuje średnią różnicę i ostrość dalekiej części.
# Uruchomienie: xvfb-run godot --path godot -s res://tests/aniso_probe.gd -- <katalog_wyjścia>
extends SceneTree

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	root.size = Vector2i(800, 450)
	root.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var c := ((x / 8) + (y / 8)) % 2 == 0
			img.set_pixel(x, y, Color.WHITE if c else Color.BLACK)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(40, 40, 1)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	plane.mesh = pm
	plane.material_override = mat
	root.add_child(plane)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 100), Vector3(0, 0, 0))
	cam.current = true
	var imgs := []
	for f in [BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC]:
		mat.texture_filter = f
		for i in 4:
			await process_frame
		RenderingServer.force_draw()
		var shot := root.get_texture().get_image()
		shot.save_png(out.path_join("aniso_%d.png" % f))
		imgs.append(shot)
	var d := 0.0
	var v := [0.0, 0.0]
	for k in 2:
		var s := 0.0
		var s2 := 0.0
		var n := 0
		for y in range(150, 230):
			for x in range(200, 600):
				var l: float = imgs[k].get_pixel(x, y).get_luminance()
				s += l
				s2 += l * l
				n += 1
		v[k] = s2 / n - (s / n) * (s / n)
	for y in range(0, 450, 3):
		for x in range(0, 800, 3):
			d += absf(imgs[0].get_pixel(x, y).get_luminance() - imgs[1].get_pixel(x, y).get_luminance())
	print("ANISO_PROBE roznica=%.4f wariancja_daleko liniowy=%.4f anizotropowy=%.4f" % [d / (150.0 * 267.0), v[0], v[1]])
	quit()
