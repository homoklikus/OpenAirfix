extends Node
class_name OaInteractives
# Etap 64: zachowanie obiektów interaktywnych AfEngine.dll bez własnej obsługi w mission_game.gd:
# IaBlind (roleta), IaHatch (klapa strychu z drabinką), IaMailbox (skrzynka na listy), IaElevator (podnośnik
# w garażu) i IaWindow (szyba). Opis i adresy — docs/INTERACTIVES.md.
#
# Dom w Godocie jest spłaszczony (wszystkie węzły CCF są dziećmi korzenia domu), a obiekty ruszają węzłami
# w układzie rodzica z CCF. Hierarchię odtwarza „rig” z łańcuchów CcNull obiektów świata kolizji
# (world_collision["objects"][i]["null"] = „rodzic/…/węzeł_obiektu”) [kod: dane CCF]. Układ gry → Godot:
# odbicie z (mirror Z), więc przesunięcie Δz gry = −Δz w Godocie. Obroty (Etap 66, Cc.dll): CcSrtNode z trybem
# kątów (SetAxisRotation 0x1000e910: +0x90 = 1) buduje macierz w 0x1000eae1 jako M = Rz·Rx·Ry (flaga +0xdc = 0)
# z wierszowych obrotów 0x10002390 (z: x' = c·x + s·y, y' = c·y − s·x), 0x10002290 (x), 0x10002310 (y), każdy
# mnożony z prawej [kod]. Przy wektorach wierszowych obrót z działa pierwszy (w układzie węzła), a po transpozycji
# do bazy Godota i odbiciu z: kąt z gry θ → obrót Godota wokół z o −θ, kąt x gry φ → obrót Godota wokół x o +φ
# [kod + przekształcenie układu]. Zmiana jednego kąta = base · R(Δ) w układzie węzła (dla x — gdy kąt z = 0).

var game: Node = null
var rigs := {}      # uid → rig
var state := {}     # uid → stan obiektu
const DIRS := ["Sound\\Ingame\\Interactives"]

func setup(house: Node3D) -> void:
	if house == null:
		return
	var n := {}
	for uid in game.actors:
		var a: Dictionary = game.actors[uid]
		if a["kind"] != "interactive":
			continue
		var t: String = a["type"]
		if not (t in ["IaBlind", "IaHatch", "IaMailbox", "IaElevator", "IaWindow", "IaBathtub"]):
			continue
		var rig := _rig(a, house)
		if rig.is_empty():
			continue
		rigs[uid] = rig
		var st := {}
		state[uid] = st
		var par := String(a.get("ins3", ""))
		match t:
			"IaBlind": _blind_init(a, st, par)
			"IaHatch": _hatch_init(a, st, par)
			"IaMailbox": _mailbox_init(a, st, par)
			"IaElevator": _elevator_init(a, st, par)
			"IaWindow": _window_init(a, st)
			"IaBathtub": _bath_init(a, st, par)
		n[t] = int(n.get(t, 0)) + 1
	if not n.is_empty():
		game._log("obiekty interaktywne z zachowaniem (Etap 64): %s" % [n])

func handles(uid: int) -> bool:
	return state.has(uid)

# ------------------------------------------------------------------ rig

func _rig(a: Dictionary, house: Node3D) -> Dictionary:
	var wc = game.world_collision
	if not (wc is Dictionary):
		return {}
	var root: Node3D = a["node"]
	var rkey := "n:" + String(a["name"]).to_lower()
	var hx: Transform3D = house.global_transform
	var rig := {"root": root, "base": root.global_transform, "nodes": {}, "order": [], "objs": []}
	var objs: Array = wc.get("objects", [])
	# środki trójkątów obiektów (podpowiedź położenia przy wyborze węzła spośród jednakowo nazwanych)
	var centre := {}
	for o in objs:
		if o.has("tris") and (o["tris"] as PackedVector3Array).size() > 0:
			var box := AABB((o["tris"] as PackedVector3Array)[0], Vector3())
			for v in o["tris"]:
				box = box.expand(v)
			centre[String(o.get("mesh", "")).to_lower()] = hx * box.get_center()
	for o in objs:
		var chain := String(o.get("chain", ""))
		if chain == "":   # dane z JSON bez łańcucha meshy — same CcNull
			for nm in String(o.get("null", "")).split("/", false):
				chain += ("/" if chain != "" else "") + "n:" + nm
		var el := chain.split("/", false)
		var ri := -1
		for j in el.size():
			if el[j].to_lower() == rkey:
				ri = j
				break
		if ri < 0:
			continue
		var parent := ""
		var under: Array = []
		var ok := true
		for j in range(ri - 1, -1, -1):
			var key := el[j].to_lower()
			under.append(key.substr(2))
			if not rig["nodes"].has(key):
				var nm := el[j].substr(2)
				var is_mesh := key.begins_with("m:")
				var nd := _near(house, nm, centre.get(nm.to_lower(), root.global_position) if is_mesh else root.global_position, is_mesh)
				if nd == null:
					ok = false
					break
				rig["nodes"][key] = {"node": nd, "parent": parent, "name": nm.to_lower(), "under": under.duplicate()}
				rig["order"].append(key)
			parent = key
		if not ok:
			continue
		var okey := "m:" + String(o.get("mesh", o.get("name", ""))).to_lower()
		if not rig["nodes"].has(okey):
			var mi := _near(house, String(o.get("name", "")), centre.get(okey.substr(2), root.global_position), true)
			if mi == null:
				continue
			rig["nodes"][okey] = {"node": mi, "parent": parent, "name": String(o.get("name", "")).to_lower(),
				"under": under.duplicate()}
			rig["order"].append(okey)
		var e: Dictionary = rig["nodes"][okey]
		e["obj"] = true
		e["dyn"] = game.dyn_objects.has(e["node"])
		rig["objs"].append(okey)
	if rig["objs"].is_empty():
		return {}
	# kolejność: rodzic przed dzieckiem
	var done := {"": true}
	var ordered: Array = []
	while ordered.size() < rig["order"].size():
		var moved := false
		for key in rig["order"]:
			if not done.has(key) and done.has(rig["nodes"][key]["parent"]):
				done[key] = true
				ordered.append(key)
				moved = true
		if not moved:
			break
	rig["order"] = ordered
	rig["dpos"] = Vector3.ZERO
	rig["drot"] = Basis()
	for key in rig["order"]:
		var e: Dictionary = rig["nodes"][key]
		e["base"] = _g0(rig, e["parent"]).affine_inverse() * (e["node"] as Node3D).global_transform
		e["dpos"] = Vector3.ZERO
		e["drot"] = Basis()
		e["pre"] = Basis()
	return rig

func _g0(rig: Dictionary, key: String) -> Transform3D:
	if key == "":
		return rig["base"]
	return (rig["nodes"][key]["node"] as Node3D).global_transform

