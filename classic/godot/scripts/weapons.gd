# OpenAirfix — broń i pociski (docs/WEAPONS.md, Etap 43).
# Karabin (główna), działko, rakiety i bomby (poboczne) z poziomami techniki 0–4, wybuch obszarowy jak FxExplosionAnim.
# Pocisk: p += v·dt + ½·a·dt², v += a·dt (NfProjectile::ProcessEvent, AfEngine 0x10035bd0) [kod].
extends Node3D

# Parametry z Projectiles.type [kod]; indeks = poziom techniki.
#   interval — odstęp strzałów (+0x8c w SetTechLevel), speed — prędkość pocisku, dmg — +0x48 typu amunicji,
#   accel — przyspieszenie instancji, life — czas życia (+0x8c instancji), max/portion — magazynek i porcja znajdźki.
const WEAPONS := {
	"MGun": {"interval": [0.12, 0.11, 0.10, 0.09, 0.08], "speed": [40.0, 55.0, 70.0, 85.0, 100.0],
		"dmg": [3.0, 4.0, 5.0, 6.0, 7.0], "accel": Vector3(0, -1.1784, 0), "life": 4.0, "max": 500, "portion": 250},
	# Cannon: SetTechLevel 0x10008fa0…0x10009048; kierunek 0.8·celowanie + 0.2·celowanie domyślne, +0.2·prędkość
	# pojazdu (0x100093d5…0x100094fd). Instancja 0x100098e0: przyspieszenie (0, −1.1784, 0), czas życia wg poziomu
	# amunicji 0.9 / 1.5 / 2.0 / 3.5 / 5.0 s i liczba odbić +0x208 = 0 / 0 / 2 / 4 / 8 (0x10009a8f…0x10009af9);
	# trafienie aktora 0x10009d30: obrażenia + wybuch 0x10009bd0 (FxExplosionAnim, R = 0.05·D) [kod, Etap 44].
	"Cannon": {"interval": [1.2, 1.0, 0.9, 0.8, 0.7], "speed": [14.0, 16.0, 18.0, 20.0, 24.0],
		"dmg": [9.0, 11.0, 13.0, 15.0, 18.0], "accel": Vector3(0, -1.1784, 0), "life": 4.0,
		"life_t": [0.9, 1.5, 2.0, 3.5, 5.0], "bounce": [0, 0, 2, 4, 8], "explode": true, "max": 100, "portion": 25},
	# Rocket: SetTechLevel 0x1000f7e0; strzał 0x1000f940…0x1000fd5e (prędkość = kierunek·speed + 0.2·prędkość pojazdu);
	# instancja 0x100100f0: czas życia 4 s, przyspieszenie 0 (lot prosty); trafienie aktora 0x10010760 → obrażenia +0x48,
	# potem wybuch 0x100104b0 (FxExplosionAnim, promień 0.05·obrażenia).
	"Rocket": {"interval": [0.9, 0.8, 0.7, 0.6, 0.5], "speed": [7.0, 9.0, 12.0, 15.0, 20.0],
		"dmg": [9.0, 11.0, 13.0, 16.0, 19.0], "accel": Vector3(), "life": 4.0, "max": 120, "portion": 30, "explode": true},
	# Bomb: SetTechLevel 0x10007cb0; zrzut 0x10007da0 (prędkość = prędkość pojazdu); instancja 0x100084d7…0x10008514:
	# czas życia 10 s, przyspieszenie (0, −2.946, 0); bomby kasetowe wg poziomu (0x100084a6, 0x10008704…0x100088f2).
	"Bomb": {"interval": [1.8, 1.4, 1.0, 0.8, 0.6], "speed": [0.0, 0.0, 0.0, 0.0, 0.0],
		"dmg": [28.0, 34.0, 40.0, 46.0, 52.0], "accel": Vector3(0, -2.946, 0), "life": 10.0, "max": 50, "portion": 20,
		"explode": true, "cluster": [0, 0, 1, 2, 4], "turn": 0.2},
	# Missile (WpMissile, jeden poziom — WpMissileAmmoTech0): broń 0x1000bad0 — odstęp 1.0, prędkość +0x124 = 10,
	# stożek celowania +0xf0 = 0.7 i zasięg +0xf4 = 40; strzał 0x1000bbd0…0x1000bee2: v = kierunek·10 + 0.2·v_pojazdu,
	# punkty zaczepu na przemian. Instancja 0x1000c177: czas życia 10, +0x128 = 1 (naprowadzanie), +0x12c = 10.
	# Trafienie aktora 0x1000c740: obrażenia +0x48 = 12, potem wybuch 0x1000c490 (R = 0.05·D) [kod].
	"Missile": {"interval": [1.0], "speed": [10.0], "dmg": [12.0], "accel": Vector3(), "life": 10.0, "max": 25,
		"portion": 10, "explode": true, "homing": true, "aim_cos": 0.7, "aim_range": 40.0},
	# ParaMine (WpParaMine, jeden poziom): broń 0x1000ccc0 — odstęp 0.6; zrzut 0x1000ce10…0x1000d0f2 z każdego
	# punktu zaczepu (każdy zużywa sztukę), v = 0.4·v_pojazdu. Instancja 0x1000d340: czas życia 30. Lot i zapalnik
	# — ProcessEvent 0x1000dbe0 (patrz _mine_step). Trafienie aktora 0x1000d7f0: tylko wybuch, bez obrażeń bezpośrednich.
	"ParaMine": {"interval": [0.6], "speed": [0.0], "dmg": [30.0], "accel": Vector3(), "life": 30.0, "max": 40,
		"portion": 20, "explode": true, "mine": true, "turn": 0.2},
	# ABomb (WpABomb, jeden poziom): broń 0x10006b00 — odstęp 1.6; zrzut 0x10006bd0…: v = prędkość pojazdu;
	# instancja 0x100073ed…0x10007410: czas życia 10, przyspieszenie (0, −2.946, 0) jak bomba. Zderzenie z aktorem
	# (0x100075e0) — tylko wybuch, bez obrażeń bezpośrednich. Wybuch 0x100074a0 → FxABombExplosion: promień
	# 0.03·D (0x10013640) = 2.4, pole +0x35 = 6.0; obrażenia w AfFX.type 0x100057f9…: D·(1 − d²/R²), gdy > 1 [kod].
	"ABomb": {"interval": [1.6], "speed": [0.0], "dmg": [80.0], "accel": Vector3(0, -2.946, 0), "life": 10.0, "max": 10,
		"portion": 5, "explode": true, "no_direct": true, "blast_r": 0.03, "abomb": true, "turn": 0.2},
	# ParticleBeam (WpParticlebeam, broń 0x1000e670, Refresh 0x1000eb30…0x1000ef23) — bez pocisków, ładunek +0x314:
	# przy wciśniętym spuście i amunicji ładunek += 3·dt; wyładowanie, gdy rand()/32767·ładunek ≥ 0.5: obrażenia
	# 4·ładunek celowi namierzonemu przez AfWeapon (+0x15c; pojazd dostaje też impuls 150·obrażenia wzdłuż
	# kierunku od strzelca); amunicja −= int(2·ładunek) (≥ 0), ładunek = ułamek(2·ładunek) [kod].
	"ParticleBeam": {"interval": [0.0], "speed": [0.0], "dmg": [0.0], "accel": Vector3(), "life": 0.0, "max": 150,
		"portion": 50, "beam": 4.0, "beam_imp": 150.0},
	# Teslacoil (WpTeslacoil, broń 0x10010ea0, Refresh 0x10011370…0x100117dc): ładunek jak ParticleBeam, obrażenia
	# 5·ładunek łańcuchowo po liście ogniw (0x10003f50, opis przy _tesla_chain), każde następne ×0.3, impuls 120 [kod].
	"Teslacoil": {"interval": [0.0], "speed": [0.0], "dmg": [0.0], "accel": Vector3(), "life": 0.0, "max": 150,
		"portion": 50, "beam": 5.0, "beam_imp": 120.0, "chain": true},
}
# Etap 277: „use next” nie idzie po tej tablicy — patrz select(); tablica tylko rozpoznaje bronie poboczne
const SECONDARY := ["Cannon", "Rocket", "Bomb", "Teslacoil", "ParticleBeam", "Missile", "ParaMine", "ABomb"]
# AfAmmo ctor 0x10024680: domyślne pola naprowadzania +0x130 = 0.95 (cos stożka), +0x134 = 16 (zasięg) — Missile ich
# nie nadpisuje (0x1000c177) [kod]
const HOMING_COS := 0.95
const HOMING_RANGE := 16.0
const HOMING_LOS := 0.9      # 0x1007d910: przeszkoda bliżej niż 0.9 odcinka zrywa namiar [kod]
const AIM_COS := 0.95    # stożek namierzania AfWeapon::Refresh [kod]
const AIM_RANGE := 16.0
const MAX_BULLETS := 512

var game  # mission_game.gd
var bullets := []   # {p, v, age, owner, dmg, kind, tech, life, accel, node}
var cooldown := {}  # "uid:broń" → s
var mm: MultiMesh
var fx := []        # {node, age}

func snd() -> OaSound:
	return OaSound.instance

func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.012, 0.08)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	mesh.material = mat
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_BULLETS
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)

# ------------------------------------------------------------------ wybór broni

static func tech_of(a: Dictionary) -> int:
	return clampi(int(a.get("tech", 0.0)), 0, 4)

# poziom obcięty do liczby typów amunicji broni (SetTechLevel: min(poziom, max_tech − 1)) [kod]
static func _ti(spec: Dictionary, tech: int) -> int:
	return mini(tech, (spec["dmg"] as Array).size() - 1)

