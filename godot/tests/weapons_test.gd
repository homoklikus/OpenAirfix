# Test broni (Etap 43) — test WEWNĘTRZNEJ poprawności prototypu na scenie syntetycznej:
#   godot --headless --path godot res://tests/weapons_test.tscn
# Sprawdza wzory z docs/WEAPONS.md: lot rakiety i bomby, wybuch FxExplosionAnim (R² − d²)·D/R przy R = 0.05·D
# i FxABombExplosion D·(1 − d²/R²) przy R = 0.03·D, bomby kasetowe,
# poziomy techniki, wybór broni pobocznej i zużycie amunicji.
extends Node3D

const Weapons := preload("res://scripts/weapons.gd")

# Minimalny „gra” dla weapons.gd: aktorzy, drużyny, obrażenia.
class FakeGame:
	extends RefCounted
	var actors := {}
	var player_uid := 0          # weapons._refresh_target (Etap 69)
	var dmg_log := []
	func is_enemy(a: int, b: int) -> bool:
		return actors[a]["team"] != actors[b]["team"]
	func damage(uid: int, amount: float, from_uid: int) -> void:
		dmg_log.append([uid, amount, from_uid])
		actors[uid]["health"] -= amount
	func interactive_hit(_p: Vector3, _s := -1, _nulls := "", _d := 0.0, _v := Vector3.ZERO) -> void:
		pass
	func room_of(_p: Vector3) -> String:
		return "test_water"

var results: Array[String] = []
var failed := 0
var w
var g: FakeGame

func check(name: String, ok: bool, info: String) -> void:
	results.append(("OK    " if ok else "BŁĄD  ") + name + ": " + info)
	if not ok:
		failed += 1

