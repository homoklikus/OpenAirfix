extends Node
# diagnostyka Etapu 214: odtworzenie odcinka lotu z zapisu pamięci oryginału (lot_autopilot, CSV 100 Hz) [test].
# OA_REPLAY="plik.csv;t0;czas;wzorzec_nazwy[;tryb]" — w chwili gry ≥ 2 s samolot o nazwie pasującej do wzorca dostaje
# stan z wiersza t0 (położenie, macierz, pęd, moment pędu, obroty +0x560, ciąg +0x568, flagi +0x564/+0x565, licznik
# bramki +0x414); tryb „stery” (domyślny): pilot AI wyłączony, stery z zapisu (ostatni wiersz z t ≤ t0 + τ), kroki 12 ms
# wołane ręcznie; tryb „ai”: pilot AI portu zostaje (porównanie decyzji przy tym samym stanie). Wiersz REPLAY: τ,
# położenie (układ gry), nos, góra, pęd, moment pędu, obroty, ciąg, licznik bramki, stery, ostatnie uderzenie.
var rows: Array = []
var cols := {}
var t0 := 0.0
var dur := 1.5
var pat := "Model8"
var mode := "stery"
var uid := 0
var n: OaAircraft = null
var tau := 0.0
var started := false
var done := false

var target_uid := 0

func _ready():
	var a := OS.get_environment("OA_REPLAY").split(";")
	var f := FileAccess.open(a[0], FileAccess.READ)
	var head := f.get_csv_line()
	for i in head.size():
		cols[head[i]] = i
	while not f.eof_reached():
		var l := f.get_csv_line()
		if l.size() == head.size():
			rows.append(l)
	t0 = float(a[1])
	if a.size() > 2: dur = float(a[2])
	if a.size() > 3: pat = a[3]
	if a.size() > 4: mode = a[4]

func _v(r: Array, k: String) -> float:
	return float(r[cols[k]])

func _row_at(t: float) -> Array:
	var best: Array = rows[0]
	for r in rows:
		if float(r[0]) <= t + 1e-6:
			best = r
		else:
			break
	return best