# „use <broń>” / „use next” (user.ini: 1 cannon, 2 rocket, 3 bomb, Space next)
func select(uid: int, name: String) -> void:
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a.get("weapons", {})
	if name == "next":
		# Etap 277 [kod]: „use next” = zdarzenie 0x43 do pojazdu (Dogfighter.exe 0x413f96); AfVehicle::ProcessEvent
		# (AfEngine, case 0x43) idzie od bieżącej broni (+0x494) po liście +0x48c / +0x7c, pomija broń główną (+0x490)
		# i nazwy ≤ 2 znaków, bez sprawdzania amunicji, z zawijaniem, i wysyła 0x41 z nazwą. AttachWeapon (0x10021290)
		# dopisuje na początek listy — kolejność od najnowszej broni. Słownik „weapons” zachowuje kolejność dodania,
		# więc lista = odwrócone klucze bez MGun.
		var order: Array = []
		for k in w:
			if String(k) in SECONDARY:
				order.push_front(String(k))
		if order.is_empty():
			return
		var cur: String = a.get("secondary", "")
		var i := order.find(cur)   # brak wybranej (−1) → głowa listy, jak w kodzie (+0x494 = 0)
		var cand: String = order[(i + 1) % order.size()]
		if cand != cur:
			a["secondary"] = cand
			_net_use(uid, cand)
		return
	if w.has(name):
		a["secondary"] = name
		_net_use(uid, name)

# Etap 209: wybór broni pobocznej w grze sieciowej — 0x41 do własnego pojazdu [pomiar Etapu 205]
func _net_use(uid: int, kind: String) -> void:
	var dn = game.dogfight.net if game.get("dogfight") and game.dogfight else null
	if dn and uid == game.player_uid:
		dn.weapon_use(uid, kind)

# broń poboczna: wybrana (+0x494) — także bez amunicji; oryginał nie przełącza broni sam (zapis +0x494 tylko
# w SelectSecondary AirCraft 0x10007600 z 0x41 / AI) [kod, Etap 277]. Samolot AI bez wyboru: pierwsza posiadana
# (AI dostaje jedną broń poboczną — set_weapon_property — i wybiera ją sama) [projekt własny: wynik równoważny].
func secondary_of(uid: int) -> String:
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a.get("weapons", {})
	var cur: String = a.get("secondary", "")
	if cur != "" and w.has(cur):
		return cur
	if uid == game.player_uid:
		return ""
	for c in SECONDARY:
		if w.get(c, 0) > 0:
			a["secondary"] = c
			return c
	return cur

func add_ammo(uid: int, kind: String, amount: int) -> void:
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a.get("weapons", {})
	w[kind] = min(int(WEAPONS[kind]["max"]) if WEAPONS.has(kind) else 9999, int(w.get(kind, 0)) + amount)
	a["weapons"] = w

# ------------------------------------------------------------------ strzał

func _ready_to_fire(uid: int, kind: String, delta: float) -> bool:
	var key := "%d:%s" % [uid, kind]
	var cd: float = cooldown.get(key, 0.0) - delta
	if cd > 0.0:
		cooldown[key] = cd
		return false
	cooldown[key] = 0.0
	return true

func _set_cooldown(uid: int, kind: String, t: float) -> void:
	cooldown["%d:%s" % [uid, kind]] = t

# cel w stożku cos ≥ 0.95 i zasięgu 16 (AfWeapon::Refresh 0x100228a0) z wyprzedzeniem t = odległość / prędkość [kod];
# zwraca kierunek do punktu celowania albo Vector3() bez celu
func _lead_dir(uid: int, from: Vector3, fwd: Vector3, speed: float, cone := AIM_COS, rng := AIM_RANGE) -> Vector3:
	var u := aim_target(uid, from, fwd, cone, rng)
	if u == 0:
		return Vector3()
	var t: Dictionary = game.actors[u]
	var to: Vector3 = t["node"].global_position - from
	var tv := Vector3()
	if t["node"] is OaAircraft:
		tv = t["node"].get_velocity()
	return (to + tv * (to.length() / max(speed, 0.01))).normalized()

# Namierzanie AfWeapon::Refresh (AfEngine 0x100228a0; this = podobiekt +0x18, więc pola −0x18) [kod, Etap 71]:
# krok stały 1/24 s, tylko broń aktywna. Pola broni: +0xd0 kierunek celowania (w układzie pojazdu), +0xec cel (uid),
# +0xf0 cos stożka (0.95), +0xf4 zasięg (16), +0xf8 = 0.3 (wygładzanie), +0xdc… = odległość·celowanie.
#  1. stary cel: zostaje, gdy żyje, nie jest właścicielem, d² ≤ zasięg², cos(nos, kierunek) ≥ stożek i — tylko dla
#     lokalnego gracza — odcinek właściciel → cel przez BSP (z obiektami dynamicznymi) nie trafia albo trafia
#     w t ≥ 0.9 albo w obiekt celu (0x10022a8c…);
#  2. inaczej pojazdy (vtable+0x94 ≠ 0) innej drużyny (GetTeamId +0x8c, bez sojuszy): najbliższy z d² ≤ zasięg²
#     i cos ≥ stożek; dla lokalnego gracza odcinek nie może trafić niczego poza obiektem celu (0x10022c3f…);
#  3. bez pojazdu — obiekty interaktywne (vtable+0x98 ≠ 0) z CanLockTarget (slot 0x9c: IaBlind, IaElevator,
#     IaLightswitch — NfActor::IsBsp = true; pozostałe AfInteractive::CanLockTarget = false) w tym samym pokoju
#     (vtable+0x68), położenie GetLockPos, najbliższy z cos ≥ 0.99, test jak w 1. (0x10022fc0…);
#  4. celowanie := normalizuj(0.3·celowanie + 0.7·kierunek do celu albo nos), z powrotem do układu pojazdu.
const LOCK_TYPES := ["IaBlind", "IaElevator", "IaLightswitch"]
var targ := {}   # "uid:broń" → {t, aim (układ pojazdu), acc, dist, dir}

func target_state(uid: int, kind := "MGun") -> Dictionary:
	return targ.get("%d:%s" % [uid, kind], {})

# odcinek właściciel → cel przez BSP od pokoju strzelającego (pokój śledzony przez portale — Etap 89; wcześniej
# prostopadłościany room_of) [kod: PhLine z pokoju pojazdu]
func _seg_ok(from: Vector3, to: Vector3, shooter: Node3D, tgt: Node3D, tolerant: bool, room := "") -> bool:
	if OaAircraft.world_room_count() <= 0 or not game.has_method("room_of"):
		return true
	var ri := OaAircraft.world_room_index(room if room != "" else game.room_of(from))
	if ri < 0:
		return true
	var h: Dictionary = OaAircraft.trace_line_flags(from, to, ri, shooter, true, true, true, false)
	if not h["hit"]:
		return true
	if tolerant and float(h["t"]) >= 0.9:
		return true
	return h["actor"] != null and h["actor"] == tgt

func _lock_pos(t: Dictionary) -> Vector3:
	return (t["node"] as Node3D).global_position

func targeting_step(dt: float) -> void:
	for uid in game.actors:
		var a: Dictionary = game.actors[uid]
		if not a["alive"] or not is_vehicle(a) or not (a["node"] is Node3D):
			continue
		_refresh_target(uid, "MGun", dt)
		var sec: String = a.get("secondary", "")
		if sec != "" and WEAPONS.has(sec):
			_refresh_target(uid, sec, dt)

func _refresh_target(uid: int, kind: String, dt: float) -> void:
	var key := "%d:%s" % [uid, kind]
	var st: Dictionary = targ.get(key, {})
	if st.is_empty():
		st = {"t": 0, "aim": Vector3(0, 0, 1), "acc": 0.0, "dist": 0.0, "dir": Vector3(0, 0, 1)}
		targ[key] = st
	st["acc"] = float(st["acc"]) + dt
	if float(st["acc"]) < 1.0 / 24.0:
		return
	var a: Dictionary = game.actors[uid]
	var n: Node3D = a["node"]
	var spec: Dictionary = WEAPONS.get(kind, {})
	var cone: float = spec.get("aim_cos", AIM_COS)
	var rng: float = spec.get("aim_range", AIM_RANGE)
	var local: bool = uid == game.player_uid
	var myroom: String = game.actor_room(uid) if game.has_method("actor_room") else ""
	if myroom == "" and game.has_method("room_of"):
		myroom = game.room_of(n.global_position)
	while float(st["acc"]) >= 1.0 / 24.0:
		st["acc"] = float(st["acc"]) - 1.0 / 24.0
		var b := n.global_transform.basis.orthonormalized()
		var pos := n.global_position
		var fwd := b.z
		var best := 0
		var best_d2 := rng * rng
		var dir := fwd
		var t: int = st["t"]
		if t != 0 and t != uid and game.actors.has(t) and game.actors[t]["alive"]:
			var tt: Dictionary = game.actors[t]
			var tp := _lock_pos(tt) if tt["kind"] == "interactive" else (tt["node"] as Node3D).global_position
			var to := tp - pos
			var d2 := to.length_squared()
			if d2 <= best_d2 and d2 > 1e-12 and fwd.dot(to / sqrt(d2)) >= cone \
					and (not local or _seg_ok(pos, tp, n, tt["node"], true, myroom)):
				best = t
				best_d2 = d2
				dir = to / sqrt(d2)
		if best == 0:
			for u in game.actors:
				var c: Dictionary = game.actors[u]
				if u == uid or not c["alive"] or not is_vehicle(c) or int(c["team"]) == int(a["team"]):
					continue
				var cp: Vector3 = (c["node"] as Node3D).global_position
				var to2 := cp - pos
				var d22 := to2.length_squared()
				if d22 > best_d2 or d22 < 1e-12:
					continue
				var dn := to2 / sqrt(d22)
				if fwd.dot(dn) < cone:
					continue
				if local and not _seg_ok(pos, cp, n, c["node"], false, myroom):
					continue
				best = u
				best_d2 = d22
				dir = dn
		if best == 0:
			# pokój pojazdu (vtable+0x68 = GetRoom) — z BSP (Etap 89)
			for u in game.actors:
				var c2: Dictionary = game.actors[u]
				if c2["kind"] != "interactive" or not LOCK_TYPES.has(String(c2["type"])) or not (c2["node"] is Node3D):
					continue
				if String(c2.get("room", "")).to_lower() != myroom.to_lower():
					continue
				var lp := _lock_pos(c2)
				var to3 := lp - pos
				var d23 := to3.length_squared()
				if d23 > best_d2 or d23 < 1e-12:
					continue
				var dn3 := to3 / sqrt(d23)
				if fwd.dot(dn3) < 0.99:
					continue
				if local and not _seg_ok(pos, lp, n, null, true, myroom):
					continue
				best = u
				best_d2 = d23
				dir = dn3
		if local and best != int(st["t"]) and OS.has_environment("OA_TGTLOG") and game.has_method("_log"):
			game._log("cel %s: %s" % [kind, (game.actors[best]["name"] + " (" + game.actors[best]["type"] + ")") if best else "—"])
		st["t"] = best
		st["dist"] = sqrt(best_d2) if best != 0 else 0.0
		st["dir"] = dir
		var aw := ((b * (st["aim"] as Vector3)) * 0.3 + dir * 0.7).normalized()
		st["aim"] = b.inverse() * aw