func _near(house: Node3D, nm: String, p: Vector3, mesh: bool) -> Node3D:
	if nm == "":
		return null
	var best: Node3D = null
	var bd := 1e9
	# rodzeństwo o tej samej nazwie Godot numeruje („normal”, „normal2”…), więc także nazwa + liczba
	for n in house.find_children(nm + "*", "Node3D", true, false):
		if (n is MeshInstance3D) != mesh:
			continue
		var suf := String(n.name).substr(nm.length())
		if suf != "" and not suf.is_valid_int():
			continue
		var q: Vector3 = (n as Node3D).global_position
		if mesh:
			q = ((n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()).get_center()
		var d: float = q.distance_to(p)
		if d < bd:
			bd = d
			best = n
	return best if bd < 30.0 else null

# położenie węzła: G(rodzic) · (podstawa z przesunięciem dpos w układzie rodzica, obrotem pre w układzie rodzica
# i drot w układzie węzła)
func _apply(uid: int) -> void:
	var rig: Dictionary = rigs[uid]
	var g := {}
	var b0: Transform3D = rig["base"]
	g[""] = Transform3D(b0.basis * (rig["drot"] as Basis), b0.origin + b0.basis * (rig["dpos"] as Vector3))
	(rig["root"] as Node3D).global_transform = g[""]
	for key in rig["order"]:
		var e: Dictionary = rig["nodes"][key]
		var b: Transform3D = e["base"]
		g[key] = (g[e["parent"]] as Transform3D) * Transform3D((e["pre"] as Basis) * b.basis * (e["drot"] as Basis),
			b.origin + (e["dpos"] as Vector3))
		(e["node"] as Node3D).global_transform = g[key]

func _node(uid: int, nm: String) -> Dictionary:
	return rigs[uid]["nodes"].get("n:" + nm, {})

func _mesh_entry(uid: int, nm: String) -> Dictionary:
	for key in rigs[uid]["objs"]:
		var e: Dictionary = rigs[uid]["nodes"][key]
		if e["name"] == nm:
			return e
	return {}

# przesunięcie / obrót obiektu (siatki) względem rodzica: ruch węzła obiektu w CCF
func _mesh_move(uid: int, nm: String, dpos: Vector3, drot := Basis()) -> void:
	var m := _mesh_entry(uid, nm)
	if m.is_empty():
		return
	m["dpos"] = dpos
	m["drot"] = drot

func _play(a: Dictionary, id: int) -> void:
	if game.snd:
		game.snd.actor_play(a, OaSound.IA_SAMPLES, DIRS, id)

func _stop(a: Dictionary, id: int) -> void:
	if game.snd:
		game.snd.actor_stop(a, id)

static func _gz(d: float) -> Vector3:   # przesunięcie wzdłuż z gry w układzie Godota
	return Vector3(0.0, 0.0, -d)

# ------------------------------------------------------------------ trafienia, zdarzenia

# trafienie pociskiem w punkcie p (ProjectileCollision, slot 28): część — siatka rigu zawierająca p
func hit(p: Vector3, shooter: int, dmg: float, v: Vector3) -> void:
	for uid in state:
		var part := _hit_part(uid, p)
		if part == "":
			continue
		var a: Dictionary = game.actors[uid]
		match a["type"]:
			"IaBlind": _blind_shot(uid)
			"IaHatch": _hatch_shot(uid)
			"IaMailbox": _mailbox_shot(uid, part)
			"IaElevator": _elevator_shot(uid, part)
			"IaWindow": _window_shot(uid, part, dmg, v, shooter)
			"IaBathtub": _bath_shot(uid, part)

func _hit_part(uid: int, p: Vector3) -> String:
	var best := ""
	var bv := 1e18
	for key in rigs[uid]["objs"]:
		var m: Dictionary = rigs[uid]["nodes"][key]
		var mi: MeshInstance3D = m["node"]
		if not mi.visible:
			continue
		var box: AABB = (mi.global_transform * mi.get_aabb()).grow(0.12)
		if box.has_point(p):
			var vol := box.get_volume()
			if vol < bv:
				bv = vol
				best = m["name"]
	return best

# DoorOpen / DoorClose / DoorLock / DoorUnlock ze skryptu (zdarzenia 0xbd, 0xbe, 0xc0, 0xc2 do obiektu)
func door_event(uid: int, ev: String) -> void:
	var a: Dictionary = game.actors[uid]
	match a["type"]:
		"IaBlind": _blind_event(uid, ev)
		"IaHatch": _hatch_event(uid, ev)

# obrażenia (zdarzenie 0x7d) — tylko szyba (IaBreakable)
func damage(uid: int, amount: float, from_uid: int) -> bool:
	if not state.has(uid) or game.actors[uid]["type"] != "IaWindow":
		return false
	_window_damage(uid, amount, from_uid)
	return true

func _physics_process(dt: float) -> void:
	if game == null or dt <= 0.0:
		return
	for uid in state:
		var a: Dictionary = game.actors[uid]
		match a["type"]:
			"IaBlind": _blind_tick(uid, dt)
			"IaHatch": _hatch_tick(uid, dt)
			"IaMailbox": _mailbox_tick(uid, dt)
			"IaElevator": _elevator_tick(uid, dt)
			"IaBathtub": _bath_tick(uid, dt)

# ------------------------------------------------------------------ IaBlind (AfEngine 0x1000b6f0…0x1000c7f0)
# Typ 0x1000b6f0(db, "shade", "roll", 1.0, 0.4, 4.0, 4.0): +0x80 „shade”, +0x84 „roll”, +0x88 przyspieszenie
# podnoszenia 1.0, +0x8c opuszczania 0.4, +0x90 obrót wałka 4.0, +0x94 czas samoczynnego podniesienia 4 s;
# próbki curtainup (8), curtaindown (7) [kod]. Instancja 0x1000b8f0…: stan zamknięta (+0x3ed = 1) [kod].
# 0x73: węzły shade/roll, y zamknięcia +0x3e8 = y(shade), otwarcia +0x3e4 = y + atof(INS3 +0x84) [kod].
func _blind_init(a: Dictionary, st: Dictionary, par: String) -> void:
	st.merge({"closed": true, "open": false, "up": false, "down": false, "lock": false, "v": 0.0, "acc": 0.4,
		"y": 0.0, "y_open": par.to_float() if par != "" else 4.5, "t": 0.0})

func _blind_event(uid: int, ev: String) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	match ev:
		"open", "set_open":   # 0xbd (0x1000c2c7…): gdy nie otwarta — próbka 8, podnoszenie, przyspieszenie +0x88
			if not st["open"] and not st["up"]:
				_play(a, 8)
				st["up"] = true
				st["down"] = false
				st["acc"] = 1.0
		"close", "set_closed":   # 0xbe: gdy nie zamknięta — próbka 7, opuszczanie, przyspieszenie +0x8c
			if not st["closed"] and not st["down"]:
				_play(a, 7)
				st["down"] = true
				st["up"] = false
				st["acc"] = 0.4
		"lock": st["lock"] = true      # 0xc0
		"unlock": st["lock"] = false   # 0xc2

# ProjectileCollision 0x1000baa0: bez ruchu i blokady; zamknięta z +0x88 ≠ 0 i +0x94 = 0 → 0xbd, otwarta
# z +0x8c ≠ 0 → 0xbe — do siebie i do skryptów (0xfe000000) [kod]. Rolety mają +0x94 = 4, więc strzał tylko
# opuszcza podniesioną roletę.
func _blind_shot(uid: int) -> void:
	var st: Dictionary = state[uid]
	if st["up"] or st["down"] or st["lock"]:
		return
	if st["open"]:
		_blind_event(uid, "close")
		game._trigger_event("close", uid)

# ruch (zdarzenia 0x76/0x78, 0x1000bf37…0x1000c14f): v += dt·przyspieszenie; y = y + v (podnoszenie) albo
# y − v (opuszczanie) aż do granicy; wałek obraca się o ±4·v wokół osi z [kod]. Ruch zależy od liczby klatek
# jak w oryginale (przesunięcie o v na klatkę). Zamknięta i +0x94 ≠ 0: licznik +0x3f8 += dt (ms); po 4 s
# zdarzenie 0xbd do siebie i do skryptów (0x1000c155…) [kod].
func _blind_tick(uid: int, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	var moved := false
	if st["up"]:
		st["closed"] = false
		st["v"] = float(st["v"]) + dt * float(st["acc"])
		st["y"] = float(st["y"]) + float(st["v"])
		if float(st["y"]) >= float(st["y_open"]):
			st["y"] = st["y_open"]
			st["v"] = 0.0
			st["open"] = true
			st["up"] = false
		_blind_roll(uid, 4.0 * float(st["v"]))
		moved = true
	elif st["down"]:
		st["open"] = false
		st["v"] = float(st["v"]) + dt * float(st["acc"])
		st["y"] = float(st["y"]) - float(st["v"])
		if float(st["y"]) <= 0.0:
			st["y"] = 0.0
			st["v"] = 0.0
			st["t"] = 0.0
			st["closed"] = true
			st["down"] = false
		_blind_roll(uid, -4.0 * float(st["v"]))
		moved = true
	if moved:
		_mesh_move(uid, "shade", Vector3(0.0, float(st["y"]), 0.0))
		_apply(uid)
	if st["closed"]:
		st["t"] = float(st["t"]) + dt
		if float(st["t"]) >= 4.0:
			st["t"] = 0.0
			_blind_event(uid, "open")
			game._trigger_event("open", uid)

func _blind_roll(uid: int, ang: float) -> void:
	var m := _mesh_entry(uid, "roll")
	if m.is_empty():
		return
	# obrót macierzy węzła o kąt wokół osi z układu rodzica (0x1000bfc3…: M·Rz w konwencji wierszowej, ten sam
	# wzór co 0x10002390) [kod] → w Godocie obrót z lewej o −kąt
	m["pre"] = Basis(Vector3.BACK, -ang) * (m["pre"] as Basis)

# ------------------------------------------------------------------ IaHatch (AfEngine 0x10011850…0x100124f0)
# Klapa strychu z rozkładaną drabinką: węzeł obiektu obraca się (kąt z, +0xd8 CcAxisRot), węzły piece1 i piece2
# (dzieci piece0) wysuwają się wzdłuż z rodzica [kod]. INS3 +0x84: długość wysuwu P (atof, hatch01: 4) [kod].
func _hatch_init(a: Dictionary, st: Dictionary, par: String) -> void:
	st.merge({"closed": true, "swing": false, "unfold": false, "lock": false, "down": false, "th": 0.0, "v": 0.0,
		"t": 0.0, "P": par.to_float() if par != "" else 4.0})

# ProjectileCollision 0x10011ae0: bez wysuwania (+0x3fb), na serwerze, zamknięta (+0x3f9) → 0xbd do siebie
# i do skryptów [kod]
func _hatch_shot(uid: int) -> void:
	var st: Dictionary = state[uid]
	if st["unfold"] or not st["closed"]:
		return
	_hatch_event(uid, "open")
	game._trigger_event("open", uid)

# 0xbd (0x1001211a): bez blokady (+0x3fc) — próbka 9 hatchopen, ruch klapy i drabinki, prędkość i czas 0;
# 0xc0: blokada tylko zamkniętej; 0xc2: odblokowanie [kod]
func _hatch_event(uid: int, ev: String) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	match ev:
		"open", "set_open":
			if st["lock"] or not st["closed"]:
				return
			_play(a, 9)
			st["swing"] = true
			st["unfold"] = true
			st["closed"] = false
			st["v"] = 0.0
			st["t"] = 0.0
		"lock":
			if st["closed"]:
				st["lock"] = true
		"unlock": st["lock"] = false

# Ruch (0x10011e6e…): d = 0.27^dt; v = d·v − 1.36986·0.108·cos θ·(d − 1); θ −= 36·v·dt (klapa opada do −π/2
# i waha się z tłumieniem); +0x3f8 = 1 po przekroczeniu −π/2 [kod]. Drabinka: t += 2·dt; piece1 dla 1 < t < P + 1:
# z = z0 − (t − 1), na końcu z0 − P; piece2 dla 2 < t < P + 2 tak samo, na końcu próbka 9 i koniec wysuwu [kod].
# Impuls od wybuchów (zdarzenie 0x7b) pominięty — w klapie ±4e-7 rad/s, bryłę sztywną z impulsem ma tylko IaFootball,
# nieużywana w danych (R109, Etap 270) [kod; uproszczenie bez wpływu].
func _hatch_tick(uid: int, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	if not st["swing"]:
		return
	var d := pow(0.27, dt)
	var th: float = st["th"]
	var v: float = d * float(st["v"]) + cos(th) * 0.108 * (d - 1.0) * -1.36986
	st["v"] = v
	th -= v * dt * 36.0
	st["th"] = th
	if not st["down"] and th < -1.5708:
		st["down"] = true
	# kąt z gry θ → obrót Godota o −θ (nagłówek; zgodne z obrazem z Etapu 64 — klapa opada) [kod]
	rigs[uid]["drot"] = Basis(Vector3.BACK, -th)
	if st["unfold"]:
		var t: float = st["t"]
		var t2 := t + 2.0 * dt
		var P: float = st["P"]
		var p1 := _node(uid, "piece1")
		if t > 1.0 and P + 1.0 > t and not p1.is_empty():
			p1["dpos"] = _gz(-P if t2 > P + 1.0 else -(t2 - 1.0))
		var p2 := _node(uid, "piece2")
		if t > 2.0 and P + 2.0 > t and not p2.is_empty():
			if t2 > P + 2.0:
				p2["dpos"] = _gz(-P)
				st["unfold"] = false
				_play(a, 9)
			else:
				p2["dpos"] = _gz(-(t2 - 2.0))
		st["t"] = t2
	_apply(uid)

# ------------------------------------------------------------------ IaMailbox (AfEngine 0x10013cf0…0x10014a30)
# Skrzynka: węzły „hatch” (klapka) i „flag” (chorągiewka); kąt z (+0xd8). INS3 +0x84: kąt opuszczenia
# chorągiewki w stopniach (mailbox_3: 90) [kod]. Próbka 14 metalsqueek [kod].
func _mailbox_init(a: Dictionary, st: Dictionary, par: String) -> void:
	var th0 := 0.0
	var h := _node(a["uid"], "hatch")
	if not h.is_empty():
		th0 = -(h["base"] as Transform3D).basis.get_euler().z   # kąt z gry = −kąt Godota
	st.merge({"open": false, "close": false, "sig": false, "done": false, "fdown": false, "fup": false,
		"th0": th0, "th": th0, "v": 0.0, "t": 0.0, "ph": 0.0,
		"ph_t": -deg_to_rad(par.to_float() if par != "" else 90.0)})

# ProjectileCollision 0x10013ee0: bez ruchu klapki, na serwerze, trafiony wielokąt obiektu hatch_1 albo hatch_2
# → 0xc7 do siebie i do skryptów [kod]
func _mailbox_shot(uid: int, part: String) -> void:
	var st: Dictionary = state[uid]
	if st["open"] or st["close"] or not (part in ["hatch_1", "hatch_2"]):
		return
	# 0xc7 (0x100143b0): próbka 14, otwieranie, chorągiewka w dół, czas 0, v = −0.0025 [kod]
	_play(game.actors[uid], 14)
	st["open"] = true
	st["fdown"] = true
	st["done"] = false
	st["t"] = 0.0
	st["v"] = -0.0025

# Ruch (0x10014401…): klapka — d = 0.27^dt; v = d·v − 1.36986·0.108·cos(θ + π/2)·(d − 1); θ −= 68·v·dt; po
# przekroczeniu π — 0xbd do skryptów (raz); po 10 s zamykanie: θ −= dt do θ0; po 11.5 s chorągiewka w górę.
# Chorągiewka: ±1.5 rad/s między kątem początkowym a początkowym − kąt z INS3 [kod].
func _mailbox_tick(uid: int, dt: float) -> void:
	var st: Dictionary = state[uid]
	if not (st["open"] or st["close"] or st["fdown"] or st["fup"]):
		return
	if st["open"]:
		var d := pow(0.27, dt)
		var th: float = st["th"]
		var v: float = d * float(st["v"]) + cos(th + 1.5708) * 0.108 * (d - 1.0) * -1.36986
		st["v"] = v
		th -= v * dt * 68.0
		st["th"] = th
		if not st["sig"] and th > PI:
			st["sig"] = true
			game._trigger_event("open", uid)
		st["t"] = float(st["t"]) + dt
		if float(st["t"]) > 10.0:
			st["sig"] = false
			st["open"] = false
			st["close"] = true
	elif st["close"]:
		st["th"] = float(st["th"]) - dt
		if float(st["th"]) < float(st["th0"]):
			st["th"] = st["th0"]
			st["close"] = false
			st["done"] = true
		st["t"] = float(st["t"]) + dt
		if float(st["t"]) > 11.5:
			st["fup"] = true
	if st["fdown"]:
		st["ph"] = float(st["ph"]) - 1.5 * dt
		if float(st["ph"]) < float(st["ph_t"]):
			st["ph"] = st["ph_t"]
			st["fdown"] = false
	elif st["fup"]:
		st["ph"] = float(st["ph"]) + 1.5 * dt
		if float(st["ph"]) >= 0.0:
			st["ph"] = 0.0
			st["fup"] = false
	var h := _node(uid, "hatch")
	if not h.is_empty():
		h["drot"] = Basis(Vector3.BACK, -(float(st["th"]) - float(st["th0"])))
	var f := _node(uid, "flag")
	if not f.is_empty():
		f["drot"] = Basis(Vector3.BACK, -float(st["ph"]))
	_apply(uid)

# ------------------------------------------------------------------ IaElevator (AfEngine 0x1000e380…0x1000f3e0)
# Podnośnik samochodowy: obiekt „elevator” (y), dźwignia „lever” (kąt x, +0xd0), wyzwalacz „trigger”. INS3 +0x84:
# „kąt dźwigni°\r\nwysokość” (elevator_garage: „30\r\n-3.625”): cel dźwigni = kąt0 + 30°, dół = y0 + (−3.625) [kod].
# Próbki: 10 elevatoralarm (pętla), 11 elevatorfall, 12 elevatorsmash, 13 elevatoron [kod].
func _elevator_init(a: Dictionary, st: Dictionary, par: String) -> void:
	var lines := par.replace("\r", "").split("\n")
	var ang := lines[0].to_float() if lines.size() > 0 and lines[0] != "" else 30.0
	var h := lines[1].to_float() if lines.size() > 1 else -3.625
	st.merge({"alarm": false, "fall": false, "rise": false, "land": false, "ready": true, "lfwd": false,
		"lback": false, "ta": 0.0, "ts": 1.0, "y": 0.0, "bottom": h, "v": 0.0, "ph": 0.0,
		"ph_t": deg_to_rad(ang)})

# ProjectileCollision 0x1000e740: bez opadania i podnoszenia, ≥ 2 s od ostatniego (+0x3f4), na serwerze,
# trafiony obiekt „trigger” albo „lever”: czas 0; w alarmie — stop 10, 0xbe do skryptów, dźwignia wraca;
# inaczej 0xc7 do siebie i do skryptów [kod]
func _elevator_shot(uid: int, part: String) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	if st["fall"] or st["rise"] or float(st["ts"]) < 2.0 or not (part in ["trigger", "lever"]):
		return
	st["ts"] = 0.0
	if st["alarm"]:
		_stop(a, 10)
		game._trigger_event("close", uid)
		st["alarm"] = false
		st["lfwd"] = false
		st["lback"] = true
		return
	# 0xc7 (0x1000f143): próbka 10, 0xbd do skryptów, alarm, dźwignia do przodu, czas alarmu 0 [kod]
	_play(a, 10)
	game._trigger_event("open", uid)
	st["alarm"] = true
	st["lfwd"] = true
	st["ta"] = 0.0

# Ruch (0x1000ecac…): alarm 8.5 s → próbka 11, opadanie; opadanie krokami 10 ms: v += 0.002, y −= v, poniżej
# dołu odbicie y = 2·dół − y, v ·= −0.5 i zgniecenie (0x1000f210); gdy v < 0.04 i y poniżej połowy — próbka 12
# (raz), po 10.5 s od startu alarmu stop 10, próbka 13, podnoszenie 0.8/s do góry (stop 13) [kod].
# Dźwignia: ±2.5 rad/s; po powrocie 0xbe do skryptów [kod].
func _elevator_tick(uid: int, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	st["ts"] = float(st["ts"]) + dt
	var moved := false
	if st["alarm"]:
		st["ta"] = float(st["ta"]) + dt
		if float(st["ta"]) > 8.5:
			_play(a, 11)
			st["alarm"] = false
			st["fall"] = true
			st["ready"] = false
	elif st["fall"]:
		var prev: float = st["y"]
		var bottom: float = st["bottom"]
		var s := 0.0
		while s < dt:
			st["v"] = float(st["v"]) + 0.002
			st["y"] = float(st["y"]) - float(st["v"])
			if float(st["y"]) < bottom:
				_elevator_smash(uid, prev)
				st["y"] = 2.0 * bottom - float(st["y"])
				st["v"] = float(st["v"]) * -0.5
			s += 0.01
		_elevator_smash(uid, prev)
		if float(st["v"]) < 0.04 and 0.5 * bottom > float(st["y"]):
			if not st["land"]:
				_stop(a, 11)
				_play(a, 12)
			st["land"] = true
			st["ta"] = float(st["ta"]) + dt
			if float(st["ta"]) > 10.5:
				_stop(a, 10)
				_play(a, 13)
				st["fall"] = false
				st["rise"] = true
				st["lback"] = true
				st["land"] = false
		moved = true
	elif st["rise"]:
		st["y"] = float(st["y"]) + 0.8 * dt
		if float(st["y"]) >= 0.0:
			_stop(a, 13)
			st["rise"] = false
			st["ready"] = true
			st["y"] = 0.0
		moved = true
	if st["lfwd"]:
		st["ph"] = float(st["ph"]) + 2.5 * dt
		if float(st["ph"]) >= float(st["ph_t"]):
			st["ph"] = st["ph_t"]
			st["lfwd"] = false
		moved = true
	elif st["lback"]:
		st["ph"] = float(st["ph"]) - 2.5 * dt
		if float(st["ph"]) < 0.0:
			game._trigger_event("close", uid)
			st["lback"] = false
			st["ph"] = 0.0
		moved = true
	if moved:
		_mesh_move(uid, "elevator", Vector3(0.0, float(st["y"]), 0.0))
		_mesh_move(uid, "lever", Vector3.ZERO, Basis(Vector3.RIGHT, float(st["ph"])))   # kąt x gry → +kąt Godota
		_apply(uid)

# Zgniecenie 0x1000f210 [kod]: na serwerze, gdy podnośnik opadł (dy = prev − y > 0): dla każdego pojazdu
# (vtable+0x94) w tym samym pokoju (vtable+0x68) PhLine od położenia pojazdu (vtable+0x5c) do położenie + (0, dy, 0):
# pokój podnośnika (+0x30), bez portali (+0x34 = 0), z obiektami dynamicznymi (+0x35 = 1), BSP statyczne, dwustronnie
# (+0x37 = 0), bez własnego BSP pojazdu (vtable+0x3c / +0x38); obiekt najbliższego trafienia (0x1007c204) z
# właścicielem +0x19c = podnośnik → 0x7d z 9999 od podnośnika. Etap 92: odcinek po BSP (wcześniej prostopadłościan
# siatki „elevator”). Bez danych BSP — dawny prostopadłościan [uproszczenie].
func _elevator_smash(uid: int, prev: float) -> void:
	var st: Dictionary = state[uid]
	var dy := prev - float(st["y"])
	if dy <= 0.0:
		return
	var room := String(game.actors[uid].get("room", ""))
	var ri := OaAircraft.world_room_index(room) if room != "" else -1
	var own := {}
	for key in rigs[uid]["objs"]:
		var nd = rigs[uid]["nodes"][key].get("node")
		if nd is Node:
			own[nd] = true
	var box := AABB()
	var m := _mesh_entry(uid, "elevator")
	if not m.is_empty():
		var mi: MeshInstance3D = m["node"]
		box = mi.global_transform * mi.get_aabb()
	for u in game.actors.keys():
		var t: Dictionary = game.actors[u]
		if not t["alive"] or not (t["kind"] in ["ground", "air", "player"]):
			continue
		if room != "" and game.actor_room(u) != room:
			if OS.has_environment("OA_ELEV") and t["kind"] == "player":
				print("OA_ELEV pokój gracza ", game.actor_room(u), " ≠ ", room)
			continue
		var p: Vector3 = t["node"].global_position
		var hit := false
		if ri >= 0 and OaAircraft.world_room_count() > 0:
			var h: Dictionary = OaAircraft.trace_line_flags(p, p + Vector3(0.0, dy, 0.0), ri, t["node"], true, true, false, true)
			if h["hit"]:
				var body = OaAircraft.world_body_node(int(h["source"]))
				hit = body is Node and (own.has(body) or own.has((body as Node).get_parent()))
				if OS.has_environment("OA_ELEV"):
					print("OA_ELEV odcinek %s dy %.3f trafienie t %.3f źródło %d węzeł %s" % [p, dy, float(h["t"]), int(h["source"]),
						(body as Node).get_parent().name if body is Node else "—"])
		elif not m.is_empty():
			hit = p.x >= box.position.x and p.x <= box.end.x and p.z >= box.position.z and p.z <= box.end.z \
				and p.y <= box.position.y and box.position.y <= p.y + dy
		if hit:
			game._log("IaElevator %s: zgniecenie %s" % [game.actors[uid]["name"], t["name"]])
			game.damage(u, 9999.0, uid)

# ------------------------------------------------------------------ IaWindow (AfEngine 0x10014a30…0x10015280)
# Szyba = IaBreakable (typ 0x1000c7f0, instancja 0x1000ca70 z flagą zrzutu 0 — bez znajdziek) z próbką 3
# breakglass [kod]. Zdrowie 20, zdarzenie 125 (0x1000d3cd): 0xb3 do wyzwalaczy, przy 0 — 0xbf (rozbicie: slot
# 0xc4 → odłamki) i 0xbb: węzeł „normal…” ukryty z wyłączonymi zderzeniami, „broken…” widoczny (GetByName
# z dopasowaniem przedrostka, Cc.dll 0x100014d0) [kod]. Na starcie (0xbc) „broken…” ukryte [kod].
func _window_init(a: Dictionary, st: Dictionary) -> void:
	st.merge({"health": 20.0, "broken": false, "dir": Vector3.ZERO})
	a["alive"] = true
	for key in rigs[a["uid"]]["objs"]:
		var m: Dictionary = rigs[a["uid"]]["nodes"][key]
		if _is_broken(m):
			(m["node"] as Node3D).visible = false
			_collide(m["node"], false)

func _is_broken(m: Dictionary) -> bool:
	for u in m["under"]:
		if String(u).begins_with("broken"):
			return true
	return String(m["name"]).begins_with("broken")

func _collide(mi: Node, on: bool) -> void:
	for b in mi.find_children("*", "CollisionObject3D", true, false):
		OaAircraft.set_collision_body_enabled(b, on)

# ProjectileCollision 0x10014d80: kierunek odłamków +0x538 = ± oś z węzła zgodnie z kierunkiem pocisku [kod]
func _window_shot(uid: int, part: String, dmg: float, v: Vector3, shooter: int) -> void:
	var st: Dictionary = state[uid]
	if st["broken"]:
		return
	var m := _mesh_entry(uid, part)
	if m.is_empty() or _is_broken(m):
		return
	if v.length_squared() > 0.0:
		var z: Vector3 = (game.actors[uid]["node"] as Node3D).global_transform.basis.z.normalized()
		st["dir"] = z if v.normalized().dot(z) > 0.0 else -z
	if dmg > 0.0:
		_window_damage(uid, dmg, shooter)

# Etap 206 [kod IaBreakable 0x1000cd00…]: obrażenia (0x7d) tylko u serwera; przy zdrowiu 0 — 0xbf do szyby (u serwera
# przetworzenie: efekt + Broadcast, 0x1000d226), u odbiorcy 0xbf / 0xbb = rozbita, 0xbc = cała; INIT_REQ → 0xbb / 0xbc.
func net_window_break(uid: int) -> void:
	if state.has(uid) and not state[uid]["broken"]:
		_window_damage(uid, 1e9, 0, true)

func _window_damage(uid: int, amount: float, _from: int, from_net := false) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	if st["broken"]:
		return
	var dn = game.dogfight.net if game.get("dogfight") and game.dogfight else null
	if dn and not dn.is_server and not from_net:
		return   # klient: szybę rozbija serwer (0xbf)
	game._trigger_event("hit", uid)   # 0xb3
	st["health"] = maxf(0.0, float(st["health"]) - amount)
	if float(st["health"]) > 0.0:
		return
	st["broken"] = true
	var box := AABB()
	var have := false
	var first: MeshInstance3D = null
	for key in rigs[uid]["objs"]:
		var m: Dictionary = rigs[uid]["nodes"][key]
		var mi: MeshInstance3D = m["node"]
		if _is_broken(m):
			mi.visible = not OaLod.is_lod(mi)
			_collide(mi, true)
		else:
			if first == null:
				first = mi
				box = mi.get_aabb()
				have = true
			mi.visible = false
			_collide(mi, false)
	_play(a, 3)
	game._log("IaWindow %s: rozbita" % a["name"])
	if dn and dn.is_server:
		dn.ia_break(uid)
	game._trigger_event("killed", uid)
	game.cleared_pos = (a["node"] as Node3D).global_position
	game._trigger_event("cleared", uid)
	if game.effects and have:
		# Rozbicie 0x10014f40 [kod]: gromada w położeniu węzła okna (+0x84 obiektu +0x3cc); dla każdego „shard%d”
		# szablonu: położenie odłamka obrócone macierzą węzła (+0x58, bez skali), macierz odłamka = macierz węzła ·
		# skala węzła (+0x80) — szablon NIE jest skalowany do wymiarów szyby (Etap 92; wcześniej port dopasowywał
		# szablon ok. 2 × 3 do prostopadłościanu szyby — dawne uproszczenie).
		var nx: Transform3D = (a["node"] as Node3D).global_transform
		var ns := nx.basis.get_scale()
		var xf := Transform3D(nx.basis.orthonormalized(), nx.origin)
		var dir: Vector3 = st["dir"]
		if dir == Vector3.ZERO:
			dir = xf.basis.z.normalized()
		if OS.has_environment("OA_IA"):
			print("IAWIN węzeł %s skala %s szyba (środek) %s kierunek %s" % [nx.origin, ns, (first.global_transform * box).get_center(), dir])
		game.effects.shards(xf, ns, dir, Vector3.ONE)

# ------------------------------------------------------------------ IaBathtub (AfEngine 0x10008cf0…0x1000ab10, Etap 208)
# Typ 0x10008cf0: próbki waterin (0x10), waterout (0x11), knobturn (0x12); instancja 0x10008f20 (0x450 B): pełna
# (+0x444 = 1), reszta flag 0 [kod]. Zdarzenie 0x73 (0x10009319…): węzły surface01…surface13 (+0x3c8, sprintf
# „surface%02d” od 1; wszystkie Hide, od drugiej DisableDynamicBsp), „handle” (+0x3fc, korek: kąt z +0xd8 —
# +0x428 = kąt spoczynku, +0x42c = kąt − 1), „knob_left” (+0x404), „knob_right” (+0x400), strale01…03 (+0x408…,
# strumienie z kranu). Poziom wody: +0x41c = y surface01 (maks.), +0x420 = maks. − atof(INS3, wiersz 1), +0x418
# bieżący; +0x438 = y strale01, +0x43c = atof(wiersz 2) + (maks. − min.) [kod].
# Trafienie pociskiem (slot 28, 0x10009060): bez napełniania / opróżniania, tylko serwer (0x10028a30); część
# „handle” przy pełnej → 0xc5 EMPTY, „faucet” / „knob_left” / „knob_right” przy pustej → 0xc6 FILL; zdarzenie
# lokalnie do wanny i do skryptów (0xfe) [kod]. Odbiór (0x1000aac1 / 0x1000aa1c): EMPTY bez pustej — Broadcast
# pewny, próbka 0x11, pełna = napełnianie = 0, opróżnianie = 1; FILL bez pełnej — Broadcast, próbki 0x12 i 0x10,
# strumienie od góry, +0x44a (woda leci) = 1, pusta = opróżnianie = 0, napełnianie = 1 [kod].
const BATH_PLUG_V := 1.6      # 0x1007cdd8: obrót korka [rad/s]
const BATH_LEVEL_V := 0.2     # 0x1007cdd4: zmiana poziomu [j/s]
const BATH_KNOB_BAND := 0.75  # 0x1007cdd0: pasmo obrotu kurków przy dnie / przy pełnej
const BATH_KNOB_K := 4.18879  # 0x1007cdcc (4π/3)
const BATH_KNOB_V := 3.0      # 0x1007cdc8
const BATH_SURF_DT := 0.09    # 0x1007cdf0: klatka falowania powierzchni (13 klatek)
const BATH_STREAM_DT := 0.15  # 0x1007cddc: klatka strumienia (3 klatki)
const BATH_WOBBLE := 0.02     # 0x1007cde0: przechył powierzchni

func _bath_init(a: Dictionary, st: Dictionary, par: String) -> void:
	var uid: int = a["uid"]
	var lines := par.split("\n")
	var depth := lines[0].to_float() if lines.size() > 0 else 0.0
	var extra := lines[1].to_float() if lines.size() > 1 else 0.0
	var surf: Array = []
	for i in range(1, 14):
		surf.append(_mesh_entry(uid, "surface%02d" % i))
	var strale: Array = []
	for i in range(1, 4):
		strale.append(_mesh_entry(uid, "strale%02d" % i))
	var lmax := 0.0
	if not (surf[0] as Dictionary).is_empty():
		lmax = (surf[0]["base"] as Transform3D).origin.y
	var top := 0.0
	if not (strale[0] as Dictionary).is_empty():
		top = (strale[0]["base"] as Transform3D).origin.y
	st.merge({"surf": surf, "strale": strale, "max": lmax, "min": lmax - depth, "level": lmax, "top": top,
		"cur_top": top, "bottom": top, "len": extra + depth, "plug": 0.0, "full": true, "empty": false, "filling": false,
		"emptying": false, "plug_back": false, "running": false, "knob_snd": false, "t_surf": BATH_SURF_DT, "i_surf": 0,
		"t_str": BATH_STREAM_DT, "i_str": 0, "wob": 0.0, "kl": 0.0, "kr": 0.0, "dirty": false, "seq": 0, "rseq": 0})
	for i in surf.size():
		var m: Dictionary = surf[i]
		if m.is_empty():
			continue
		(m["node"] as Node3D).visible = false
		if i > 0:
			_collide(m["node"], false)
	for m in strale:
		if not (m as Dictionary).is_empty():
			(m["node"] as Node3D).visible = false
	game._log("IaBathtub %s: poziom %.3f…%.3f, strumień %.3f / %.3f" % [a["name"], lmax - depth, lmax, top, extra + depth])

func _bath_shot(uid: int, part: String) -> void:
	var st: Dictionary = state[uid]
	if st["emptying"] or st["filling"]:
		return
	var dn = game.dogfight.net if game.get("dogfight") and game.dogfight else null
	if dn and not dn.is_server:
		return   # 0x10028a30: tylko serwer
	if part == "handle":
		if st["full"]:
			bath_event(uid, "empty")
	elif part in ["faucet", "knob_left", "knob_right"]:
		if st["empty"]:
			bath_event(uid, "fill")

# 0xc5 EMPTY / 0xc6 FILL (u serwera także z trafienia; u klienta z sieci)
func bath_event(uid: int, ev: String) -> void:
	if not state.has(uid) or game.actors[uid]["type"] != "IaBathtub":
		return
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	var dn = game.dogfight.net if game.get("dogfight") and game.dogfight else null
	match ev:
		"empty":
			if st["empty"]:
				return
			_play(a, 17)
			st["full"] = false
			st["filling"] = false
			st["emptying"] = true
		"fill":
			if st["full"]:
				return
			_play(a, 18)
			_play(a, 16)
			st["cur_top"] = st["top"]
			st["bottom"] = st["top"]
			st["running"] = true
			st["empty"] = false
			st["filling"] = true
			st["emptying"] = false
			st["knob_snd"] = false
		_:
			return
	game._log("IaBathtub %s: %s" % [a["name"], "opróżnianie" if ev == "empty" else "napełnianie"])
	if dn and dn.is_server:
		dn.ia_bath(uid, 0xc5 if ev == "empty" else 0xc6)

# stan 0x1000000 (23 B od +0x11): +0x14 u32 numer kolejny (+0x68; 0 w odpowiedzi na INIT_REQ), +0x18 f32 poziom
# (+0x418), +0x1c f32 kąt korka (+0x424), +0x20 pełna, +0x21 pusta, +0x22 napełnianie, +0x23 opróżnianie,
# +0x24 korek wraca (+0x448) [kod 0x100095ae / 0x1000964b + pomiar Etapu 202: −2.0, −0.0, pełna]. Odbiór
# (0x1000a988): tylko nowszy numer (0x10028960), bez zmiany próbek [kod]. Kąt spoczynku korka w df_7 = −0
# (pomiar). +0x424 to kąt bezwzględny (start = kąt z macierzy węzła, 0x100094c7…0x100094e9; zapis do +0xd8 węzła,
# 0x10009aac) [kod]; wanna jest tylko w df_7 (pojedynek) i allied_5 (misja bez sieci) [pomiar], więc w grze sieciowej
# kąt względny portu = bezwzględny oryginału.
func bath_state_bytes(uid: int, seq: int) -> PackedByteArray:
	var st: Dictionary = state[uid]
	var b := PackedByteArray()
	b.resize(23)
	b.encode_u32(3, seq)
	b.encode_float(7, float(st["level"]))
	b.encode_float(11, float(st["plug"]))
	b[15] = 1 if st["full"] else 0
	b[16] = 1 if st["empty"] else 0
	b[17] = 1 if st["filling"] else 0
	b[18] = 1 if st["emptying"] else 0
	b[19] = 1 if st["plug_back"] else 0
	return b

func bath_state(uid: int, d: PackedByteArray) -> void:
	if not state.has(uid) or game.actors[uid]["type"] != "IaBathtub" or d.size() < 20:
		return
	var st: Dictionary = state[uid]
	var seq := int(d.decode_u32(3))
	if seq != 0 and int(st["rseq"]) != 0 and seq <= int(st["rseq"]):
		return
	st["rseq"] = seq
	st["level"] = d.decode_float(7)
	st["plug"] = d.decode_float(11)
	st["full"] = d[15] != 0
	st["empty"] = d[16] != 0
	st["filling"] = d[17] != 0
	st["emptying"] = d[18] != 0
	st["plug_back"] = d[19] != 0
	if st["filling"]:
		st["running"] = true
	_bath_place(uid)

func _bath_place(uid: int) -> void:
	var st: Dictionary = state[uid]
	var dy: float = float(st["level"]) - float(st["max"])
	# Etap 224 (R71) [kod 0x1000978a…0x10009a…]: bieżąca klatka co krok dostaje macierz od nowa — jednostkowa, obrót
	# π/2 wokół y (0x1007cde8), potem Rx(0.02·cos t) i Rz(0.02·sin t) mnożone z prawej (wektory wierszowe — obroty
	# w osiach rodzica, po obrocie π/2). Obrót π/2 = podstawa klatki z CCF (wszystkie Surface01…13 mają Ry(−90°) po
	# odbiciu osi z) [pomiar], więc port składa przechył w osiach rodzica. Rachunek [kod 0x1000987d…0x1000999c]:
	# obrót wierszowy z prawej (y' = c·y + s·z; x' = c·x + s·y) to w kolumnach Rx(−a), Rz(−b); odbicie z (S·R·S)
	# zmienia znak obrotu wokół x, a wokół z nie — w Godocie Rz(−b)·Rx(a)·podstawa (do Etapu 256 port miał Rz(+b)).
	var tilt := Basis(Vector3.BACK, -BATH_WOBBLE * sin(float(st["wob"]))) * Basis(Vector3.RIGHT, BATH_WOBBLE * cos(float(st["wob"])))
	for i in (st["surf"] as Array).size():
		var m: Dictionary = st["surf"][i]
		if not m.is_empty():
			m["dpos"] = Vector3(0.0, dy, 0.0)
			var b0: Basis = (m["base"] as Transform3D).basis
			m["drot"] = (b0.inverse() * tilt * b0) if i == int(st["i_surf"]) else Basis()
	_mesh_move(uid, "handle", Vector3.ZERO, Basis(Vector3.BACK, -float(st["plug"])))
	_mesh_move(uid, "knob_left", Vector3.ZERO, Basis(Vector3.UP, float(st["kl"])))
	_mesh_move(uid, "knob_right", Vector3.ZERO, Basis(Vector3.UP, float(st["kr"])))
	var L: float = st["len"]
	var sc: float = (float(st["cur_top"]) - float(st["bottom"])) / L if L > 0.0 else 0.0
	for m in st["strale"]:
		if not (m as Dictionary).is_empty():
			m["dpos"] = Vector3(0.0, float(st["cur_top"]) - float(st["top"]), 0.0)
			m["drot"] = Basis.from_scale(Vector3(1.0, maxf(sc, 0.001), 1.0))
	_apply(uid)

# Ruch (0x100096ee…0x1000a955, zdarzenia 0x76–0x78) [kod]:
# - klatki powierzchni: co 0.09 s Hide(bieżąca), następna (mod 13) Unhide; bieżąca przechylona o 0.02·cos t / 0.02·sin t
#   (t = suma dt) — oryginał najpierw zeruje macierz i obraca o π/2 wokół y (= podstawa z CCF, Etap 224);
# - strumienie: co 0.15 s Hide(bieżący, poprzedni), następny (mod 3) widoczny tylko, gdy woda leci (+0x44a);
# - opróżnianie: korek −= 1.6·dt do kąta − 1, poziom −= 0.2·dt; przy minimum koniec próbki 0x11, pusta, korek wraca
#   (+0x448: += 1.6·dt do kąta spoczynku);
# - napełnianie: poziom += 0.2·dt; przy maksimum pełna, woda nie leci. Kurki: poniżej min. + 0.75 obrót
#   sin((poziom − min.)·4π/3)·3·dt (lewy −, prawy +, wokół osi y węzła), powyżej maks. − 0.75 obrót wsteczny
#   z sin((maks. − poziom)·4π/3) i raz próbka 0x12 + koniec 0x10. Strumień: góra +0x430, dół +0x434 (wzory
#   z 0x1000a7b2…), y strumienia = góra, skala y = (góra − dół) / +0x43c.
# Woda w świecie kolizji: Surface01…13 to dynamiczne BSP z wodą (15), ciała kolizji idą za węzłem klatki — poziom wody
# w kolizji = poziom obrazu (Etap 224, pomiar AlliedMission5: 15.507 → 13.510 → 14.907 razem z węzłem).
func _bath_tick(uid: int, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	var st: Dictionary = state[uid]
	var surf: Array = st["surf"]
	if OS.has_environment("OA_TEST_BATH"):   # test: trafienie korka po OA_TEST_BATH s (≤ 1 → 3 s), kurka po opróżnieniu; zapis stanu co 1 s
		var dn0 = game.dogfight.net if game.get("dogfight") and game.dogfight else null
		if not (dn0 and dn0.is_server and dn0.ready_conns.is_empty()):   # serwer: czas liczony od wczytania poziomu przez klienta
			st["tt"] = float(st.get("tt", 0.0)) + dt
		var t1 := OS.get_environment("OA_TEST_BATH").to_float()
		if float(st["tt"]) > (t1 if t1 > 1.0 else 3.0) and not st.has("t_shot1"):
			st["t_shot1"] = true
			_bath_shot(uid, "handle")
		if st["empty"] and not st.has("t_shot2"):
			st["t_shot2"] = true
			_bath_shot(uid, "knob_left")
		if int(st["tt"]) != int(float(st["tt"]) - dt):
			# Etap 224 (R71): poziom wody w świecie kolizji — odcinek pionowy przez środek bieżącej klatki powierzchni
			var sn: Dictionary = surf[int(st["i_surf"])]
			if not sn.is_empty() and OaAircraft.world_room_count() > 0:
				var c: Vector3 = (sn["node"] as Node3D).global_position
				var hw: Dictionary = OaAircraft.trace_world(c + Vector3(0, 0.5, 0), c - Vector3(0, 1.5, 0), int(a.get("room_idx", -1)) if a.has("room_idx") else OaAircraft.world_room_index(String(a.get("room", ""))), true, true)
				if not st.has("dbg_basis"):
					st["dbg_basis"] = true
					for e in surf:
						if not (e as Dictionary).is_empty():
							game._log("wanna klatka %s: podstawa %s pre %s" % [(e["node"] as Node3D).name, (e["base"] as Transform3D).basis, e.get("pre", Basis())])
				game._log("wanna kolizja: trafienie %s y=%.3f powierzchnia %d (węzeł y=%.3f)" % [hw.get("hit", false), c.y + 0.5 - 2.0 * float(hw.get("t", 0.0)), int(hw.get("surface", -1)), c.y])
			game._log("wanna t=%.0f poziom %.3f korek %.3f kurki %.2f/%.2f strumień %.3f…%.3f flagi %d%d%d%d%d" % [st["tt"], st["level"], st["plug"],
				st["kl"], st["kr"], st["cur_top"], st["bottom"], int(st["full"]), int(st["empty"]), int(st["filling"]), int(st["emptying"]), int(st["plug_back"])])
	st["t_surf"] = float(st["t_surf"]) - dt
	if float(st["t_surf"]) < 0.0:
		st["t_surf"] = float(st["t_surf"]) + BATH_SURF_DT
		var cur: Dictionary = surf[int(st["i_surf"])]
		if not cur.is_empty():
			(cur["node"] as Node3D).visible = false
		st["i_surf"] = (int(st["i_surf"]) + 1) % surf.size()
		var nx: Dictionary = surf[int(st["i_surf"])]
		if not nx.is_empty():
			(nx["node"] as Node3D).visible = not OaLod.is_lod(nx["node"])
	st["wob"] = float(st["wob"]) + dt
	var strale: Array = st["strale"]
	st["t_str"] = float(st["t_str"]) - dt
	if float(st["t_str"]) < 0.0:
		st["t_str"] = float(st["t_str"]) + BATH_STREAM_DT
		var i0: int = st["i_str"]
		for j in [i0, (i0 + 2) % 3]:
			if not (strale[j] as Dictionary).is_empty():
				(strale[j]["node"] as Node3D).visible = false
		st["i_str"] = (i0 + 1) % 3
		var sj: Dictionary = strale[int(st["i_str"])]
		if not sj.is_empty():
			(sj["node"] as Node3D).visible = bool(st["running"])
	var lmin: float = st["min"]
	var lmax: float = st["max"]
	if st["emptying"]:
		st["dirty"] = true
		st["plug"] = maxf(float(st["plug"]) - dt * BATH_PLUG_V, -1.0)
		st["level"] = float(st["level"]) - dt * BATH_LEVEL_V
		if float(st["level"]) <= lmin:
			_stop(a, 17)
			st["level"] = lmin
			st["empty"] = true
			st["emptying"] = false
			st["plug_back"] = true
	elif st["filling"]:
		st["dirty"] = true
		var lv: float = float(st["level"]) + dt * BATH_LEVEL_V
		if lv >= lmax:
			st["running"] = false
			lv = lmax
			st["full"] = true
			st["filling"] = false
		st["level"] = lv
		if lmin + BATH_KNOB_BAND > lv:
			var k := sin((lv - lmin) * BATH_KNOB_K) * dt * BATH_KNOB_V
			st["kl"] = float(st["kl"]) - k
			st["kr"] = float(st["kr"]) + k
		elif lmax - BATH_KNOB_BAND < lv:
			var k2 := sin((lmax - lv) * BATH_KNOB_K) * dt * BATH_KNOB_V
			st["kl"] = float(st["kl"]) + k2
			st["kr"] = float(st["kr"]) - k2
			if not st["knob_snd"]:
				_play(a, 18)
				_stop(a, 16)
			st["knob_snd"] = true
		var top: float = st["top"]
		var L: float = st["len"]
		if lv < lmin + 0.17:
			st["bottom"] = top if lv <= lmin + 0.1 else top - (lv - 0.1 - lmin) * L * 14.285714
		else:
			st["bottom"] = (lv - lmin) + (top - L)
			if lv > lmax - 0.06:
				st["cur_top"] = maxf(top - (lv + 0.06 - lmax) * L * 16.666667, float(st["bottom"]))
	if st["plug_back"]:
		st["plug"] = float(st["plug"]) + dt * BATH_PLUG_V
		if float(st["plug"]) >= 0.0:
			st["plug"] = 0.0
			st["plug_back"] = false
	_bath_place(uid)