func _physics_process(_d):
	if done:
		return
	var g = get_parent()
	if not started:
		if g.time < 2.0:
			return
		for u in g.actors:
			var ac: Dictionary = g.actors[u]
			if ac.get("alive", false) and ac.get("node") is OaAircraft and String(ac["name"]).match(pat):
				uid = u
				n = ac["node"]
				break
		if n == null:
			return
		var r := _row_at(t0)
		var rr := []
		for k in ["r00", "r01", "r02", "r10", "r11", "r12", "r20", "r21", "r22"]:
			rr.append(_v(r, k))
		var p := Vector3(_v(r, "x"), _v(r, "y"), -_v(r, "z"))
		n.global_transform = Transform3D(OaNetGame.basis_from_rows(rr), p)
		var rid: int = OaAircraft.world_room_index(g.room_of(p))
		if rid >= 0:
			n.set_room(rid)
		n.set_momentum(OaNetGame._gv(Vector3(_v(r, "px"), _v(r, "py"), _v(r, "pz"))))
		n.set_ang_momentum(OaNetGame._gl(Vector3(_v(r, "Lx"), _v(r, "Ly"), _v(r, "Lz"))))
		var flags := int(_v(r, "p564"))
		n.debug_set_engine(_v(r, "p560f"), _v(r, "p568f"), (flags & 0xff) != 0, ((flags >> 8) & 0xff) != 0)
		n.detect_counter = int(_v(r, "p414"))
		# flaga ziemi z zapisu; licznik sond +0x5e4 z zapisu, gdy jest (pole p5e4), inaczej OA_REPLAY_PROBE (domyślnie 0)
		var pc := int(_v(r, "p5e4")) if cols.has("p5e4") else int(OS.get_environment("OA_REPLAY_PROBE")) if OS.has_environment("OA_REPLAY_PROBE") else 0
		n.debug_set_ground(int(_v(r, "ziemia")) != 0, pc)
		n.throttle = _v(r, "przep")
		n.elevator = -_v(r, "wys")   # pole portu = −(+0x448) (Etap 214)
		n.aileron = _v(r, "lotki")
		if mode == "stery":
			g.actors[uid].erase("airai")
		elif mode == "ai":
			_inject_ai(g, r)
		n.simulate = false
		started = true
		var kinds := {}
		for u2 in g.actors:
			var kd := String(g.actors[u2].get("kind", "?"))
			kinds[kd] = int(kinds.get(kd, 0)) + 1
		print("REPLAY aktorzy %d %s" % [g.actors.size(), str(kinds)])   # Etap 215: lista aktorów portu (skan celów)
		if OS.get_environment("OA_REPLAY_LIST") != "":   # Etap 216: skład listy (kolejność skanu)
			for u2 in g.actors:
				var o2: Dictionary = g.actors[u2]
				print("REPLAY aktor %s %s %s %s team=%s żywy=%s" % [str(u2), String(o2.get("kind", "?")), String(o2.get("type", "")), String(o2.get("name", "")), str(o2.get("team", "")), str(o2.get("alive", ""))])
		print("REPLAY start t0=%.3f (wiersz %.3f) %s pokój %s nos %s / zapis (%.4f, %.4f, %.4f) rpm %.3f k %.3f bramka %d flagi 0x%x tryb %s masa %.3f sterowność %.1f prędkość %.1f skala %.3f" % [
			t0, float(r[0]), g.actors[uid]["name"], OaAircraft.world_room_name(n.get_room()), _gn(n.global_transform.basis.z),
			_v(r, "r20"), _v(r, "r21"), _v(r, "r22"), n.get_rpm(), n.get_thrust_k(), n.detect_counter, flags, mode, n.mass, n.control_pct, n.speed_pct, n.type_scale])
		_log_row()
		return
	if mode == "stery":
		var k := 0
		while k < 4:
			var r := _row_at(t0 + tau)
			n.throttle = _v(r, "przep")
			n.elevator = -_v(r, "wys")   # pole portu = −(+0x448) (Etap 214)
			n.aileron = _v(r, "lotki")
			n.step(0.012)
			tau += 0.012
			_log_row()
			k += 1
			if tau >= dur:
				break
	else:
		# tryb „ai” (Etap 215): pilot AI portu od stanu AfAI z zapisu; krok fizyki, potem AfAI::Refresh jak w kroku
		# pojazdu (0x1001c453 po fizyce) [kod]
		var ai = g.actors[uid].get("airai")
		for _k in 4:
			n.step(0.012)
			if ai:
				ai.update(0.012)
			tau += 0.012
			_log_row()
			if tau >= dur:
				break
	if tau >= dur:
		done = true
		print("REPLAY koniec")
		get_tree().quit()

func _gn(v: Vector3) -> String:
	return "(%.4f, %.4f, %.4f)" % [v.x, v.y, -v.z]

func _log_row():
	var b := n.global_transform.basis
	var p := n.global_position
	var f := b.z.normalized()
	var up := b.y.normalized()
	var m := OaNetGame._gv(n.get_momentum())
	var l := OaNetGame._gl(n.get_ang_momentum())
	var imp = n.get_last_impact()
	print("REPLAY %.3f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %d %.3f %.3f %.3f %s %s %d" % [
		tau, p.x, p.y, -p.z, f.x, f.y, -f.z, up.x, up.y, -up.z, m.x, m.y, m.z, l.x, l.y, l.z, n.get_rpm(), n.get_thrust_k(),
		n.detect_counter, n.throttle, n.elevator, n.aileron, str(imp).replace(" ", ""), OaAircraft.world_room_name(n.get_room()), int(n.is_on_ground())])
	if target_uid:   # Etap 218: ogień AI (kontrolka 5 do następnego myślenia) i odległość do celu
		var ai = get_parent().actors[uid].get("airai")
		var tn: Node3D = get_parent().actors[target_uid]["node"]
		print("REPLAYF %.3f %d %.3f %d" % [tau, int(ai.bursts) if ai else 0, p.distance_to(tn.global_position), int(ai.scan_target) if ai else 0])