# cel namierzony przez AfWeapon: stan z targeting_step (Refresh), a bez stanu — przybliżenie z Etapu 43
func aim_target(uid: int, from: Vector3, fwd: Vector3, cone := AIM_COS, rng := AIM_RANGE, kind := "") -> int:
	if kind == "":
		kind = "Missile" if cone != AIM_COS else "MGun"
	var st := target_state(uid, kind)
	if not st.is_empty():
		var tu: int = st["t"]
		return tu if tu != 0 and game.actors.has(tu) and game.actors[tu]["alive"] else 0
	return _aim_target_simple(uid, from, fwd, cone, rng)

func _aim_target_simple(uid: int, from: Vector3, fwd: Vector3, cone := AIM_COS, rng := AIM_RANGE) -> int:
	var best := cone
	var bu := 0
	for u in game.actors:
		var t: Dictionary = game.actors[u]
		if u == uid or not t["alive"] or t["kind"] in ["interactive", "breakable", "flammable"] or not game.is_enemy(uid, u):
			continue
		var to: Vector3 = t["node"].global_position - from
		var d := to.length()
		if d > rng or d < 0.01:
			continue
		var c := fwd.dot(to / d)
		if c > best:
			best = c
			bu = u
	return bu

# broń główna (MGun, +primattack)
func try_fire(uid: int, delta: float) -> void:
	if not _ready_to_fire(uid, "MGun", delta):
		return
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a.get("weapons", {})
	var tech := tech_of(a)
	var spec: Dictionary = WEAPONS["MGun"]
	var ammo: int = w.get("MGun", 0)
	# bez amunicji MGun strzela dalej, 10× wolniej [kod]
	_set_cooldown(uid, "MGun", float(spec["interval"][tech]) * (1.0 if ammo > 0 else 10.0))
	# pojazd AI: SetAmmo(100) co krok dla karabinu (+0x490) i broni dodatkowej (+0x494) — amunicja bez końca
	# (AirCraft 0x1000747b…0x1000748d, 0x100075c7…0x100075d9) [kod, Etap 46]
	if ammo > 0 and not a.get("ai", false):
		w["MGun"] = ammo - 1
	var n: Node3D = a["node"]
	var b := n.global_transform.basis.orthonormalized()
	var speed: float = spec["speed"][tech]
	var dir := _lead_dir(uid, n.global_position, b.z, speed)
	if dir == Vector3():
		dir = b.z
	var v0 := dir * speed
	if n is OaAircraft:
		v0 += n.get_velocity()
	var mp := mount_next(uid, "mgun")
	_spawn("MGun", uid, tech, mp, v0)
	if snd():
		snd().weapon("MGun", mp, tech)

# broń poboczna (+secattack): wybrana z Cannon/Rocket/Bomb; bez amunicji nie strzela [kod: Cannon]
func try_fire_secondary(uid: int, delta: float) -> void:
	var kind := secondary_of(uid)
	if kind == "" or not WEAPONS.has(kind) or not _ready_to_fire(uid, kind, delta):
		return
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a.get("weapons", {})
	if w.get(kind, 0) <= 0:
		return
	var spec: Dictionary = WEAPONS[kind]
	if spec.has("beam"):
		_beam_step(uid, kind, delta)
		return
	var tech := _ti(spec, tech_of(a))
	_set_cooldown(uid, kind, spec["interval"][tech])
	if not a.get("ai", false):
		w[kind] = int(w[kind]) - 1
	if OS.has_environment("OA_WLOG"):
		print("[%7.2f] broń: %s strzela %s (zostało %d)" % [game.time, a.get("name", str(uid)), kind, int(w[kind])])
	var n: Node3D = a["node"]
	var b := n.global_transform.basis.orthonormalized()
	var vveh := Vector3()
	if n is OaAircraft:
		vveh = n.get_velocity()
	var speed: float = spec["speed"][tech]
	# Etap 201: pocisk broni dodatkowej własnego samolotu w grze sieciowej — aktor 0x89 + 0xe2 (pomiar klienta oryginału)
	_announce_owner = uid if uid == game.player_uid else 0
	match kind:
		"Bomb":
			# prędkość = prędkość pojazdu [kod]; zaczep = slot „bomb” modelu (mount_next)
			_spawn(kind, uid, tech, mount_next(uid, "bomb"), vveh)
		"Rocket":
			var p0 := mount_next(uid, "rocket")
			var dir := _lead_dir(uid, p0, b.z, speed)
			if dir == Vector3():
				dir = b.z
			_spawn(kind, uid, tech, p0, dir * speed + vveh * 0.2)
		"Cannon":
			var p1 := mount_next(uid, "cannon")
			var lead := _lead_dir(uid, p1, b.z, speed)
			var dir2 := b.z if lead == Vector3() else (lead * 0.8 + b.z * 0.2).normalized()
			_spawn(kind, uid, tech, p1, dir2 * speed + vveh * 0.2)
		"ABomb":
			_spawn(kind, uid, tech, mount_next(uid, "special"), vveh)
		"Missile":
			var p2 := mount_next(uid, "special")
			var dir3 := _lead_dir(uid, p2, b.z, speed, spec["aim_cos"], spec["aim_range"])
			if dir3 == Vector3():
				dir3 = b.z
			_spawn(kind, uid, tech, p2, dir3 * speed + vveh * 0.2)
		"ParaMine":
			# zrzut z każdego punktu zaczepu (0x1000ce10…); slot „special” ma w modelach jeden węzeł special0 [kod + model]
			for mp in mounts(n, "special"):
				_spawn(kind, uid, tech, mp, vveh * 0.4)
	_announce_owner = 0

# działo cząsteczkowe i cewka Tesli — Refresh 0x1000eb30 / 0x10011370 (opis przy WEAPONS) [kod].
# Cel działa: cel AfWeapon (+0xec → +0x174, 0x1000f003…0x1000f070), a bez niego pierwszy aktor na promieniu 30 j.
# do przodu (0x10005860: koniec = położenie − 30·oś Z emitera, stała 0x10013454; emiter special0 / teslafx to macierz
# obrócona o π wokół Y węzła, nos w grze to −Z — promień idzie do przodu [kod, Etap 45]).
# Impuls wyładowania: 0.1·k_imp·obrażenia·d̂ (d = cel − poprzednie ogniwo), punkt (0, 0, 0) → bez momentu [kod].
func _beam_step(uid: int, kind: String, delta: float) -> void:
	var a: Dictionary = game.actors[uid]
	var w: Dictionary = a["weapons"]
	var spec: Dictionary = WEAPONS[kind]
	# ładunek +0x314 / +0x2b8 to float32: c := f32(c + 3·dt) (0x1000eba7…0x1000ebb7, Tesla 0x100113eb…0x100113f7);
	# próg: rand()·(1/32767)·c ≥ 0.5, rand() z MSVC 0…32767 (0x1000ebbd…0x1000ebe2, stała 0x1001346c) [kod, Etap 130]
	_beam_sound(uid, spec.get("chain", false))
	var c: float = _f32(float(a.get("charge", 0.0)) + 3.0 * _f32(delta))
	if float(OaRand.rand()) * RAND_SCALE * c >= 0.5:
		var dmg: float = float(spec["beam"]) * c
		var n: Node3D = a["node"]
		var b := n.global_transform.basis.orthonormalized()
		var chain: Array = _tesla_chain(uid) if spec.get("chain", false) else _beam_target(uid)
		# Etap 206: cel wiązki w sieci — 0xe0 SETBEAMCONNECTION {u32 uid celu, u32 0} od broni (Projectiles 0x1000f021 /
		# 0x1000f079: przy zmianie celu +0x174) [kod]; kukła innej maszyny bierze cel z sieci
		var dn = game.dogfight.net if game.get("dogfight") and game.dogfight else null
		if dn:
			if a.get("remote", false) and a.has("net_beam_chain"):
				chain = []
				for nt in a["net_beam_chain"]:   # ogniwa łańcucha z 0xe0 (Etap 210); 0 kończy łańcuch
					if not (int(nt) and game.actors.has(int(nt)) and game.actors[int(nt)]["alive"]):
						break
					chain.append(int(nt))
			elif uid == game.player_uid:
				dn.beam_target(uid, kind, chain)
		var prev: Vector3 = n.global_position
		var dd := dmg
		for t in chain:
			var tn: Node3D = game.actors[t]["node"]
			if game.actors[t]["kind"] == "interactive":
				game.interactive_hit(tn.global_position, uid)
			else:
				game.damage(t, dd, uid)
			if tn is OaAircraft:
				var dv: Vector3 = tn.global_position - prev
				if dv.length_squared() > 1e-12:
					tn.apply_impulse(dv.normalized() * 0.1 * float(spec["beam_imp"]) * dd, Vector3())
			_beam_fx(prev if prev != n.global_position else emitter_pos(n), tn.global_position)
			prev = tn.global_position
			dd *= 0.3
		if chain.is_empty():
			_beam_fx(emitter_pos(n), emitter_pos(n) + b.z * 3.0)
		# dźwięki wyładowań — `_beam_sound` (co klatkę wiązki, nie przy wyładowaniu; Etap 265)
		if OS.has_environment("OA_WLOG"):
			var names := []
			for t in chain:
				names.append(game.actors[t].get("name", str(t)))
			print("[%7.2f] broń: %s wyładowanie %s %.2f → %s" % [game.time, a.get("name", str(uid)), kind, dmg,
				", ".join(names) if names.size() else "—"])
		# amunicja += ftol(−2·c), najmniej 0; c := f32(2c − ftol(2c)) (0x1000edf8…0x1000ee43) [kod]
		if not a.get("ai", false):
			w[kind] = maxi(0, int(w[kind]) - int(2.0 * c))
		c = _f32(2.0 * c - float(int(2.0 * c)))
	a["charge"] = c