func actor(uid: int, team: int, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos
	g.actors[uid] = {"node": n, "alive": true, "kind": "air", "team": team, "health": 100.0, "radius": 0.3,
		"weapons": {}, "tech": 0.0}
	return n

func step(t: float) -> void:
	var n := int(round(t * 60.0))
	for i in n:
		w._physics_process(1.0 / 60.0)

func _ready() -> void:
	g = FakeGame.new()
	w = Weapons.new()
	w.game = g
	add_child(w)
	await get_tree().physics_frame
	var shooter := actor(1, 1, Vector3(0, 10, 0))
	# --- 1. rakieta: lot prosty z prędkością 7 (tech 0), bez celu wzdłuż nosa
	g.actors[1]["weapons"] = {"MGun": 500, "Rocket": 3}
	w.try_fire_secondary(1, 0.0)
	var r: Dictionary = w.bullets[0]
	step(1.0)
	var dp: Vector3 = r["p"] - Vector3(0, 10, 0)
	check("rakieta: lot prosty 7 j./s (tech 0), bez opadania", abs(dp.length() - 7.0) < 0.2 and abs(dp.y) < 0.01,
		"przesunięcie %s" % dp)
	check("rakieta: zużycie amunicji 3 → 2", g.actors[1]["weapons"]["Rocket"] == 2, str(g.actors[1]["weapons"]))
	w.try_fire_secondary(1, 0.1)
	check("rakieta: odstęp 0.9 s blokuje drugi strzał po 0.1 s", g.actors[1]["weapons"]["Rocket"] == 2, str(g.actors[1]["weapons"]))
	for b in w.bullets.duplicate():
		w._remove(0)
	# --- 2. bomba: prędkość pojazdu (tu 0) i przyspieszenie (0, −2.946, 0)
	g.actors[1]["weapons"]["Bomb"] = 5
	w.select(1, "Bomb")
	w.try_fire_secondary(1, 0.0)
	var bb: Dictionary = w.bullets[0]
	var y0: float = bb["p"].y
	step(1.0)
	var drop: float = y0 - bb["p"].y
	check("bomba: spadek ½·2.946·t² po 1 s", abs(drop - 1.473) < 0.03, "%.3f j." % drop)
	w._remove(0)
	# --- 3. wybuch FxExplosionAnim (0x10006c71): D = 28, R = 1.4, k = (R² − d²)·D/R, próg k > 0;
	#        d = 0 → 39.2; d = 0.7 → 29.4; d = 1.39 → 0.558; d = 1.41 → brak
	var cases := [[0.0, 39.2], [0.7, 29.4], [1.39, 0.558], [1.41, 0.0]]
	var uid := 10
	for c in cases:
		actor(uid, 2, Vector3(100 + c[0], 0, 0))
		uid += 1
	g.dmg_log.clear()
	w.detonate(Vector3(100, 0, 0), 28.0, 1)
	var got := {}
	for e in g.dmg_log:
		got[e[0]] = e[1]
	check("wybuch: środek = R·D = 39.2", abs(got.get(10, 0.0) - 39.2) < 0.01, str(got.get(10, 0.0)))
	check("wybuch: d = R/2 → 0.75·R·D = 29.4", abs(got.get(11, 0.0) - 29.4) < 0.01, str(got.get(11, 0.0)))
	check("wybuch: tuż przy krawędzi k > 0 → 0.558", abs(got.get(12, 0.0) - 0.558) < 0.01, str(got.get(12, 0.0)))
	check("wybuch: poza R brak obrażeń", not got.has(13), str(got.get(13, 0.0)))
	# FxABombExplosion (0x100057f9): D = 80, R = 2.4, k = D·(1 − d²/R²), próg k > 1; d = 1.2 → 60; d = 2.39 → 0.66 → brak
	for c in [[200.0 + 1.2, 14], [200.0 + 2.39, 15]]:
		actor(c[1], 2, Vector3(c[0], 0, 0))
	g.dmg_log.clear()
	w.detonate(Vector3(200, 0, 0), 80.0, 1, 0.03, true)
	got = {}
	for e in g.dmg_log:
		got[e[0]] = e[1]
	check("ABomb: d = R/2 → 0.75·D = 60", abs(got.get(14, 0.0) - 60.0) < 0.01, str(got.get(14, 0.0)))
	check("ABomb: przy krawędzi (k ≤ 1) brak obrażeń", not got.has(15), str(got.get(15, 0.0)))
	for u2 in [10, 11, 12, 13, 14, 15]:
		g.actors[u2]["alive"] = false
	# --- 4. bomby kasetowe: tech 4 → 4 bomby tech 0 po uderzeniu w podłogę
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(50, 1, 50)
	cs.shape = bs
	floor_body.add_child(cs)
	add_child(floor_body)
	floor_body.global_position = Vector3(0, -0.5, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	g.actors[1]["tech"] = 4.0
	g.actors[1]["weapons"]["Bomb"] = 5
	shooter.global_position = Vector3(0, 1.0, 0)
	w.try_fire_secondary(1, 10.0)
	var n_before: int = w.bullets.size()
	var spawned := 0
	for i in 120:
		w._physics_process(1.0 / 60.0)
		for bl in w.bullets:
			if bl["tech"] == 0 and bl["kind"] == "Bomb":
				spawned = max(spawned, w.bullets.filter(func(x): return x["kind"] == "Bomb" and x["tech"] == 0).size())
		if spawned > 0:
			break
	check("bomba tech 4: 4 bomby kasetowe tech 0", n_before == 1 and spawned == 4, "przed %d, kasetowe %d" % [n_before, spawned])
	while w.bullets.size() > 0:
		w._remove(0)
	# --- 5. poziomy techniki MGun: tech 4 → prędkość 100, odstęp 0.08
	g.actors[1]["tech"] = 4.0
	shooter.global_position = Vector3(0, 10, 0)
	w.try_fire(1, 0.0)
	var mv: float = w.bullets[0]["v"].length()
	var cd: float = w.cooldown.get("1:MGun", 0.0)
	check("MGun tech 4: prędkość 100, odstęp 0.08 s", abs(mv - 100.0) < 0.01 and abs(cd - 0.08) < 1e-6, "v=%.2f, odstęp=%.3f" % [mv, cd])
	while w.bullets.size() > 0:
		w._remove(0)
	# --- 6. wybór broni (Etap 277 [kod]: AfVehicle::ProcessEvent case 0x43 — lista od najnowszej broni, AttachWeapon
	# 0x10021290 dopisuje na początek; bez sprawdzania amunicji, z zawijaniem, bez broni głównej). Do Etapu 276 test
	# sprawdzał dawne założenie „next pomija bronie bez amunicji”.
	g.actors[1]["weapons"] = {"MGun": 500, "Cannon": 0, "Rocket": 4, "Bomb": 0}   # dodane: Cannon, Rocket, Bomb
	g.actors[1]["secondary"] = "Rocket"
	w.select(1, "next")
	check("use next: Rocket → Cannon (starsza, bez amunicji)", g.actors[1]["secondary"] == "Cannon", g.actors[1]["secondary"])
	w.select(1, "next")
	check("use next: Cannon → Bomb (zawinięcie do najnowszej)", g.actors[1]["secondary"] == "Bomb", g.actors[1]["secondary"])
	w.select(1, "next")
	check("use next: Bomb → Rocket", g.actors[1]["secondary"] == "Rocket", g.actors[1]["secondary"])
	# --- 7. działko bez amunicji nie strzela
	g.actors[1]["weapons"] = {"MGun": 500, "Cannon": 0}
	g.actors[1]["secondary"] = "Cannon"
	w.try_fire_secondary(1, 10.0)
	check("działko bez amunicji nie strzela", w.bullets.size() == 0, "%d pocisków" % w.bullets.size())
	# --- 8. Missile: prędkość 10, odstęp 1.0, jeden poziom (tech 4 → obrażenia 12), naprowadzanie
	g.actors[1]["tech"] = 4.0
	g.actors[1]["weapons"] = {"MGun": 500, "Missile": 5}
	g.actors[1]["secondary"] = "Missile"
	shooter.global_position = Vector3(0, 10, 0)
	w.try_fire_secondary(1, 10.0)
	var m: Dictionary = w.bullets[0]
	var mcd: float = w.cooldown.get("1:Missile", 0.0)
	check("Missile: v = 10, odstęp 1.0, obrażenia 12 przy tech 4", abs(m["v"].length() - 10.0) < 1e-4 and abs(mcd - 1.0) < 1e-6
		and m["dmg"] == 12.0, "v=%.3f odstęp=%.2f D=%.1f" % [m["v"].length(), mcd, m["dmg"]])
	step(1.0)
	check("Missile bez celu: lot prosty", abs(m["v"].x) < 1e-6 and abs(m["p"].z - 10.0) < 0.05,
		"p=%s" % m["p"])
	while w.bullets.size() > 0:
		w._remove(0)
	# cel wroga w stożku 0.95 od właściciela (cos 0.970, d 8.25 ≤ 16) — pocisk skręca i trafia
	var tgt := actor(30, 2, Vector3(2, 10, 8))
	w.try_fire_secondary(1, 10.0)
	var m2: Dictionary = w.bullets[0]
	g.dmg_log.clear()
	var hit_t := -1.0
	for i in 240:
		w._physics_process(1.0 / 60.0)
		if g.dmg_log.any(func(e): return e[0] == 30):
			hit_t = (i + 1) / 60.0
			break
	check("Missile: naprowadza się na wroga w stożku i trafia", hit_t > 0.0 and hit_t < 2.0 and m2["target"] == 30,
		"trafienie po %.2f s, cel %d" % [hit_t, m2["target"]])
	while w.bullets.size() > 0:
		w._remove(0)
	# sam skręt (bez wyprzedzenia przy strzale): pocisk startuje wzdłuż +z, cel 2 j. w bok na 8 j. przed — bez
	# naprowadzania minąłby go o ~1.7 j. (promień trafienia 0.3)
	g.actors[30]["health"] = 100.0
	w._spawn("Missile", 1, 0, Vector3(0, 10, 0), Vector3(0, 0, 10))
	var m5: Dictionary = w.bullets[0]
	g.dmg_log.clear()
	hit_t = -1.0
	for i in 240:
		w._physics_process(1.0 / 60.0)
		if g.dmg_log.any(func(e): return e[0] == 30):
			hit_t = (i + 1) / 60.0
			break
	check("Missile: skręt z przyspieszeniem bocznym 10 doprowadza do trafienia", hit_t > 0.0 and hit_t < 2.0,
		"trafienie po %.2f s" % hit_t)
	while w.bullets.size() > 0:
		w._remove(0)
	# poza stożkiem celowania broni (0.7) i naprowadzania (0.95): cos 0.51 — strzał prosto, brak namiaru
	# (cel w stożku 0.7 dostaje wyprzedzenie przy strzale, więc oś lotu i tak na niego wskazuje)
	tgt.global_position = Vector3(10, 10, 6)
	g.actors[30]["health"] = 100.0
	# namiar odświeżany co 1/24 s (weapons._refresh_target, Etap 69) — jeden krok po przestawieniu celu, żeby
	# strzał nie wziął namiaru sprzed przestawienia (Etap 78: FakeGame bez player_uid przerywał odświeżanie)
	w._physics_process(1.0 / 24.0)
	w.try_fire_secondary(1, 10.0)
	var m3: Dictionary = w.bullets[0]
	step(0.5)
	check("Missile: cel poza stożkiem nie jest namierzany", m3["target"] == 0 and abs(m3["v"].x) < 1e-6, "cel %d" % m3["target"])
	while w.bullets.size() > 0:
		w._remove(0)
	# sojusznik w stożku — brak namiaru (drużyna 0x100262c0)
	tgt.global_position = Vector3(2, 10, 8)
	g.actors[30]["team"] = 1
	w.try_fire_secondary(1, 10.0)
	var m4: Dictionary = w.bullets[0]
	step(0.5)
	check("Missile: sojusznik nie jest namierzany", m4["target"] == 0, "cel %d" % m4["target"])
	while w.bullets.size() > 0:
		w._remove(0)
	g.actors[30]["alive"] = false
	tgt.global_position = Vector3(0, -100, 0)
	# --- 9. ParaMine: opadanie na spadochronie — a = −v, a.y = −0.589 − 0.7·s·v.y, s = 2·clamp(t − 1, 0.001, 2)
	g.actors[1]["weapons"] = {"MGun": 500, "ParaMine": 5}
	g.actors[1]["secondary"] = "ParaMine"
	shooter.global_position = Vector3(200, 30, 0)
	w.try_fire_secondary(1, 10.0)
	var pm: Dictionary = w.bullets[0]
	shooter.global_position = Vector3(300, 30, 0)   # właściciel odlatuje (mina reaguje też na niego)
	step(6.0)
	check("ParaMine: prędkość graniczna −0.589/2.8 = −0.210", abs(pm["v"].y + 0.2104) < 0.005, "v.y=%.4f" % pm["v"].y)
	while w.bullets.size() > 0:
		w._remove(0)
	# pojazd 0.5 od miny (poza bryłą 0.3 — zderzenie odpaliłoby minę od razu, 0x1000d7f0) od początku:
	# uzbrojenie dopiero od wieku 2, d² < 0.5·R² → wybuch od razu
	shooter.global_position = Vector3(200, 30, 0)
	var victim := actor(31, 2, Vector3(200, 30, 0))
	w.try_fire_secondary(1, 10.0)
	shooter.global_position = Vector3(300, 30, 0)
	var pm2: Dictionary = w.bullets[0]
	g.dmg_log.clear()
	var boom_t := -1.0
	for i in 400:
		victim.global_position = Vector3(pm2["p"]) + Vector3(0.5, 0, 0)
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			boom_t = (i + 1) / 60.0
			break
	var dm := 0.0
	for e in g.dmg_log:
		if e[0] == 31: dm = e[1]
	check("ParaMine: opóźnienie uzbrojenia 2 s, potem wybuch (2.25 − 0.25)·30/1.5 = 40", abs(boom_t - 2.0) < 0.05 and abs(dm - 40.0) < 0.05,
		"wybuch po %.2f s, obrażenia %.2f" % [boom_t, dm])
	# pojazd w 1.2 (R = 1.5, √0.5·R = 1.06): uzbrojenie w t = 2, wybuch 2 s później; obrażenia (2.25 − 1.44)·30/1.5 = 16.2
	g.actors[31]["health"] = 100.0
	shooter.global_position = Vector3(200, 30, 0)
	w.try_fire_secondary(1, 10.0)
	shooter.global_position = Vector3(300, 30, 0)
	var pm3: Dictionary = w.bullets[0]
	g.dmg_log.clear()
	boom_t = -1.0
	for i in 600:
		victim.global_position = Vector3(pm3["p"]) + Vector3(1.2, 0, 0)
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			boom_t = (i + 1) / 60.0
			break
	dm = 0.0
	for e in g.dmg_log:
		if e[0] == 31: dm = e[1]
	check("ParaMine: zapalnik zbliżeniowy — wybuch 2 s po uzbrojeniu, 16.2 obrażeń", abs(boom_t - 4.0) < 0.05 and abs(dm - 16.2) < 0.05,
		"wybuch po %.2f s, obrażenia %.2f" % [boom_t, dm])
	# bez pojazdów: samozniszczenie po czasie życia 30 s
	victim.global_position = Vector3(0, -200, 0)
	g.actors[31]["alive"] = false
	shooter.global_position = Vector3(200, 30, 0)
	w.try_fire_secondary(1, 10.0)
	shooter.global_position = Vector3(300, 30, 0)
	boom_t = -1.0
	for i in 1900:
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			boom_t = (i + 1) / 60.0
			break
	check("ParaMine: samozniszczenie przy końcu życia 30 s", abs(boom_t - 30.0) < 0.05, "%.2f s" % boom_t)
	# właściciel przy minie też ją odpala (pętla 0x1000dd35 nie sprawdza drużyny ani właściciela) [kod]
	shooter.global_position = Vector3(200, 30, 0)
	w.try_fire_secondary(1, 10.0)
	var pm5: Dictionary = w.bullets[0]
	g.dmg_log.clear()
	boom_t = -1.0
	for i in 400:
		shooter.global_position = Vector3(pm5["p"]) + Vector3(0.5, 0, 0)
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			boom_t = (i + 1) / 60.0
			break
	check("ParaMine: reaguje też na właściciela", abs(boom_t - 2.0) < 0.05 and g.dmg_log.any(func(e): return e[0] == 1),
		"wybuch po %.2f s" % boom_t)
	# --- 10. ABomb: zrzut z prędkością pojazdu, spadek jak bomba, bez obrażeń bezpośrednich, wybuch 80 przy uderzeniu
	g.actors[1]["weapons"] = {"MGun": 500, "ABomb": 2}
	g.actors[1]["secondary"] = "ABomb"
	shooter.global_position = Vector3(0, 3.0, 0)
	var vic2 := actor(32, 2, Vector3(0, 0.3, 0))
	w.try_fire_secondary(1, 10.0)
	shooter.global_position = Vector3(0, 30, 300)
	var acd: float = w.cooldown.get("1:ABomb", 0.0)
	g.dmg_log.clear()
	for i in 240:
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			break
	var ab := 0.0
	var n_hits := 0
	for e in g.dmg_log:
		if e[0] == 32:
			ab += e[1]
			n_hits += 1
	# bomba uderza w bryłę pojazdu (r 0.3) na wysokości ~0.6: d ≈ 0.3 → 80·(1 − 0.09/5.76) ≈ 78.8, jedno trafienie
	check("ABomb: odstęp 1.6, tylko wybuch (jedno trafienie ≈ 78.8)", abs(acd - 1.6) < 1e-6 and n_hits == 1 and ab > 75.0 and ab < 80.0,
		"odstęp %.2f, trafień %d, obrażenia %.2f" % [acd, n_hits, ab])
	# --- 11. ParticleBeam: ładunek 3/s, wyładowanie ≥ 0.5 → obrażenia 4·ładunek (≥ 2), amunicja −int(2·ładunek)
	g.actors[1]["weapons"] = {"MGun": 500, "ParticleBeam": 150}
	g.actors[1]["secondary"] = "ParticleBeam"
	g.actors[1]["charge"] = 0.0
	shooter.global_position = Vector3(-200, 10, 0)
	shooter.global_transform.basis = Basis()
	var bt := actor(33, 2, Vector3(-200, 10, 5))
	g.dmg_log.clear()
	for i in 120:
		w.try_fire_secondary(1, 1.0 / 60.0)
	var hits := g.dmg_log.filter(func(e): return e[0] == 33)
	var min_d := 1e9
	var sum_d := 0.0
	for e in hits:
		min_d = min(min_d, e[1])
		sum_d += e[1]
	var used: int = 150 - int(g.actors[1]["weapons"]["ParticleBeam"])
	# każde wyładowanie: c ≥ 0.5 (warunek rand·c ≥ 0.5) → obrażenia 4c ≥ 2; zużycie = Σ int(2·c_i), c_i = obrażenia/4.
	# Etap 130: odtworzenie bez „+1e-9” — mnożenie i dzielenie przez potęgi 2 są dokładne, a +1e-9 zawyżało wynik,
	# gdy 2c leżało tuż pod liczbą całkowitą (ładunek z sumy kroków 0.05: 17 zużytych, „oczekiwane” 18; OQ 23)
	var expect_used := 0
	for e in hits:
		expect_used += int(2.0 * e[1] / 4.0)
	check("ParticleBeam: wyładowania ≥ 2 obrażeń, zużycie = Σ int(2·ładunek)", hits.size() > 0 and min_d >= 2.0
		and used == expect_used, "wyładowań %d, min %.2f, suma %.2f, zużyto %d (oczekiwane %d)" % [hits.size(), min_d, sum_d, used, expect_used])
	var pb_c: float = g.actors[1]["charge"]
	check("ParticleBeam: ładunek przechowywany jako float32 (+0x314)", pb_c == w._f32(pb_c) and pb_c >= 0.0, "%.9f" % pb_c)
	bt.global_position = Vector3(-200, 10, -5)   # za strzelcem — brak celu
	g.dmg_log.clear()
	for i in 120:
		w.try_fire_secondary(1, 1.0 / 60.0)
	check("ParticleBeam: bez celu w stożku brak obrażeń", g.dmg_log.size() == 0, "%d" % g.dmg_log.size())
	# === Etap 44 ===
	# --- 12. rakieta wybucha na końcu życia (4 s): aktor 0.35 j. obok końca toru (poza bryłą 0.3, w R = 0.45)
	g.actors[1]["weapons"] = {"MGun": 500, "Rocket": 5}
	g.actors[1]["secondary"] = "Rocket"
	g.actors[1]["tech"] = 0.0
	shooter.global_position = Vector3(1000, 50, 0)
	shooter.global_transform.basis = Basis()
	w.cooldown.clear()
	w.try_fire_secondary(1, 10.0)
	var rk: Dictionary = w.bullets[0]
	var end_p: Vector3 = rk["p"] + rk["v"] * 4.0
	actor(40, 2, end_p + Vector3(0.35, 0, 0))
	g.dmg_log.clear()
	for i in 260:
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			break
	var d40 := 0.0
	for e in g.dmg_log:
		if e[0] == 40: d40 = e[1]
	# k = (R² − d²)·D/R = (0.2025 − 0.1225)·9/0.45 = 1.6 (d mierzone od punktu końca kroku, ± krok 7/60)
	check("rakieta: wybuch przy końcu życia 4 s (NfProjectile → vtable+0x34)", w.bullets.size() == 0 and d40 > 0.5 and d40 < 2.5,
		"obrażenia %.2f" % d40)
	g.actors[40]["alive"] = false
	# --- 13. działko: czas życia wg poziomu 0.9 s (tech 0) i 5.0 s (tech 4), wybuch na końcu
	g.actors[1]["weapons"] = {"MGun": 500, "Cannon": 10}
	g.actors[1]["secondary"] = "Cannon"
	w.cooldown.clear()
	w.try_fire_secondary(1, 10.0)
	var l0: float = w.bullets[0]["life"]
	while w.bullets.size() > 0:
		w._remove(0)
	g.actors[1]["tech"] = 4.0
	w.cooldown.clear()
	w.try_fire_secondary(1, 10.0)
	var l4: float = w.bullets[0]["life"]
	while w.bullets.size() > 0:
		w._remove(0)
	check("działko: czas życia 0.9 s (tech 0) i 5.0 s (tech 4)", abs(l0 - 0.9) < 1e-6 and abs(l4 - 5.0) < 1e-6, "%.2f / %.2f" % [l0, l4])
	# --- 14. działko tech 4: odbicia od podłogi (8), prędkość po odbiciu ×0.75 i odbita składowa pionowa
	w._spawn("Cannon", 1, 4, Vector3(5, 0.5, 5), Vector3(0, -6, 2))
	var cs4: Dictionary = w.bullets[0]
	var vy_before := 0.0
	var first_bounce := Vector3()
	for i in 120:
		vy_before = cs4["v"].y
		var vb: Vector3 = cs4["v"]
		w._physics_process(1.0 / 60.0)
		if cs4["bounces"] == 1 and first_bounce == Vector3():
			first_bounce = cs4["v"]
			check("działko: odbicie (v − 2(v·n)n)·0.75", abs(first_bounce.y + vb.y * 0.75) < 0.05 and abs(first_bounce.z - vb.z * 0.75) < 0.05,
				"przed %s po %s" % [vb, first_bounce])
			break
	while w.bullets.size() > 0:
		w._remove(0)
	# tech 0: bez odbić — wybuch przy pierwszym uderzeniu
	w._spawn("Cannon", 1, 0, Vector3(5, 0.5, 5), Vector3(0, -6, 2))
	var cs0: Dictionary = w.bullets[0]
	for i in 30:
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			break
	check("działko tech 0: bez odbić, wybuch przy uderzeniu", w.bullets.size() == 0 and cs0["bounces"] == 0, "odbić %d" % cs0["bounces"])
	# --- 15. działo cząsteczkowe: cel poza zasięgiem namiaru 16, ale na promieniu 30 — trafiony (0x10005860)
	g.actors[1]["weapons"] = {"MGun": 500, "ParticleBeam": 150}
	g.actors[1]["secondary"] = "ParticleBeam"
	g.actors[1]["charge"] = 0.0
	shooter.global_position = Vector3(2000, 50, 0)
	actor(41, 2, Vector3(2000, 50, 25))
	g.dmg_log.clear()
	for i in 120:
		w.try_fire_secondary(1, 1.0 / 60.0)
	check("ParticleBeam: bez namiaru — pierwszy aktor na promieniu 30", g.dmg_log.any(func(e): return e[0] == 41), "%d wpisów" % g.dmg_log.size())
	g.actors[41]["alive"] = false
	# --- 16. cewka Tesli: łańcuch A → B (2.0) → C (1.5 < 0.8·2.0) → D (1.3 > 0.8·1.5) — D poza łańcuchem;
	#         obrażenia 5c, 1.5c, 0.45c; sojusznik też w łańcuchu (pętla bez drużyn)
	shooter.global_position = Vector3(3000, 50, 0)
	actor(50, 2, Vector3(3000, 50, 5))
	actor(51, 1, Vector3(3002, 50, 5))
	actor(52, 2, Vector3(3003.5, 50, 5))
	actor(53, 2, Vector3(3004.8, 50, 5))
	var ch: Array = w._tesla_chain(1)
	check("Tesla: łańcuch A → B → C, bez D (zasięg 0.8·poprzedni skok)", ch == [50, 51, 52], str(ch))
	g.actors[1]["weapons"] = {"MGun": 500, "Teslacoil": 150}
	g.actors[1]["secondary"] = "Teslacoil"
	g.actors[1]["charge"] = 0.0
	g.dmg_log.clear()
	for i in 200:
		w.try_fire_secondary(1, 1.0 / 60.0)
		if g.dmg_log.size() >= 3:
			break
	var dl := {}
	for e in g.dmg_log.slice(0, 3):
		dl[e[0]] = e[1]
	check("Tesla: obrażenia 5c → ×0.3 → ×0.3", dl.has(50) and dl.get(50, 0.0) >= 2.5 and abs(dl.get(51, 0.0) - dl.get(50, 0.0) * 0.3) < 1e-4
		and abs(dl.get(52, 0.0) - dl.get(50, 0.0) * 0.09) < 1e-4 and not dl.has(53), str(dl))
	for u3 in [50, 51, 52, 53]:
		g.actors[u3]["alive"] = false
	# --- 16b. dźwięki broni wyładowczych (Etap 265, Projectiles 0x100117e0 / 0x10004ee0 / 0x10004fe0) [kod]:
	#          „eject” raz na włączenie wiązki, pętla „engine” przez całe trzymanie, zatrzymana w klatce bez wiązki
	var snd_node := OaSound.new()
	add_child(snd_node)
	await get_tree().process_frame
	g.actors[1]["weapons"] = {"MGun": 500, "Teslacoil": 150}
	g.actors[1]["secondary"] = "Teslacoil"
	g.actors[1]["charge"] = 0.0
	var count := func(name: String) -> int:
		return snd_node.voices.filter(func(v): return String(v.get("path", "")).to_lower().contains(name)).size()
	for i in 90:
		w.try_fire_secondary(1, 1.0 / 60.0)
		w._physics_process(1.0 / 60.0)
	var dis := int(count.call("tesladischarge"))
	var eng := int(count.call("teslafire"))
	var loaded := dis + eng > 0
	check("Tesla — dźwięk: „eject” raz, jedna pętla „engine” przez 1.5 s wiązki", not loaded or (dis == 1 and eng == 1)
		and w._beam_loops.has(1), "TeslaDischarge %d, teslafire %d%s" % [dis, eng, "" if loaded else " (bez archiwum dźwięków)"])
	w._physics_process(1.0 / 60.0)
	w._physics_process(1.0 / 60.0)
	check("Tesla — dźwięk: puszczenie wiązki zatrzymuje pętlę od razu (Stop efektu)", not w._beam_loops.has(1)
		and (not loaded or snd_node.voices.filter(func(v): return String(v.get("path", "")).to_lower().contains("teslafire") and not v["stopping"]).is_empty()),
		"pętle %s" % str(w._beam_loops.keys()))
	for i in 10:
		w.try_fire_secondary(1, 1.0 / 60.0)
		w._physics_process(1.0 / 60.0)
	check("Tesla — dźwięk: ponowne włączenie — nowe „eject”", not loaded or int(count.call("tesladischarge")) >= 1 and w._beam_loops.has(1),
		"TeslaDischarge %d" % int(count.call("tesladischarge")))
	w._physics_process(1.0 / 60.0)
	w._physics_process(1.0 / 60.0)
	snd_node.queue_free()
	# --- 17. impuls wybuchu na prawdziwym OaAircraft: D = 28, d = 0.2 pod samolotem → k = 38.4, J = 5·k = 192 w górę,
	#         Δv = J / (0.875·m) = 192/87.5 = 2.194; punkt pod środkiem → bez momentu (ramię ∥ J)
	var ac := OaAircraft.new()
	ac.simulate = false
	add_child(ac)
	ac.global_position = Vector3(4000, 50, 0)
	g.actors[60] = {"node": ac, "alive": true, "kind": "air", "team": 2, "health": 100.0, "weapons": {}, "tech": 0.0}
	w.detonate(Vector3(4000, 49.8, 0), 28.0, 1)
	var dv: Vector3 = ac.get_velocity()
	check("impuls wybuchu: Δv = 5·k/(0.875·m) w kierunku od wybuchu", abs(dv.y - 2.194) < 0.01 and abs(dv.x) < 1e-6 and abs(dv.z) < 1e-6,
		"Δv = %s" % dv)
	# Etap 45: impuls ABomb — J = d̂·k·6000·hx·hy·hz/m: k = 80·(1 − 0.04/5.76) = 79.44, J = 79.44·0.225 = 17.875,
	#          Δv = 17.875/87.5 = 0.2043
	ac.set_velocity(Vector3())
	w.detonate(Vector3(4000, 49.8, 0), 80.0, 1, 0.03, true)
	var dv2: Vector3 = ac.get_velocity()
	check("impuls ABomb: Δv = k·6000·hx·hy·hz/m / (0.875·m)", abs(dv2.y - 0.2043) < 0.001, "Δv = %s" % dv2)
	g.actors[60]["alive"] = false
	# --- 18. ogień w sojusznika: pocisk karabinu trafia aktora tej samej drużyny i zadaje obrażenia (brak filtra w kodzie)
	shooter.global_position = Vector3(5000, 50, 0)
	g.actors[1]["tech"] = 0.0
	actor(61, 1, Vector3(5000, 50, 3))
	w.cooldown.clear()
	g.dmg_log.clear()
	w.try_fire(1, 0.0)
	for i in 30:
		w._physics_process(1.0 / 60.0)
	check("ogień w sojusznika: trafienie zadaje obrażenia", g.dmg_log.any(func(e): return e[0] == 61 and abs(e[1] - 3.0) < 1e-6),
		str(g.dmg_log))
	g.actors[61]["alive"] = false
	# === Etap 45: woda (materiał 15) ===
	# pokój BSP z płaszczyzną wody y = 0 wokół x = 6000; rakieta w dół z 2 j.: rozprysk po ~0.28 s, czas życia := wiek + 0.5,
	# wybuch pod wodą ~0.78 s; bomba: rozprysk bez zmiany czasu życia
	var wt := PackedVector3Array([Vector3(5990, 0, -10), Vector3(6010, 0, -10), Vector3(6010, 0, 10),
		Vector3(5990, 0, -10), Vector3(6010, 0, 10), Vector3(5990, 0, 10)])
	OaAircraft.world_add_room("test_water", wt, PackedInt32Array([15, 15]), PackedInt32Array([-1, -1]))
	w._spawn("Rocket", 1, 0, Vector3(6000, 2, 0), Vector3(0, -7, 0))
	var wr: Dictionary = w.bullets[0]
	var t_end := -1.0
	var y_end := 0.0
	for i in 120:
		y_end = wr["p"].y
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			t_end = (i + 1) / 60.0
			break
	check("woda: rakieta — rozprysk, czas życia wiek + 0.5, wybuch pod wodą", wr.get("splashed", false) and abs(t_end - 0.79) < 0.05
		and y_end < -2.5, "koniec po %.2f s na y = %.2f, rozprysk %s" % [t_end, y_end, wr.get("splashed", false)])
	# Etap 127: v wybuchu = +0xe8 pocisku = normalna ostatniego trafienia BSP (tu powierzchnia wody, zwrócona do
	# pocisku), bez trafienia — zero z konstruktora NfProjectile (0x10035aae) [kod]
	var hn_w: Vector3 = wr.get("hn", Vector3.ZERO)
	w._spawn("Rocket", 1, 0, Vector3(6000, 30, 0), Vector3(0, 7, 0))
	var wr2: Dictionary = w.bullets[0]
	for i in 300:
		w._physics_process(1.0 / 60.0)
		if w.bullets.size() == 0:
			break
	check("v wybuchu: normalna trafienia BSP (woda (0, 1, 0)), bez trafienia zero", hn_w.is_equal_approx(Vector3.UP)
		and w.bullets.size() == 0 and not wr2.has("hn"), "woda %s, lot w górę %s" % [hn_w, wr2.get("hn", Vector3.ZERO)])
	w._spawn("Bomb", 1, 0, Vector3(6000, 1, 0), Vector3())
	var wb: Dictionary = w.bullets[0]
	for i in 60:
		w._physics_process(1.0 / 60.0)
	check("woda: bomba — rozprysk bez zmiany czasu życia (10 s)", wb.get("splashed", false) and wb["life"] == 10.0 and w.bullets.size() == 1,
		"życie %.2f, rozprysk %s" % [wb["life"], wb.get("splashed", false)])
	while w.bullets.size() > 0:
		w._remove(0)
	# Etap 128: bomby kasetowe tylko poza wodą (+0x108 = 0, Projectiles 0x10008704) [kod]; poziom 4 → 4 bomby
	w._spawn("Bomb", 1, 4, Vector3(6100, 1, 0), Vector3())
	var cb: Dictionary = w.bullets[0]
	w._remove(0)
	w._explode(cb, Vector3(6100, 1, 0), Vector3.UP)
	var n_dry: int = w.bullets.size()
	while w.bullets.size() > 0:
		w._remove(0)
	cb["splashed"] = true
	w._explode(cb, Vector3(6100, 1, 0), Vector3.UP)
	var n_wet: int = w.bullets.size()
	while w.bullets.size() > 0:
		w._remove(0)
	check("bomby kasetowe: 4 poza wodą, 0 po wpadnięciu do wody", n_dry == 4 and n_wet == 0, "%d / %d" % [n_dry, n_wet])
	w._spawn("MGun", 1, 0, Vector3(6000, 1, 0), Vector3(0, -40, 0))
	for i in 10:
		w._physics_process(1.0 / 60.0)
	check("woda: pocisk karabinu znika na powierzchni", w.bullets.size() == 0, "%d" % w.bullets.size())
	# --- Etap 45: punkty zaczepu z węzłów modelu — rakiety na przemian rocket_left0 / rocket_right0, mina z special0
	var mdl := Node3D.new()
	shooter.add_child(mdl)
	for nm in [["rocket_left0", Vector3(0.2, -0.03, 0.05)], ["rocket_right0", Vector3(-0.2, -0.03, 0.05)], ["special0", Vector3(0, -0.06, 0.1)]]:
		var mn := Node3D.new()
		mn.name = nm[0]
		mdl.add_child(mn)
		mn.position = nm[1]
	shooter.global_position = Vector3(7000, 50, 0)
	shooter.global_transform.basis = Basis()
	g.actors[1]["weapons"] = {"MGun": 500, "Rocket": 5, "ParaMine": 5}
	g.actors[1]["secondary"] = "Rocket"
	g.actors[1]["mount_rocket"] = 0   # licznik rotacji zaczepów od zera (wcześniejsze testy strzelały rakietami)
	w.cooldown.clear()
	w.try_fire_secondary(1, 10.0)
	w.cooldown.clear()
	w.try_fire_secondary(1, 10.0)
	var pa: Vector3 = w.bullets[-2]["p"] - shooter.global_position
	var pb: Vector3 = w.bullets[-1]["p"] - shooter.global_position
	check("zaczepy: rakiety na przemian z rocket_left0 / rocket_right0", pa.distance_to(Vector3(0.2, -0.03, 0.05)) < 1e-3
		and pb.distance_to(Vector3(-0.2, -0.03, 0.05)) < 1e-3, "%s / %s" % [pa, pb])
	g.actors[1]["secondary"] = "ParaMine"
	var nb0: int = w.bullets.size()
	w.try_fire_secondary(1, 10.0)
	var pm9: Vector3 = w.bullets[-1]["p"] - shooter.global_position
	check("zaczepy: mina z special0, jedna na strzał", w.bullets.size() == nb0 + 1 and pm9.distance_to(Vector3(0, -0.06, 0.1)) < 1e-3, str(pm9))
	while w.bullets.size() > 0:
		w._remove(0)
	mdl.queue_free()
	for line in results: print(line)
	print("WYNIK: %d błędów" % failed)
	OaDisplay.quit(get_tree(), failed)