# Etap 215: stan AfAI z zapisu (pola względem pojazdu: AfAI = pojazd + A; nazwy kolumn pc…); A z OA_REPLAY_AI
# (szesnastkowo, np. c07a8). Układ gry → Godot: wektory z odbite (_gv). Kontrolki AIControls z pól pojazdu (ich
# odczyt wprost z AfAI się nie udał): procent, który po obcięciu daje tę samą liczbę zdarzenia.
func _c(r: Array, off: int, f: bool) -> float:
	var a := int(("0x" + OS.get_environment("OA_REPLAY_AI")).hex_to_int())
	var k := "p%x%s" % [a + off, "f" if f else ""]
	return float(r[cols[k]])

static func _inv(nv: float) -> float:
	if nv == 0.0:
		return 0.0
	return nv + (0.5 if nv > 0.0 else -0.5)

# Etap 219: faza myślenia z zapisu — akumulator +0x344 w chwili t0 = liczba kroków pojazdu (12 ms) od ostatniego
# myślenia. Próbki zapisu (co 10 ms czasu ściennego) niosą 0, 1 albo 2 kroki gry (gra wykonuje kroki partiami w klatce),
# więc kroki liczone z przesunięcia (|Δpoz| / przesunięcie jednego kroku), nie z czasu; myślenie co 9 kroków [kod]
# rozstrzyga, który krok próbki z myśleniem był krokiem myślenia [test, pomiar]
func _think_phase() -> float:
	# próbki → lista kroków: każda próbka daje round(|Δpoz| / d1) kroków (d1 = mediana niezerowych przesunięć w ±0.3 s);
	# zmiana licznika +0x430 w próbce bez przesunięcia (odczyt pól nie jest jednoczesny) — myślenie w ostatnim kroku przed nią
	var cnt: Array = []      # kroki w próbce
	var chg: Array = []      # zmiana licznika w próbce
	var ds: Array = []
	var i0 := 0
	var prev_c := ""
	var prev_p := Vector3.INF
	for i in rows.size():
		var r: Array = rows[i]
		var t := float(r[0])
		var p := Vector3(_v(r, "x"), _v(r, "y"), _v(r, "z"))
		var c := str(_c(r, 0x430, false))
		var d := 0.0 if prev_p == Vector3.INF else p.distance_to(prev_p)
		cnt.append(d)
		chg.append(prev_c != "" and c != prev_c)
		if abs(t - t0) < 0.3 and d > 1e-6:
			ds.append(d)
		if t <= t0 + 1e-6:
			i0 = i
		prev_c = c
		prev_p = p
	if ds.is_empty():
		return 0.0
	ds.sort()
	var d1: float = ds[ds.size() / 2]
	# numery kroków: S[i] = liczba kroków do końca próbki i
	var S: Array = []
	var acc := 0
	for i in rows.size():
		acc += int(round(cnt[i] / d1))
		S.append(acc)
	var think_lo := func(i):   # możliwe kroki myślenia dla zmiany w próbce i: kroki tej próbki, a gdy brak — ostatni wcześniejszy
		var j: int = i
		while j > 0 and S[j] == S[j - 1]:
			j -= 1
		var lo: int = (S[j - 1] + 1) if j > 0 else S[j]
		return range(lo, S[j] + 1)
	var c1 := -1
	var c2 := -1
	for i in range(i0, 0, -1):
		if chg[i]:
			c1 = i
			break
	for i in range(i0 + 1, rows.size()):
		if chg[i]:
			c2 = i
			break
	var k := -1
	if c1 >= 0 and c2 >= 0:
		for t1 in think_lo.call(c1):
			for t2 in think_lo.call(c2):
				if t2 - t1 == 9 and t1 <= S[i0]:
					k = S[i0] - t1
	if k < 0 and c1 >= 0:
		var r1: Array = think_lo.call(c1)
		k = S[i0] - r1[r1.size() - 1]
	print("REPLAY kroki od myślenia: %d (d1 = %.4f)" % [k, d1])
	return clampf(k * 0.012, 0.0, 0.096)

func _thinks_since_task(_r: Array) -> int:
	var prev := ""
	var prevtask := -1
	var k := -1
	for r in rows:
		if float(r[0]) > t0 + 1e-6:
			break
		var c := str(_c(r, 0x430, false))
		var task := int(_c(r, 0x304, false))
		if task == 1 and prevtask != 1:
			k = 0
		elif task == 1 and prev != "" and c != prev:
			k += 1
		elif task != 1:
			k = -1
		prev = c
		prevtask = task
	return maxi(k, 0)