const RAND_SCALE := 3.0518509447574615e-05   # Projectiles 0x1001346c (f32 1/32767) [kod]

# zaokrąglenie do float32 — pola typu float w oryginale (zapis fstp DWORD) [kod]
static func _f32(x: float) -> float:
	var a := PackedFloat32Array([x])
	return a[0]

# Emiter promienia (Etap 45): węzeł „special0” modelu samolotu (Tesla — „teslafx” obiektu efektu, 0x10011a49;
# ParticleBeam — 0x10005860 na tym samym obiekcie pomocniczym); kod obraca jego macierz o π wokół osi Y węzła
# (0x10011b15…) i strzela wzdłuż −Z emitera. W modelach „special0” jest obrócony o 180° wokół Y względem samolotu,
# więc promień idzie do przodu samolotu [kod + model]; początek = położenie węzła (pod kadłubem, nieco z przodu).
func emitter_pos(n: Node3D) -> Vector3:
	var sp := n.find_child("special0", true, false)
	return (sp as Node3D).global_position if sp is Node3D else n.global_position

func _beam_target(uid: int) -> Array:
	var n: Node3D = game.actors[uid]["node"]
	var b := n.global_transform.basis.orthonormalized()
	var t := aim_target(uid, n.global_position, b.z)
	if t == 0:
		t = ray_actor(uid, emitter_pos(n), b.z, 30.0)
	return [t] if t != 0 else []

# pierwszy aktor na odcinku (PhLine::GetBspCollision → właściciel wielokąta) [kod]: z BSP świata — odcinek
# trace_projectile (wielokąty świata zasłaniają, bryły pojazdów trafiają; Etap 58); kule promienia trafienia dla
# aktorów bez bryły i bez archiwum gry [uproszczenie]
func ray_actor(skip: int, from: Vector3, dir: Vector3, length: float) -> int:
	var to := from + dir * length
	var best := length
	var bu := 0
	var room := -1
	if OaAircraft.world_room_count() > 0 and game.has_method("room_of"):
		room = OaAircraft.world_room_index(game.room_of(from))
	if room >= 0:
		var shooter: Node3D = game.actors[skip]["node"] if game.actors.has(skip) else null
		var th: Dictionary = OaAircraft.trace_projectile(from, to, room, shooter)
		if th["hit"]:
			best = length * float(th["t"])
			if th["actor"] != null:
				bu = _uid_of_node(th["actor"])
				if bu == skip or (bu != 0 and not game.actors[bu]["alive"]):
					bu = 0
	else:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if not hit.is_empty():
			best = from.distance_to(Vector3(hit["position"]))
	for u in game.actors:
		var t: Dictionary = game.actors[u]
		if u == skip or not t["alive"] or (room >= 0 and t.get("bsp_body", false)):
			continue
		var c: Vector3 = t["node"].global_position
		var s := (c - from).dot(dir)
		if s < 0.0 or s > best:
			continue
		if (from + dir * s).distance_to(c) < _hit_radius(t):
			best = s
			bu = u
	return bu

# Łańcuch cewki Tesli — 0x10003f50 (rekurencja, najwyżej 8 ogniw, licznik +0x1a0) [kod]:
# - pierwsze ogniwo: cel AfWeapon (+0xec), a bez niego pierwszy aktor na promieniu 100 j. (zasięg z wywołania
#   0x100118cb); może nim być nie-pojazd — wtedy jest jedynym ogniwem;
# - kolejne: najbliższy POJAZD (vtable +0x94) do bieżącego ogniwa, nie właściciel (+0x54), nie z listy, dowolnej
#   drużyny, w d² < zasięg²; test linii bieżące → kandydat (brak trafienia albo trafiony kandydat);
#   zasięg następnego kroku = 0.8·d (0x1001344c).
func _tesla_chain(uid: int) -> Array:
	var n: Node3D = game.actors[uid]["node"]
	var b := n.global_transform.basis.orthonormalized()
	var first := aim_target(uid, n.global_position, b.z)
	if first == 0:
		first = ray_actor(uid, emitter_pos(n), b.z, 100.0)
	if first == 0:
		return []
	var chain := [first]
	if not is_vehicle(game.actors[first]):
		return chain
	var rng := 100.0
	var space := get_world_3d().direct_space_state
	while chain.size() < 8:
		var cur: Vector3 = game.actors[chain[-1]]["node"].global_position
		var best := rng * rng
		var bu := 0
		for u in game.actors:
			var t: Dictionary = game.actors[u]
			if u == uid or u in chain or not t["alive"] or not is_vehicle(t):
				continue
			var d2: float = (t["node"].global_position - cur).length_squared()
			if d2 < best:
				best = d2
				bu = u
		if bu == 0:
			break
		var cp: Vector3 = game.actors[bu]["node"].global_position
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(cur, cp)).is_empty():
			break
		chain.append(bu)
		rng = 0.8 * sqrt(best)
	return chain

func _beam_fx(p0: Vector3, p1: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var l := p0.distance_to(p1)
	bm.size = Vector3(0.02, 0.02, max(l, 0.01))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.5, 0.8, 1.0, 0.9)
	bm.material = mat
	mi.mesh = bm
	add_child(mi)
	var mid := (p0 + p1) * 0.5
	var dir := (p1 - p0).normalized()
	var up := Vector3.UP if abs(dir.y) < 0.99 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(-dir, up), mid)
	fx.append({"node": mi, "age": 0.0, "life": 0.12, "size": 1.0, "static": true})

# Punkty zaczepu (Etap 45): AfVehicle 0x10021051…0x100210d1 szuka w modelu węzłów „%s0”, „%s_left0”, „%s_right0”
# dla nazwy slotu z typu broni (vtable+0x2c): bomb, cannon, mgun, rocket; Missile/ParaMine/ABomb/Beam/Tesla —
# „special” [kod]. Modele: <slot>_left0/_right0, Typhoon mgun_left1/right1, Stuka mgun_rear0, special0.
# Kolejność strzałów: zaczepy rotują (+0x108 mod +0x90) [kod]. Etap 277 [kod]: AddWeapon (0x10020ff0) szuka tylko
# „%s0”, „%s_left0”, „%s_right0” i wysyła je w tej kolejności zdarzeniem 0xd8; AfWeapon::ProcessEvent (0xd8,
# 0x10023650) przyjmuje najwyżej 2 zaczepy (+0xa8 ≠ 2) — „_left1/_right1” (Typhoon) nie są używane.
# Bez węzłów (modele zastępcze) — środek pojazdu.
func mounts(n: Node3D, slot: String) -> Array:
	var out := []
	for nm in [slot + "0", slot + "_left0", slot + "_right0"]:
		var m := n.find_child(nm, true, false)
		if m is Node3D and out.size() < 2:
			out.append((m as Node3D).global_position)
	if out.is_empty():
		out.append(n.global_position)
	return out

func mount_next(uid: int, slot: String) -> Vector3:
	var a: Dictionary = game.actors[uid]
	var ms := mounts(a["node"], slot)
	var key := "mount_" + slot
	var i: int = int(a.get(key, 0)) % ms.size()
	a[key] = i + 1
	return ms[i]

# Etap 193: wystrzał gracza sieciowego (zdarzenie 0x3f) — ten sam pocisk co lokalny, bez ponownego rozesłania
func remote_spawn(kind: String, owner: int, tech: int, p: Vector3, v: Vector3) -> void:
	_remote_spawn = true
	_spawn(kind, owner, tech, p, v)
	_remote_spawn = false

var _remote_spawn := false
var _announce_owner := 0   # Etap 201: właściciel, którego pociski broni dodatkowej ogłaszamy w sieci (net_game.announce_projectile)

func _spawn(kind: String, owner: int, tech: int, p: Vector3, v: Vector3, room_id := -2) -> void:
	# Etap 197: strzały w grze sieciowej — przycisk 0xb9 / 0xba, każdy komputer odtwarza wystrzały sam (net_game.gd)
	var spec: Dictionary = WEAPONS[kind]
	tech = _ti(spec, tech)
	if bullets.size() >= MAX_BULLETS:
		_remove(0)
	var life: float = spec["life_t"][tech] if spec.has("life_t") else float(spec["life"])
	var bl := {"p": p, "v": v, "age": 0.0, "owner": owner, "dmg": float(spec["dmg"][tech]), "kind": kind, "tech": tech,
		"life": life, "accel": spec["accel"], "node": null, "target": 0, "armed": -1.0, "bounces": 0}
	if kind != "MGun":
		bl["node"] = _shell_mesh(kind)
	# Pokój pocisku przy wystrzale (Projectiles.type 0x10006ce1, 0x10007ea3, 0x100091c3, 0x1000bcd3) [kod, Etap 163]:
	# zdarzenie położenia nowego pocisku dostaje GetRoomId pokoju właściciela (+0x6c → vtable+0x68), nie pokoju punktu
	# wylotu; podpociski bomby kasetowej — pokój pocisku-rodzica (+0xd8, 0x1000877e). Port brał room_of(punkt wylotu)
	# z prostopadłościanów (OQ 22: salon AM5 → frontyard).
	if room_id != -2:
		bl["room"] = room_id
	elif OaAircraft.world_room_count() > 0 and game.actors.has(owner) and game.has_method("actor_room"):
		var ri := OaAircraft.world_room_index(game.actor_room(owner))
		if ri >= 0:
			bl["room"] = ri
	bullets.append(bl)
	if _announce_owner and owner == _announce_owner and not _remote_spawn and kind != "MGun" and game.get("dogfight") and game.dogfight.net:
		game.dogfight.net.announce_projectile(owner, kind, tech, p, v, int(bl.get("room", -1)))
	# dźwięk wystrzału i lotu (Projectiles.type: rakieta 0x1000204d/0x100020be, działko 0x10002640/0x100026ab,
	# bomba 0x10003884/0x100038f3, mina 0x10006920) [kod]
	if snd() and kind != "MGun" and not bl.get("cluster", false):
		snd().weapon(kind, p, tech)
		var travel := {"Rocket": "RocketTravel", "Cannon": "CannonTravel", "Bomb": "BombFall", "Missile": "RocketTravel"}
		if travel.has(kind) and bl["node"] != null:
			bl["snd"] = snd().weapon(travel[kind], bl["node"], tech)

