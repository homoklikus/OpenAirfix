extends SceneTree
func _init():
	var args := OS.get_cmdline_user_args()
	OaUi.game_dir = args[0]
	for n in ["af_fire","af_smoke","af_smoke_white","af_smoke_black","af_explosion","af_splash","af_spark","af_bubble","af_debris","af_shockwave","af_lightmap_1","ricochet","af_particlesparks","af_scorchmark","af_abomb_cloud","af_abomb_ground","af_muzzleflame"]:
		var t: Texture2D = OaUi.tex("Graphics/Effects/Textures/" + n)
		if t:
			var im := t.get_image()
			print(n, " ", im.get_size(), " fmt=", im.get_format())
			im.save_png(args[1] + "/" + n + ".png")
		else:
			print(n, " brak")
	quit()