func _inject_ai(g, r: Array) -> void:
	var ai = g.actors[uid].get("airai")
	if ai == null:
		return
	g.actors[uid]["attack_prio"] = 0   # w zapisie zadanie 0 przez cały czas (bez celu) [test]
	ai.scan_target = 0
	ai.attack_t = 0.0
	ai.pending_target = 0
	# Etap 218: OA_REPLAY_TARGET="x,y,z" (układ gry) — stojący cel: gracz portu przeniesiony w miejsce klienta z zapisu
	# i zatrzymany; przy zadaniu 1 w wierszu (+0x304) atak na niego z czasem 30 − (t0 − OA_REPLAY_TASK_T0) [test]
	var tg := OS.get_environment("OA_REPLAY_TARGET")
	if tg != "":
		var c := tg.split(",")
		var tp := Vector3(float(c[0]), float(c[1]), -float(c[2]))
		for u2 in g.actors:
			var o2: Dictionary = g.actors[u2]
			if String(o2.get("kind", "")) == "player" and o2.get("node") is OaAircraft:
				target_uid = u2
				var pn: OaAircraft = o2["node"]
				pn.global_position = tp
				var rid2: int = OaAircraft.world_room_index(g.room_of(tp))
				if rid2 >= 0:
					pn.set_room(rid2)
				pn.set_momentum(Vector3())
				pn.set_ang_momentum(Vector3())
				pn.throttle = 0.0
				pn.simulate = false   # cel stoi jak uśpiony pojazd (pęd 0, AfVehicle +0x458 ≥ 2000) — kukła klienta w zapisie [test]
				break
		if target_uid and int(_c(r, 0x304, false)) == 1:
			g.actors[uid].erase("attack_prio")
			ai.scan_target = target_uid
			if OS.get_environment("OA_REPLAY_TASK_T0") == "auto":
				# Etap 219: licznik bieżącego zadania z zapisu — 30 000 ms − 108 ms za każde myślenie po myśleniu, w którym
				# zadanie stało się bieżące (AfAItask::Refresh odejmuje na początku myślenia) [test, kod]
				ai.attack_ms = 30000 - 108 * _thinks_since_task(r)
			else:
				ai.attack_t = 30.0 - (t0 - float(OS.get_environment("OA_REPLAY_TASK_T0")))
			ai.pending_target = 0
	ai.thinks = int(_c(r, 0x430, false))
	if OS.get_environment("OA_REPLAY_THINK") == "auto":
		ai.think_acc = _think_phase()
	else:
		ai.think_acc = float(OS.get_environment("OA_REPLAY_THINK")) if OS.has_environment("OA_REPLAY_THINK") else 0.0
	print("REPLAY faza myślenia %.3f zadanie %d ms" % [ai.think_acc, int(ai.attack_ms)])
	if "last_sim" in ai:
		ai.last_sim = n.get_sim_time()
	ai.floor_t = _c(r, 0x444, true)
	ai.ceil_t = _c(r, 0x448, true)
	ai.fan_idx = int(_c(r, 0x450, false))
	for i in 11:
		ai.bins[i] = _c(r, 0x454 + 4 * i, true)
	for j in 32:
		ai.fan_pts[j] = OaNetGame._gv(Vector3(_c(r, 0x600 + 12 * j, true), _c(r, 0x604 + 12 * j, true), _c(r, 0x608 + 12 * j, true)))
	ai.fan_prev = OaNetGame._gv(Vector3(_c(r, 0x794, true), _c(r, 0x798, true), _c(r, 0x79c, true)))
	ai.dodge_clear = _c(r, 0x7a4, true)
	ai.dodge_side = _c(r, 0x7ac, true)
	ai.burst = _c(r, 0x7b8, true)
	ai.beam_t = _c(r, 0x7bc, true)
	ai.ceil_cnt = int(_c(r, 0x7c8, false))
	ai.floor_cnt = int(_c(r, 0x7cc, false))
	ai.ctl["thr"] = _inv(round(_v(r, "przep") * 255.0)) / 2.55
	ai.ctl["elev"] = _inv(round(_v(r, "wys") / 0.043)) / 0.32
	ai.ctl["ail"] = _inv(round(_v(r, "lotki") / 0.043)) / 0.32