# pocisk z zewnątrz (działka naziemne, stary interfejs): balistyka karabinu
func fire_bullet(owner: int, p: Vector3, dir: Vector3, speed: float, dmg: float, v := Vector3(), snd_kind := "",
		snd_tech := 0, prox_r := 0.0) -> void:
	if bullets.size() >= MAX_BULLETS:
		_remove(0)
	bullets.append({"p": p, "v": v if v != Vector3() else dir * speed, "age": 0.0, "owner": owner, "dmg": dmg,
		"kind": "MGun", "tech": 0, "life": 4.0, "accel": WEAPONS["MGun"]["accel"], "node": null, "prox_r": prox_r})
	# dźwięk z typu amunicji jednostki (Etap 96, Projectiles.type 0x10003200…: amunicja naziemna — „…ground”,
	# inna — „<broń><poziom + 1>”, np. stanowisko działa WpCannonAmmoTech3 → cannon4) [kod]; bez podanego typu
	# (stary interfejs) — karabin naziemny
	if snd():
		snd().weapon(snd_kind if snd_kind != "" else "MGunGround", p, snd_tech)

func _shell_mesh(kind: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = {"Rocket": Vector3(0.03, 0.03, 0.12), "Missile": Vector3(0.035, 0.035, 0.15), "Bomb": Vector3(0.05, 0.05, 0.1),
		"ParaMine": Vector3(0.06, 0.06, 0.06), "ABomb": Vector3(0.08, 0.08, 0.16)}.get(kind, Vector3(0.025, 0.025, 0.06))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = {"Rocket": Color(0.9, 0.9, 0.9), "Bomb": Color(0.25, 0.3, 0.2), "Cannon": Color(1.0, 0.6, 0.2),
		"Missile": Color(0.85, 0.3, 0.25), "ParaMine": Color(0.3, 0.3, 0.3), "ABomb": Color(0.9, 0.8, 0.2)}[kind]
	bm.material = mat
	mi.mesh = bm
	add_child(mi)
	return mi

func _remove(i: int) -> void:
	if bullets[i].has("snd") and snd():
		snd().stop(bullets[i]["snd"])
	var nd = bullets[i]["node"]
	if nd:
		nd.queue_free()
	bullets.remove_at(i)

func line_clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ------------------------------------------------------------------ lot, trafienia, wybuchy

var _beam_loops := {}   # uid → {eng, hit, f} — pętle dźwięku broni wyładowczych (Etap 96, 265)

# Dźwięki broni wyładowczych (Etap 265, R98) [kod Projectiles.type]: Refresh broni (Tesla 0x100117e0, działo
# 0x1000ef40) co klatkę przy włączonej wiązce (`+0x94` — stan SETBEAM, i `+0x98`) woła Start efektu (Tesla 0x10004ee0,
# działo 0x100065b0): przy pierwszym wywołaniu (flaga `+0x1ac` / `+0x200`) „eject” TeslaDischarge / ParticleDischarge
# raz (Play(0), 3…10) i pętla „engine” TeslaFire 2…8 / ParticleFire 10…15 (Play(1)); bez wiązki — Stop efektu
# (0x10004fe0 / 0x100066c0): pętla zatrzymana, flagi zerowane — także przy wyłączeniu i zniszczeniu broni
# (0x10010f8f / 0x10010fc5). Działo: aktualizacja efektu (0x10005960) co klatkę — trafiony aktor (vtable+0x94 ≠ 0) →
# pętla „impact” ParticleHit 3…10 w jego położeniu (ustawiane co klatkę), bez trafienia — Stop (0x10005f7b…).
# Wcześniej port: „eject” przy każdym wyładowaniu, pętle do 0.25 s po ostatnim wyładowaniu (dawne uproszczenie, usunięte).
func _beam_sound(uid: int, tesla: bool) -> void:
	if not snd():
		return
	var n: Node3D = game.actors[uid]["node"]
	var bl: Dictionary = _beam_loops.get(uid, {})
	if bl.is_empty():
		snd().weapon("TeslaDischarge" if tesla else "ParticleDischarge", emitter_pos(n))
		bl["eng"] = snd().weapon("TeslaFire" if tesla else "ParticleFire", n)
	if not tesla:
		var tg := _beam_target(uid)
		var tn: Node3D = game.actors[tg[0]]["node"] if not tg.is_empty() and game.actors.has(tg[0]) else null
		if tn == null:
			if bl.has("hit"):
				snd().stop(bl["hit"])
				bl.erase("hit")
		elif not bl.has("hit") or (bl["hit"] as Dictionary).is_empty():
			bl["hit"] = snd().weapon("ParticleHit", tn)
		else:
			bl["hit"]["node"] = tn     # SetPosition co klatkę (0x10005f73)
	bl["f"] = _pf
	_beam_loops[uid] = bl

func _beam_loops_step() -> void:
	for u in _beam_loops.keys():
		var bl: Dictionary = _beam_loops[u]
		# klatka bez wywołania `_beam_sound` = wiązka wyłączona → Stop efektu (kolejność wywołań w klatce dowolna)
		if _pf - int(bl.get("f", 0)) > 1 or not game.actors.has(u):
			if snd():
				for k in ["eng", "hit"]:
					if bl.has(k):
						snd().stop(bl[k])
			_beam_loops.erase(u)

var _pf := 0   # licznik klatek fizyki modułu (dźwięki wiązki)

func _physics_process(dt: float) -> void:
	_pf += 1
	_beam_loops_step()
	if game != null and "actors" in game:
		targeting_step(dt)
	var space := get_world_3d().direct_space_state
	var i := 0
	while i < bullets.size():
		var bl: Dictionary = bullets[i]
		var spec: Dictionary = WEAPONS[bl["kind"]]
		if spec.get("mine", false):
			# ParaMine liczy przyspieszenie PRZED krokiem balistycznym AfAmmo (0x1000dbe0 → 0x1000ddfe) [kod]
			var r := _mine_step(bl)
			if r == 1:
				_explode(bl, bl["p"], Vector3.UP)
				_remove(i)
				continue
		var p0: Vector3 = bl["p"]
		var v: Vector3 = bl["v"]
		var acc: Vector3 = bl["accel"]
		var p1 := p0 + v * dt + 0.5 * acc * dt * dt
		bl["v"] = v + acc * dt
		bl["age"] += dt
		# NfProjectile::ProcessEvent 0x10035c1a…0x10035c31: wiek > czas życia → vtable+0x34 [kod]. Dla pocisków
		# wybuchowych (rakieta, bomba, działko, Missile, ParaMine, ABomb) to funkcja wybuchu; MGun (0x1000b2b0) — usunięcie.
		var dead: bool = bl["age"] >= bl["life"]
		var explodes: bool = spec.get("explode", false)
		var boom := Vector3.INF
		var boom_n := Vector3.UP
		if dead and explodes:
			boom = p0
		# Etap 58: z BSP świata — jeden odcinek jak NfProjectile::DetectCollisions (AfEngine 0x10035ef0…0x100361de)
		# [kod]: PhLine trafia wielokąty pokoju, obiektów i dynamiczne BSP aktorów (SetSkin), bez własnego BSP
		# strzelającego i bez materiału 8; trafiony wielokąt z UID aktora → zderzenie z aktorem.
		# Kule promienia trafienia tylko bez archiwum gry (aktorzy bez bryły BSP) [uproszczenie trybu awaryjnego];
		# z archiwum każdy aktor ma bryłę (Etap 248: diagnostyka OA_R75 — 0 aktorów bez bryły w AM1 / AM4 / AxM5).
		var use_bsp: bool = OaAircraft.world_room_count() > 0
		if use_bsp and not bl.has("room"):
			bl["room"] = OaAircraft.world_room_index(game.room_of(p0)) if game.has_method("room_of") else -1
		use_bsp = use_bsp and int(bl.get("room", -1)) >= 0
		var hit_t := 2.0
		var hit_actor := 0
		var hit_n := Vector3.UP
		var hit_surface := -1
		var hit_nulls := ""
		if not dead and use_bsp:
			var shooter: Node3D = game.actors[bl["owner"]]["node"] if game.actors.has(bl["owner"]) else null
			var th: Dictionary = OaAircraft.trace_projectile(p0, p1, int(bl["room"]), shooter)
			if th["hit"]:
				hit_t = float(th["t"])
				hit_surface = int(th["surface"])
				bl["room"] = int(th["room"])   # pokój trafienia — pokój zdarzenia wybuchu (+0x29) [Etap 90]
				hit_nulls = game.hit_nulls(th) if game.has_method("hit_nulls") else ""
				var nn: Vector3 = th["normal"]
				hit_n = nn if nn.dot(p0 - p1) > 0.0 else -nn
				# +0xe8 pocisku = PhLine +0x40: normalna płaszczyzny węzła BSP trafionego wielokąta (Cc
				# PhLine::GetBspCollision 0x1003975b…, węzeł +0xc), normowana w NfProjectile::DetectCollisions
				# (0x100360e8…0x1003614d); zostaje do następnego trafienia BSP (woda też), zero z konstruktora
				# (0x10035aae); PhOBB / PhSphere::GetCollision jej nie zapisują [kod]. Węzeł ma normalną wielokąta
				# zwróconą do pocisku (allied_1: 5392/5411, allied_10: 8676/8795 — Etap 127) [pomiar]; przeciwne
				# wielokąty w tym samym węźle — pominięte [uproszczenie: port ma trójkąty BSP bez drzewa węzłów].
				bl["hn"] = hit_n
				if th["actor"] != null:
					hit_actor = _uid_of_node(th["actor"])
					if hit_actor == bl["owner"]:
						hit_actor = 0
			else:
				bl["room"] = int(th["room"])
		# kule: aktorzy bez bryły (z BSP) albo wszyscy (bez archiwum gry); tylko do najbliższego trafienia
		if not dead:
			var seg := p1 - p0
			for u in game.actors:
				var t: Dictionary = game.actors[u]
				if u == bl["owner"] or not t["alive"] or t["kind"] == "interactive":
					continue
				if use_bsp and t.get("bsp_body", false):
					continue
				if use_bsp:
					OaUi.r87("kula promienia: %s (%s)" % [t.get("type", "?"), t.get("kind", "?")])
				var c: Vector3 = t["node"].global_position
				var k: float = clamp((c - p0).dot(seg) / max(seg.length_squared(), 1e-9), 0.0, 1.0)
				if k >= hit_t:
					continue
				if (p0 + seg * k).distance_to(c) < _hit_radius(t):
					hit_t = k
					hit_actor = u
					hit_surface = -1
		# Trafienie zbliżeniowe amunicji z promieniem (Projectiles 0x1000b650…0x1000b8a1) [kod, Etap 113]: pole +0x8c
		# typu = r² (konstruktor 0x1000adb0: r·r; WpGroundMGunAmmo r = 0.07, reszta 0); co krok najbliższy aktor
		# w pokoju pocisku (vtable+0x68 = +0xd8), nie strzelający (+0x104), z rzutem środka (vtable+0x5c) na kierunek
		# ruchu 0 < d < |ruch| i odległością od prostej² < r².
		var pr: float = float(bl.get("prox_r", 0.0))
		if not dead and pr > 0.0:
			var mv := p1 - p0
			var ml := mv.length()
			if ml > 1e-9:
				var md := mv / ml
				var best := INF
				for u in game.actors:
					var t: Dictionary = game.actors[u]
					if u == bl["owner"] or not t["alive"] or t["kind"] == "interactive" or not is_instance_valid(t["node"]):
						continue
					if use_bsp and game.has_method("actor_room") and \
							OaAircraft.world_room_index(game.actor_room(u)) != int(bl.get("room", -1)):
						continue
					var rel: Vector3 = (t["node"] as Node3D).global_position - p0
					var d := rel.dot(md)
					if d <= 0.0 or d >= best or d * d >= ml * ml or rel.length_squared() - d * d >= pr * pr:
						continue
					best = d
					if d / ml < hit_t:
						hit_t = d / ml
						hit_actor = u
						hit_surface = -1
		if OS.has_environment("OA_SHOTLOG") and int(bl["owner"]) != int(game.get("player_uid")) and hit_t <= 1.0:
			var pu: int = int(game.get("player_uid"))
			var pc: Vector3 = game.actors[pu]["node"].global_position if game.actors.has(pu) else Vector3.ZERO
			print("[%7.2f] SHOT właściciel=%d trafiony=%d pow=%d pkt=%s gracz=%s odl=%.2f" % [game.time, int(bl["owner"]),
					hit_actor, hit_surface, str(p0 + (p1 - p0) * hit_t), str(pc), (p0 + (p1 - p0) * hit_t).distance_to(pc)])
		if hit_actor != 0 and hit_t <= 1.0:
			var hp := p0 + (p1 - p0) * hit_t
			# ActorCollision: obrażenia +0x48 typu amunicji (rakieta 0x10010760, bomba 0x10008960,
			# działko 0x10009d30) [kod]; ParaMine (0x1000d7f0) i ABomb (0x100075e0) — tylko wybuch [kod]
			# bez sprawdzania drużyny — ogień w sojuszników jest w oryginale (Etap 44: NfProjectile 0x1003609e…
			# sprawdza tylko flagi +0x86 / +0x89 / +0x49, AfVehicle 0x1001ef5b — bez drużyny) [kod]
			if game.actors[hit_actor].has("lawn"):
				game.actors[hit_actor]["lawn"].projectile_collision()   # ProjectileCollision IaLawnmower (Etap 270) [kod]
			if game.actors[hit_actor]["kind"] == "flammable":
				game._flammable_hit(hit_actor, bl["owner"])   # ProjectileCollision IaFlammable (0x100124f0) [kod]
			elif not spec.get("mine", false) and not spec.get("no_direct", false):
				game.damage(hit_actor, bl["dmg"], bl["owner"])
			if explodes:
				boom = hp
				boom_n = hit_n
			else:
				spark(hp)
			dead = true
		# Woda (materiał 15) [kod]: NfProjectile::DetectCollisions (AfEngine 0x10036270…0x100362b9) przy wielokącie
		# wody ustawia +0x108 = 1 („w wodzie”, bez zerowania), pozwala dokończyć ruch i woła obsługę zderzenia
		# (vtable+0x48); ta sprawdza materiał (np. rakieta 0x10010801) i przy +0x108 ≠ 0 bez znacznika rozprysku
		# (+0x270 rakiety) robi pierwszy rozprysk — w porcie `splashed` łączy obie flagi: FxWaterSplash,
		# a czas życia := wiek + 0.5 (rakieta 0x10010a19, działko 0x10009feb, Missile 0x1000ca09, ParaMine
		# 0x1000daaf, ABomb 0x1000789f; bomba 0x10008a47… — bez zmiany czasu życia); pocisk leci dalej i wybucha
		# na końcu życia. Kolejne trafienia wody — nic. MGun (0x1000b399): przesunięcie do punktu trafienia
		# i usunięcie [kod].
		var water_t := -1.0
		if not dead and use_bsp and hit_t <= 1.0 and hit_surface == 15:
			water_t = hit_t
		if water_t >= 0.0:
			var wp := p0 + (p1 - p0) * water_t
			if bl["kind"] == "MGun":
				spark(wp, true, true, bl["v"], 15)
				dead = true
			elif not bl.get("splashed", false):
				bl["splashed"] = true
				if snd():
					snd().ricochet(wp, true)
				# FxWaterSplash: 0xa2 = 3, Q = |v|, R = 0.1·|v| (Projectiles 0x10009e00 i in.) [kod]
				var wfx = game.get("effects")
				if wfx != null:
					wfx.water_splash(wp, (bl["v"] as Vector3).length(), 3.0, int(bl.get("room", -1)))
				else:
					_flash(wp, 0.12, 0.4, Color(0.7, 0.85, 1.0, 0.8))
				if bl["kind"] != "Bomb":
					bl["life"] = float(bl["age"]) + 0.5
		# trafienie świata: z BSP (wielokąt inny niż woda) albo z fizyki Godota (bez archiwum gry)
		var world_hit := false
		var hpos := Vector3()
		var hn := Vector3.UP
		if not dead and water_t < 0.0:
			if use_bsp:
				if hit_t <= 1.0:
					world_hit = true
					hpos = p0 + (p1 - p0) * hit_t
					hn = hit_n
			else:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p0, p1))
				if not hit.is_empty():
					world_hit = true
					hpos = Vector3(hit["position"])
					hn = Vector3(hit["normal"])
					bl["hn"] = hn   # bez archiwum gry: normalna z fizyki Godota [projekt własny]
		if world_hit:
			game.interactive_hit(hpos, int(bl["owner"]), hit_nulls, float(bl["dmg"]), bl["v"])
			# działko: odbicie (0x1000a026…0x1000a0c7) — dopóki liczba odbić +0x20c < +0x208 (poziom: 0, 0, 2, 4, 8):
			# v := −RotateByVector(v, n, π)·0.75 = (v − 2(v·n)n)·0.75 [kod]; potem wybuch.
			var nb: int = int(spec.get("bounce", [0])[mini(int(bl["tech"]), 4)]) if spec.has("bounce") else 0
			if nb > int(bl.get("bounces", 0)):
				bl["bounces"] = int(bl.get("bounces", 0)) + 1
				var vv0: Vector3 = bl["v"]
				bl["v"] = (vv0 - 2.0 * vv0.dot(hn) * hn) * 0.75
				p1 = hpos + hn * 0.002
				spark(hpos)
			else:
				if explodes:
					boom = hpos
					boom_n = hn
					bl["boom_surf"] = hit_surface
				else:
					spark(hpos, false, bl["kind"] == "MGun", bl["v"], hit_surface)
				dead = true
		if boom != Vector3.INF:
			_explode(bl, boom, boom_n)
		if dead:
			_remove(i)
			continue
		bl["p"] = p1
		if spec.get("homing", false):
			# AfAmmo::ProcessEvent: najpierw krok NfProjectile (0x10035bd0), potem naprowadzanie (zdarzenia 0x76–0x78) [kod]
			_homing_step(bl)
		if bl["node"]:
			var vv: Vector3 = _model_dir(bl, spec)
			if vv.length_squared() > 1e-8:
				var up := Vector3.UP if abs(vv.normalized().y) < 0.99 else Vector3.RIGHT
				bl["node"].global_transform = Transform3D(Basis.looking_at(-vv.normalized(), up), p1)
			else:
				bl["node"].global_position = p1
		i += 1
	var nm := 0
	for j in bullets.size():
		var bl2: Dictionary = bullets[j]
		if bl2["node"]:
			continue
		var vv2: Vector3 = _model_dir(bl2, WEAPONS.get(bl2.get("kind", ""), {}))
		if vv2.length_squared() < 1e-8:
			vv2 = Vector3.FORWARD
		var basis := Basis.looking_at(-vv2.normalized(), Vector3.UP if abs(vv2.normalized().y) < 0.99 else Vector3.RIGHT)
		mm.set_instance_transform(nm, Transform3D(basis, bl2["p"]))
		nm += 1
	mm.visible_instance_count = nm
	for k in range(fx.size() - 1, -1, -1):
		var f: Dictionary = fx[k]
		f["age"] += dt
		if not f.get("static", false):
			var s: float = f["size"] * (1.0 + f["age"] * 3.0)
			f["node"].scale = Vector3.ONE * s
		f["node"].transparency = clamp(f["age"] / f["life"], 0.0, 1.0)
		if f["age"] >= f["life"]:
			f["node"].queue_free()
			fx.remove_at(k)

