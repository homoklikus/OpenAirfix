# Etap 283 (E5) [rozszerzenie]: gęstość efektów — cząstki dodatkowe gromad NfParticle nie zmieniają ciągu losowań
# rozgrywki (OaRand), żyją najwyżej tyle co gromada; miękkie cząstki — kod shadera z głębią. Uruchomienie:
#   godot --headless --path . --script res://tests/effects_e5_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _run(density: int) -> Dictionary:
	OaDisplay.effects_density = density
	OaAircraft.msvcrt_srand(12345)
	var fx := OaEffects.new()
	root.add_child(fx)
	var c := fx.cluster_new(Vector3.ZERO, 10, [1.0, 0.5, 1.0, 0.5, 1.0, 0.5, 0.5], Vector3(0, -1, 0), 0xffffffff, 0.2, false, "af_smoke_white", 3)
	fx.cluster_trigger(c, 0.5)
	var live_x := 0
	var steps := 0
	while fx.cluster_refresh(c, 0.05):
		steps += 1
		for pt in c["xparts"]:
			if pt["live"]:
				live_x += 1
	var next := OaRand.rand()
	var xn: int = (c["xparts"] as Array).size()
	var left := 0
	for pt in c["xparts"]:
		if pt["node"] != null:
			left += 1
	fx.cluster_free(c)
	fx.queue_free()
	return {"next": next, "steps": steps, "xn": xn, "live_x": live_x, "left": left}

func _init() -> void:
	_main.call_deferred()

func _main() -> void:
	await process_frame
	var a := _run(1)
	var b := _run(3)
	ok(a["xn"] == 0 and b["xn"] == 20, "liczba cząstek dodatkowych: ×1 → 0, ×3 → 20 (%d, %d)" % [a["xn"], b["xn"]])
	ok(b["live_x"] > 0, "cząstki dodatkowe żyją (%d krok·cząstek)" % b["live_x"])
	ok(a["next"] == b["next"], "ciąg OaRand rozgrywki bez zmian (%d / %d)" % [a["next"], b["next"]])
	ok(a["steps"] == b["steps"], "czas życia gromady bez zmian (%d / %d kroków)" % [a["steps"], b["steps"]])
	ok(b["left"] == 0, "po końcu gromady bez sprite'ów dodatkowych")
	OaDisplay.soft_particles = true
	var code := OaEffects._soft(OaEffects.SHADER % "blend_mix")
	ok(code.contains("hint_depth_texture") and code.contains("ALPHA *= soft_fade") and not code.contains("//SOFT"), "shader miękkich cząstek")
	OaDisplay.soft_particles = false
	ok(not OaEffects._soft(OaEffects.SCREEN_SHADER).contains("depth_tex"), "bez miękkich cząstek — shader oryginalny")
	OaDisplay.effects_density = 2
	OaDisplay.soft_particles = true
	print("effects_e5: %d błędów" % fails)
	quit(1 if fails else 0)
