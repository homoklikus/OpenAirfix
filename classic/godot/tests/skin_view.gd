# Podgląd kamuflażu i naklejek (Etap 75): godot --path godot -s res://tests/skin_view.gd -- <typ> <kamuflaż>
#   <naklejka> <plik.png> — zrzut 2×2: góra, dół, lewy bok, prawy bok (z oknem, np. xvfb-run).
extends SceneTree

const Skins := preload("res://scripts/skins.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var type: String = a[0] if a.size() > 0 else "AcSpitfire"
	var skin: String = a[1] if a.size() > 1 else "BrownBlue"
	var st: String = a[2] if a.size() > 2 else "Airfix"
	var out: String = a[3] if a.size() > 3 else "/tmp/skin.png"
	OaUi.setup(OS.get_environment("OA_GAME"), "Polski")
	var root := Node3D.new()
	get_root().add_child(root)
	var model: Node3D = (load("res://converted/aircraft/%s.glb" % type) as PackedScene).instantiate()
	root.add_child(model)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.35, 0.4)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	root.add_child(env)
	await process_frame
	print("kamuflaże: ", Skins.skins_for(type), " → ", Skins.apply_skin(model, type, skin))
	for i in 3:
		print("naklejka ", i, ": ", Skins.apply_sticker(model, type, i, st), " trójkątów")
	for n in ["stickertop_1", "stickertop_2", "stickerbot_1", "stickerbot_2", "stickertail_1", "stickertail_2"]:
		var nd := model.find_child(n, true, false) as Node3D
		if nd: print(n, " pos=", nd.global_position, " x=", nd.global_transform.basis.x, " y=", nd.global_transform.basis.y, " z=", nd.global_transform.basis.z)
	var aabb := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		aabb = aabb.merge(mi.global_transform * mi.get_aabb()) if aabb.size != Vector3.ZERO else mi.global_transform * mi.get_aabb()
	var c := aabb.get_center()
	var r := aabb.size.length() * 0.75
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var views := [c + Vector3(0, r, 0.001), c + Vector3(0, -r, 0.001), c + Vector3(-r, 0.1 * r, 0), c + Vector3(r, 0.1 * r, 0)]
	var imgs := []
	for v in views:
		cam.global_position = v
		cam.look_at(c, Vector3.FORWARD if abs(v.y - c.y) > 0.5 * r else Vector3.UP)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		imgs.append(get_root().get_texture().get_image())
	var w: int = imgs[0].get_width()
	var h: int = imgs[0].get_height()
	var big := Image.create(w * 2, h * 2, false, imgs[0].get_format())
	for i in 4:
		big.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
	big.save_png(out)
	print("zapisano ", out)
	quit(0)