# Naprowadzanie Missile — AfAmmo::ProcessEvent 0x100247fc…0x10025003 (pole +0x128 ≠ 0) [kod]:
# 1. Obecny cel (+0x124) jest ważny, gdy istnieje, nie jest pojazdem właściciela (+0x104), leży w zasięgu
#    |cel − właściciel| ≤ +0x134 = 16, w stożku (kierunek od WŁAŚCICIELA do celu)·oś lotu pocisku ≥ +0x130 = 0.95
#    i nie ma przeszkody na odcinku właściciel → cel bliżej niż 0.9 jego długości. Bez właściciela — brak naprowadzania.
# 2. W przeciwnym razie przegląd aktorów (0x10024abe…0x10024cc3): pojazdy innej drużyny (0x100262c0) niż właściciel,
#    te same warunki; wygrywa najbliższy właścicielowi.
# 3. Sterowanie (0x10024ce9…0x10025003): d = cel − pocisk w układzie osi lotu (macierz z +0x90 = prędkości), składowa
#    wzdłuż lotu zerowana, reszta znormalizowana do +0x12c = 10 → przyspieszenie +0x9c (z powrotem w świat);
#    dodatkowo + vtable+0x54 celu (prędkość pojazdu) [kod; sens dodawania prędkości do przyspieszenia — niejasny].
#    Bez celu przyspieszenie zostaje z poprzedniej klatki [kod: skok 0x1002565f bez zapisu].
func _homing_step(bl: Dictionary) -> void:
	var ow: int = bl["owner"]
	if not game.actors.has(ow) or not game.actors[ow]["alive"]:
		return
	var op: Vector3 = game.actors[ow]["node"].global_position
	var v: Vector3 = bl["v"]
	if v.length_squared() < 1e-12:
		return
	var f := v.normalized()
	var tgt: int = bl["target"]
	if tgt != 0 and (tgt == ow or not _homing_ok(tgt, op, f, HOMING_RANGE * HOMING_RANGE)):
		tgt = 0
	if tgt == 0:
		var best := HOMING_RANGE * HOMING_RANGE
		for u in game.actors:
			var t: Dictionary = game.actors[u]
			if u == ow or not t["alive"] or not is_vehicle(t) or not game.is_enemy(ow, u):
				continue
			var d2: float = (t["node"].global_position - op).length_squared()
			if d2 <= best and _homing_ok(u, op, f, best):
				best = d2
				tgt = u
	if OS.has_environment("OA_WLOG") and tgt != bl["target"]:
		print("[%7.2f] broń: Missile %s namierza %s" % [game.time, game.actors[ow].get("name", str(ow)),
			game.actors[tgt].get("name", str(tgt)) if tgt else "—"])
	bl["target"] = tgt
	if tgt == 0:
		return
	var tn: Node3D = game.actors[tgt]["node"]
	var d: Vector3 = tn.global_position - bl["p"]
	var lat := d - f * d.dot(f)
	var a := Vector3()
	if lat.length_squared() > 1e-12:
		a = lat.normalized() * 10.0
	if tn is OaAircraft:
		a += tn.get_velocity()
	bl["accel"] = a

