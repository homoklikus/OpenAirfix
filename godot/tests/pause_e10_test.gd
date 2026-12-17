# Etap 310 (E10) [rozszerzenie]: menu pauzy w grze (OaPauseExt) — wpisy (restart tylko bez pojedynku), Wznów / Wyjście,
# Opcje otwierają Ustawienia bez zakładek języka, pilota i katalogu gry, „Wróć” wraca do menu pauzy.
#   godot --headless --path . --script res://tests/pause_e10_test.gd
extends SceneTree

class FakeGame extends Node:
	var language := "Polski"
	var game_dir := ""
	var pilot_name := "Test"
	var texts := {}
	var dogfight = null
	var log := []
	func _set_paused(on: bool) -> void:
		log.append("pause:%s" % on)
	func _restart() -> void:
		log.append("restart")
	func _to_campaign(s := "missel") -> void:
		log.append("exit:" + s)

var fails := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "BŁĄD ") + m)
	if not c:
		fails += 1

func _init() -> void:
	var g := FakeGame.new()
	root.add_child(g)
	var w := OaPauseExt.new()
	w.game = g
	root.add_child(w)
	await process_frame
	w.open()
	var ks := w.entries().map(func(x): return x[0])
	ok(ks == ["resume", "options", "restart", "exit"], "misja: wpisy %s" % [ks])
	g.dogfight = Node.new()
	ks = w.entries().map(func(x): return x[0])
	ok(ks == ["resume", "options", "exit"], "pojedynek: bez restartu %s" % [ks])
	g.dogfight.free()
	g.dogfight = null
	w.run_entry("resume")
	ok(g.log.back() == "pause:false", "Wznów grę → _set_paused(false)")
	w.run_entry("options")
	ok(w.opt != null and w.opt is OaSettingsExt, "Opcje → Ustawienia nad grą")
	var r0: Array = w.opt._rows().map(func(x): return x[0])
	ok(not r0.has("lang") and not r0.has("pilot") and r0.has("log"), "zakładka Gra bez języka i pilota: %s" % [r0])
	w.opt.act("back")
	await process_frame
	ok(w.opt == null, "Wróć → menu pauzy")
	w.run_entry("restart")
	ok(g.log.back() == "restart", "Restartuj misję")
	w.run_entry("exit")
	ok(g.log.back() == "exit:main", "Wyjście do menu głównego")
	print("wynik: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails else 0)