func _homing_ok(u: int, op: Vector3, f: Vector3, max_d2: float) -> bool:
	var t: Dictionary = game.actors[u]
	if not t["alive"] or not is_vehicle(t):
		return false
	var tp: Vector3 = t["node"].global_position
	var to := tp - op
	var d2 := to.length_squared()
	if d2 > max_d2 or d2 < 1e-12:
		return false
	if f.dot(to / sqrt(d2)) < HOMING_COS:
		return false
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(op, tp))
	if not hit.is_empty() and (Vector3(hit["position"]) - op).length() < HOMING_LOS * sqrt(d2):
		return false
	return true

# ParaMine — ProcessEvent 0x1000dbe0 (zdarzenia czasu 0x76–0x78) [kod]; zwraca 1, gdy mina wybucha:
# - przyspieszenie: a = −v, potem a.y = −0.589 − 0.7·s·v.y, gdzie s = pole +0xc4 węzła „chutenull” = skala
#   spadochronu, ustawiana co klatkę (zdarzenie 5, 0x1000df73…) na 2·clamp(wiek − 1, 0.001, 2);
# - zapalnik: bez uzbrojenia (+0x194) i czas_życia − wiek ≤ 2 → uzbrojenie z chwilą = wiek; uzbrojona i
#   wiek − chwila ≥ 2 → wybuch; od wieku ≥ 2 najbliższy aktywny pojazd (dowolnej drużyny, także właściciel) w d² < R²,
#   R = 0.05·D (+0x48 = 30 → 1.5): uzbrojenie, a gdy d² < 0.5·R² — wybuch od razu.
func _mine_step(bl: Dictionary) -> int:
	var age: float = bl["age"]
	var v: Vector3 = bl["v"]
	var s := 2.0 * clampf(age - 1.0, 0.001, 2.0)
	bl["accel"] = Vector3(-v.x, -0.589 - 0.7 * s * v.y, -v.z)
	var armed: float = bl["armed"]
	if armed < 0.0 and float(bl["life"]) - age <= 2.0:
		armed = age
	if armed >= 0.0 and age - armed >= 2.0:
		return 1
	if age >= 2.0:
		var r := 0.05 * float(bl["dmg"])
		var r2 := r * r
		var best := INF
		for u in game.actors:
			var t: Dictionary = game.actors[u]
			if not t["alive"] or not is_vehicle(t):
				continue
			var d2: float = (t["node"].global_position - Vector3(bl["p"])).length_squared()
			if d2 < best and d2 < r2:
				best = d2
		if best < INF:
			if armed < 0.0:
				armed = age
			if best < 0.5 * r2:
				return 1
	bl["armed"] = armed
	return 0

func _uid_of_node(n: Object) -> int:
	for u in game.actors:
		if game.actors[u]["node"] == n:
			return u
	return 0

func _hit_radius(t: Dictionary) -> float:
	return 0.25 * t["node"].type_scale if t["node"] is OaAircraft else float(t.get("radius", 0.3))

# funkcja wybuchu pocisku (vtable+0x34): bomba — także bomby kasetowe (0x10008704…, wewnątrz 0x100085e0) [kod]
func _explode(bl: Dictionary, p: Vector3, n: Vector3) -> void:
	var spec: Dictionary = WEAPONS[bl["kind"]]
	# bomby kasetowe tylko poza wodą: warunek pokój +0xd8 ≠ 0, licznik +0x20c > 0 i +0x108 = 0 (0x100086e8…0x1000870c);
	# +0x108 = „w wodzie” (NfProjectile::IsInWater 0x10003e50) — ustawiane raz na zawsze przez DetectCollisions
	# (AfEngine 0x100362b2) przy przejściu odcinka przez wielokąt materiału 15, tuż przed obsługą zderzenia [kod, Etap 128]
	if bl["kind"] == "Bomb" and not bl.get("splashed", false):
		_cluster(bl, p, n)
	# efekt: FxUwExplosionAnim po rozprysku (+0x108), inaczej FxExplosionAnim (rakieta 0x100104f1…) [kod];
	# kierunek v zdarzenia 0xe3 = pole +0xe8 pocisku (rakieta 0x10010564, bomba 0x10008670, działko 0x10009c60,
	# Missile 0x1000c544) = normalna ostatniego trafienia BSP, bez trafienia zero [kod, Etap 127]
	var vv: Vector3 = bl.get("hn", Vector3.ZERO)
	# FxDebrisBurst: rakieta (0x100105e4) czas 2, R 0.025·D, Q 3·D; Missile (0x1000c5c4) 1, 0.05·D, D;
	# ParaMine (0x1000d671) 4, 0.05·D, D [kod]
	var dfx = game.get("effects")
	if dfx != null and DEBRIS.has(bl["kind"]):
		var dp: Array = DEBRIS[bl["kind"]]
		var dd: float = bl["dmg"]
		dfx.debris_burst(p, float(dp[1]) * dd, float(dp[2]) * dd, float(dp[0]))
	detonate(p, bl["dmg"], bl["owner"], spec.get("blast_r", 0.05), spec.get("abomb", false),
		vv.normalized() if vv.length_squared() > 1e-12 else Vector3.ZERO, bl.get("splashed", false),
		n if bl.has("boom_surf") else Vector3.ZERO, int(bl.get("boom_surf", -1)), int(bl.get("room", -1)))

const DEBRIS := {"Rocket": [2.0, 0.025, 3.0], "Missile": [1.0, 0.05, 1.0], "ParaMine": [4.0, 0.05, 1.0]}

static func is_vehicle(t: Dictionary) -> bool:
	return t["kind"] in ["air", "ground", "player"]

# Wybuch (NfEventExplosion 0xe3) [kod]. Pola zdarzenia: +0x31 → R (+0xac efektu), +0x39 → D (+0xc0), +0x35 → +0xc4.
# Każdy aktywny aktor w odległości d od środka dostaje NfEventDamage k od właściciela pocisku (oraz impuls 0x7b):
# - FxExplosionAnim (rakieta, bomba, Missile, ParaMine; R = 0.05·D): odbiór 0x100066b0, pętla 0x10006c71…:
#   k = (R² − d²)·D/R, gdy k > 0 — w środku k = R·D = 0.05·D²;
# - FxABombExplosion (ABomb; R = 0.03·D = 2.4): odbiór 0x10005260, pętla 0x100057f9…0x10005bf7:
#   k = (R² − d²)·D/R² = D·(1 − d²/R²), gdy k > 1.
# (Etap 43, pierwsza partia, przypisał pętlę 0x100057f9 do FxExplosionAnim — błąd, poprawiony w drugiej partii.)
# Pętle w kodzie nie pomijają właściciela ani sojuszników, a obsługa obrażeń w pojeździe (AfVehicle 0x1001ef5b)
# nie sprawdza drużyny — obrywają wszyscy (Etap 44) [kod]. Impuls 0x7b — _explosion_impulse.
func detonate(p: Vector3, dmg: float, owner: int, rk := 0.05, abomb := false, v := Vector3.ZERO, uw := false,
		normal := Vector3.ZERO, surface := -1, room := -1) -> void:
	var r := rk * dmg
	var r2 := r * r
	for u in game.actors.keys():
		var t: Dictionary = game.actors[u]
		# Etap 260 (R104): wrak samolotu przed Destroy też dostaje obrażenia (APPLYDAMAGE przy zdrowiu ≤ 0) [kod]
		if not (t["alive"] or t.get("wreck_pending", false)) or t["kind"] == "interactive":
			continue
		var d2: float = (t["node"].global_position - p).length_squared()
		var k: float
		if abomb:
			k = (r2 - d2) * dmg / r2
		else:
			k = (r2 - d2) * dmg / r
		if k > (1.0 if abomb else 0.0):
			game.damage(u, k, owner)
			if t["node"] is OaAircraft:
				_explosion_impulse(t["node"], p, k, abomb)
	game.interactive_hit(p, owner)
	var fxn = game.get("effects")
	if fxn != null and abomb:
		fxn.abomb(p, r, 10.0, 6.0)   # FxABombExplosion: R = 0.03·D, gęstość 6 (Projectiles 0x100074c0) [kod]
	elif fxn != null:
		fxn.explosion_anim(p, r, v, uw, normal, surface, false, room)
	else:
		_flash(p, max(0.15, r), 0.6, Color(1, 0.55, 0.15, 0.9))
	if snd():
		snd().explosion(p, r, abomb)

# Impuls wybuchu FxExplosionAnim (0x10006d0f…0x10006fb8) [kod]: d = środek OBB pojazdu − środek wybuchu;
# zdarzenie: wektor = d̂·k·50 (0x10010558), punkt = współrzędne d w osiach OBB, składowa ≥ ⅔·półwymiar → +półwymiar,
# ≤ −⅔·półwymiar → −półwymiar. Pojazd (AfVehicle 0x1001ecbf): ApplyImpulse(0.1·wektor, punkt, 0) — punkt użyty
# wprost jako ramię r w układzie świata, choć liczony w osiach OBB [kod; tak jest w oryginale]. Impuls nie zależy
# od drużyny (osobne zdarzenie).
# FxABombExplosion (0x100058a5…0x10005b85, Etap 45): ten sam punkt, wektor = d̂·k·(6·1000·hx·hy·hz / GetMass)·10
# (0x10010574, 0x10010674, 0x10010410; GetMass = AfVehicle vtable+0x58 = +0x3fc = m; półwymiary z GetBody +0x340),
# więc J = 0.1·wektor = d̂·k·6000·hx·hy·hz/m [kod].
func _explosion_impulse(n: OaAircraft, p: Vector3, k: float, abomb := false) -> void:
	var d: Vector3 = n.global_position - p
	var b := n.global_transform.basis.orthonormalized()
	var h: Vector3 = n.get_box_half()
	var loc := Vector3(b.x.dot(d), b.y.dot(d), b.z.dot(d))
	var r := Vector3()
	for a in 3:
		var hv: float = h[a]
		r[a] = hv if loc[a] >= hv * (2.0 / 3.0) else (-hv if loc[a] <= -hv * (2.0 / 3.0) else loc[a])
	var dir := d.normalized() if d.length_squared() > 1e-12 else Vector3()
	var s := 50.0
	if abomb:
		s = 6000.0 * h.x * h.y * h.z / max(float(n.mass), 1e-6) * 10.0
	n.apply_impulse(dir * k * s * 0.1, r)

# Bomby kasetowe (0x10008704…0x100088f2) [kod]: po uderzeniu bomby poziomu ≥ 2 powstaje 1/2/4 bomb poziomu 0;
# prędkość = (−v + losowe (±5, 0, ±5) w poziomie), znormalizowana do 5. Losowość: rand() jak w oryginale (nie odtworzona).
func _cluster(bl: Dictionary, p: Vector3, n: Vector3) -> void:
	var cnt: int = WEAPONS["Bomb"]["cluster"][int(bl["tech"])]
	var v: Vector3 = bl["v"]
	for c in cnt:
		var d := Vector3(-v.x + (0.5 - OaRand.randf()) * 10.0, -v.y, -v.z + (0.5 - OaRand.randf()) * 10.0)
		if d.length_squared() < 1e-6:
			d = Vector3.UP
		_spawn("Bomb", bl["owner"], 0, p + n * 0.05, d.normalized() * 5.0, int(bl.get("room", -1)))

func _flash(p: Vector3, size: float, life: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	sm.material = mat
	mi.mesh = sm
	add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * size
	fx.append({"node": mi, "age": 0.0, "life": life, "size": size})

# błysk trafienia; ricochet = true tylko dla pocisku karabinu trafiającego świat (FxRicochet — Projectiles
# 0x1000b44c; trafienie aktora i odbicia działka go nie tworzą) [kod]; los dźwięku w OaSound.ricochet
func spark(p: Vector3, water := false, ricochet := false, dir := Vector3.ZERO, surface := 0) -> void:
	# FxRicochet: rozmiar 1, życie 0.2, kierunek pocisku, powierzchnia trafienia (Projectiles 0x1000b486…) [kod]
	var fxn = game.get("effects")
	if ricochet and fxn != null:
		fxn.ricochet(p, dir, surface, 1.0, 0.2)
	else:
		_flash(p, 0.05, 0.15, Color(1, 0.9, 0.5, 0.9))
	if snd() and ricochet:
		snd().ricochet(p, water)

# FxMultiExplosion — tylko dla CreateFX z innym typem niż FxExplosionAnim / FxExplosion / FxFire (Etap 259: śmierć
# pojazdu to FxExplosionAnim R = 2 — mission_game._vehicle_death_fx, R103 ✅). Bez R — R = 0.4 [uproszczenie].
func explosion(p: Vector3, r := -1.0, life := 3.0) -> void:
	var fxn = game.get("effects")
	if fxn != null:
		fxn.multi_explosion(p, r if r > 0.0 else 0.4, life)
	else:
		_flash(p, 0.4, 0.8, Color(1, 0.5, 0.1, 0.9))
	# FxMultiExplosion (AfFX 0x1000a6c8): Xplo1, promienie 20…200, wysokość 0.6 + rand [kod]
	if snd():
		snd().play3d("Sound\\Ingame\\Effects\\Xplo1", p, 20.0, 200.0, 1.0, 0.6 + OaRand.randf())

# Obrażenia obszarowe FxMultiExplosion (0x1000a73a…, próg 1) i FxExplosion (0x10003668…, próg 0) [kod]:
# k = (R² − d²)·D/R², gdy k > próg — NfEventDamage k i impuls jak w FxExplosionAnim (wektor d̂·k·50).
# Właściciel: pole +0x7c efektu ustawia tylko zdarzenie 0x88 (AfFX ProcessEvent 0x100016e6…0x100016ec); AfEngine go nie
# wysyła (przy śmierci pojazdu 0x1001f09c tylko 0xe3), wysyłają je AirCraft.type (0x1000234d / 0x100024c4 / 0x10002675)
# i Projectiles.type — dla wybuchu pojazdu właściciel 0 [kod, Etap 257].
func blast(p: Vector3, r: float, dmg: float, owner: int, threshold: float) -> void:
	var r2 := r * r
	if r2 <= 0.0:
		return
	for u in game.actors.keys():
		var t: Dictionary = game.actors[u]
		# Etap 260 (R104): wrak samolotu przed Destroy też dostaje obrażenia (APPLYDAMAGE przy zdrowiu ≤ 0) [kod]
		if not (t["alive"] or t.get("wreck_pending", false)) or t["kind"] == "interactive":
			continue
		var d2: float = (t["node"].global_position - p).length_squared()
		var k := (r2 - d2) * dmg / r2
		if k > threshold:
			game.damage(u, k, owner)
			if t["node"] is OaAircraft:
				_explosion_impulse(t["node"], p, k, false)

# Kierunek modelu pocisku (AfAmmo::ProcessEvent 0x10025189…0x10025293) [kod, Etap 122]: przy +0x120 = 1 (domyślnie,
# konstruktor AfAmmo 0x100246eb) oś z węzła = kierunek prędkości; inaczej d = z + (v̂ − z)·k (z = obecna oś z węzła,
# +0x70), potem CcAxisRot::FromDirection(d). k = 0.2 mają bomba (0x100084e1), ABomb (0x100073e3) i ParaMine
# (0x1000d393) — model obraca się za prędkością z opóźnieniem. Krok przy każdym zdarzeniu czasu pocisku.
func _model_dir(bl: Dictionary, spec: Dictionary) -> Vector3:
	var v: Vector3 = bl["v"]
	var k := float(spec.get("turn", 1.0))
	if k == 1.0 or v.length_squared() < 1e-12:
		return v
	var z: Vector3 = bl.get("mdir", v.normalized())
	z = z + (v.normalized() - z) * k
	bl["mdir"] = z
	return z
