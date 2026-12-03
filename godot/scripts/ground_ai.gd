# OpenAirfix — AI i działo jednostek naziemnych (docs/GROUND_UNITS.md).
#
# Odtwarza: AfAI::Refresh (myślenie co 0.07 s), wybór celu z GroundUnit.type (0x10009750),
# celowniczego AfCannonAI (0x10036cf0), działo AfCannon (0x10021770), patrol i jazdę do punktu
# (0x10009f30); jazda — bryła z fizyką kół GroundUnit.type 0x10001f30 (ground_body.gd, Etap 59), AI daje tylko
# gaz i skręt w procentach kontrolek, jak AIControls::SetValue.
extends RefCounted
const GroundBody := preload("res://scripts/ground_body.gd")   # fizyka kół (Etap 59)
var body = null

const THINK := 0.07                 # AfAI+0x340 dla czołgu [kod]
const SCAN_PER_THINK := 6           # aktorów na myślenie [kod]
const SCAN_RANGE2 := 256.0          # 16² [kod]
const SQUAD_PREF := 0.04            # mnożnik wyniku dla eskadry z AISetTargetSquad [kod]
const FIRE_THRESHOLD := 0.98        # cos(lufa, cel) [kod]
const SHELL_SPEED := 10.0           # prędkość wylotu × 10 [kod]
const SHELL_SPREAD := 1.0           # rozrzut ±0.5 na oś (SetVibrations 1.0) [kod]
const AI_THROTTLE := 1.0           # gaz AI: SetValue(0, 100) = 100% zakresu ±255 → 1.0 [kod]
# zakres kontrolek celowniczego: AfCannonAI (konstruktor 0x10036a52…0x10036a8a) ustawia SetRange(1, −3, 3) i
# SetRange(3, −3, 3), więc GetRelative (0x10037100) daje 0.03·procent → ±3 rad/s przed obcięciem do prędkości działa [kod].
# Do Etapu 33 było tu 90 i 32 (zgadnięte) — przy myśleniu co 0.07 s wieża przeskakiwała cel o ±5° (cykl graniczny).
const CTRL_TURN_RANGE := 3.0
const CTRL_PITCH_RANGE := 3.0

# parametry klas [kod]: odstęp działa, prędkość obrotu, zakres lufy (ujemne = w górę), obrażenia amunicji
const CLASSES := {
	# dźwięk strzału — typ amunicji (Projectiles.type: konstruktor dźwięku 0x10003200 / działka 0x10002278…):
	# „…ground” tylko dla amunicji naziemnej (flaga +0x1c), inaczej „<broń><poziom + 1>” [kod, Etap 96]
	"tank": {"interval": 2.0, "turn": 2.0, "pitch_min": -0.62831855, "damage": 9.0, "drives": true,
		"snd": "CannonGround", "snd_tech": 0},   # WpGroundCannonAmmo
	"emplacement": {"interval": 0.5, "turn": 3.0, "pitch_min": -1.5707964, "damage": 15.0, "drives": false,
		"snd": "Cannon", "snd_tech": 3},   # WpCannonAmmoTech3 → cannon4
	# Etap 53: działko przeciwlotnicze (konstruktor typu 0x100090f0) ma AI czołgu (CreateAI, vtable+0x138 =
	# 0x100090c0 → 0x10009400) i własne działo: AfCannon(WpGroundMGunAmmo, odstęp 0.2 s, obrót 12 rad/s),
	# Restrict(−1.4137, 0, −2π, 2π), SetVibrations(1.0) (0x10009020…0x100090ad) [kod]
	"aa": {"interval": 0.2, "turn": 12.0, "pitch_min": -1.4137167, "damage": 3.0, "drives": true,
		"snd": "MGunGround", "snd_tech": 0, "prox_r": 0.07},   # WpGroundMGunAmmo (r = 0.07, Projectiles 0x100010cd)
	# pojazd zwykły (0x10001570): AI 0x10004010 bez działa; Think 0x10004180 = postrzeganie (wachlarz 32 promieni)
	# i jazda 0x10004770 z tymi samymi stałymi co czołg (gaz 100/50/80, trasa, AfAIrouter) [kod; zgodność
	# z jazdą czołgu — te same stałe odczytane w obu funkcjach]. Wstecz gaz −80 (czołg −100) — u nas bez jazdy wstecz.
	"vehicle": {"interval": 0.0, "turn": 0.0, "pitch_min": 0.0, "damage": 0.0, "drives": true, "unarmed": true},
	# Etap 251: reflektor GuSearchlight (GroundUnit.type 0x10008480 / 0x10008530 / 0x10008950) — AfCannon bez amunicji,
	# odstęp 1.0, obrót 2 rad/s, Restrict(−2.8274, −0.6283, −2π, 2π) (0x100088fb…0x1000893a) [kod]; bez AI
	"searchlight": {"interval": 0.0, "turn": 2.0, "pitch_min": -2.8274334, "pitch_max": -0.62831855, "damage": 0.0,
		"drives": false, "unarmed": true},
}

var game
var uid := 0
var cls := {}
var kind := "tank"
var root: Node3D
var tower: Node3D
var cannon: Node3D
var muzzles: Array[Node3D] = []
var rest := {}            # węzeł → Transform3D spoczynkowy (lokalnie względem modelu)
var tower_pivot := Vector3()
var cannon_pivot := Vector3()

var yaw := 0.0            # obrót wieży względem kadłuba
var pitch := 0.0          # pochylenie lufy (ujemne = w górę)
var turn_rate := 0.0
var pitch_rate := 0.0
var think_acc := 0.0
var ai_cooldown := 0.0
var cannon_cooldown := 0.0
var fire_flag := false
var target := 0
var scan_index := 0
var scan_best := 0
var scan_best_score := 0.0
var route: Array[Vector3] = []
var route_i := 0
var route_loop := false
var route_blocked := 0.0
var dbg_goal = null
var fall_v := 0.0
var goto_pos = null        # Vector3 albo null (AISetTargetPos)
# postrzeganie przeszkód (0x10009750…0x10009c8c) [kod, Etap 59]
const FAN_WEIGHTS := [3.0, 5.0, 7.0, 8.0, 9.0, -9.0, -8.0, -7.0, -5.0, -3.0, -3.0]   # 0x10011334
var slots: Array = []      # 32 punkty trafień względem pojazdu (+0x5e4), Vector3.ZERO = brak
var ray_i := 0             # +0x434
var bins: Array = []       # 11 przegródek (+0x438…+0x460): najbliższa przeszkoda do przodu, 0 = brak
var last_pos := Vector3()  # +0x76c
var reverse_t := 0.0       # +0x780
var reverse_flag := false  # +0x770 AI pojazdu zwykłego
var last_steer := 0.0      # ostatnia wartość kontrolki 3 (procent)
# reflektor (Etap 251)
var beam: Node3D = null    # węzeł „beam” (+0x538)
var sl_t_ms := 0           # +0x540: czas w ms, start z rand() [kod]
var sl_acc_ms := 0         # +0x548: licznik okresu 125 ms [kod]
var sl_diag_t := 0.0
var sl_turn := 0.0         # obrót działa w grze (AfCannon +0x68); w porcie yaw = −obrót (odbicie osi z)

static func classify(type: String) -> String:
	match type:
		"GuTiger", "GuChurchill", "GuShermanMkI": return "tank"
		"GuGunEmplacement": return "emplacement"
		"GuM20AA", "GuSWS43": return "aa"
		"GuTractor88mm", "GuRefuellingset1", "GuRefuellingset2", "GuAmbulance", "GuBoforsTractor", "GuFireTender", \
		"GuKubelWagen", "GuWillysJeep", "GuAirConTower", "GuRadartower", "IaSteamEngine": return "vehicle"
		"GuSearchlight": return "searchlight"   # bez AI (CreateAI 0x10008da0), własny krok 0x10008950 [kod]
	# GuPanzerwerfer, GuCoastDefFort: CreateAI (vtable+0x138) nie tworzy AI (0x100052b0, 0x10008db0) [kod]
	return ""

func setup(g, actor_uid: int, type: String, node: Node3D, model: Node3D) -> void:
	game = g
	uid = actor_uid
	kind = classify(type)
	cls = CLASSES[kind]
	root = node
	tower = model.find_child("tower0", true, false)
	cannon = model.find_child("cannon0", true, false)
	for c in model.find_children("muzzle0*", "", true, false):
		muzzles.append(c)
	for n in [tower, cannon] + muzzles:
		if n:
			rest[n] = n.transform
	attach_parts(tower, cannon, muzzles, model)
	if tower:
		tower_pivot = tower.transform.origin
	if cannon:
		cannon_pivot = cannon.transform.origin
	# AfCannon::Restrict (AfEngine 0x10021ce0) ustawia pochylenie i obrót na środek zakresu [kod, pomiar Etapu 251];
	# Restrict w GroundUnit.type: czołg (−0.6283, 0) 0x10008ed0, działko plot. (−1.4137, 0) 0x100090a0, stanowisko
	# (−π/2, 0) 0x100066bb, obrót ±2π (środek 0). Do Etapu 251 port startował z pochyleniem 0 (Etap 252).
	pitch = (float(cls["pitch_min"]) + float(cls.get("pitch_max", 0.0))) * 0.5
	if kind == "searchlight":
		# 0x10008530: instancje modelu obrócone o π wokół osi pionowej względem węzła pojazdu (+0x110) [kod]
		model.transform = Transform3D(Basis(Vector3.UP, PI), Vector3()) * model.transform
		beam = model.find_child("beam", true, false) as Node3D
		# Restrict ustawia pochylenie i obrót na środek zakresu (0x10021ce0…: (min + max)·0.5) [kod]; w AlliedMission7
		# pochylenie przed aktywacją −1.72788 [pomiar Wine, Etap 251]
		pitch = (float(cls["pitch_min"]) + float(cls["pitch_max"])) * 0.5
		sl_turn = 0.0
		sl_t_ms = OaRand.rand()
		_apply_pose()
	_set_aggression(game.actors[uid]["aggression"])
	if cls["drives"]:
		body = GroundBody.new()
		body.setup(game, uid, root, model)
	slots.resize(32)
	slots.fill(Vector3.ZERO)
	bins.resize(11)
	bins.fill(0.0)
	last_pos = root.global_position

# Etap 251: konwersja modelu jest płaska (ccf2gltf: wszystkie węzły dziećmi korzenia, rodzic CCF w extras.ccf_parent),
# a AfCannon obraca węzły tower0 / cannon0 (CcAxisRot +0xd0, AfEngine 0x10021c80) razem z ich poddrzewem CCF [kod].
# Do Etapu 250 port obracał same węzły CcNull — siatki wieży, lufy i reflektora stały w miejscu. Siatki z rodzicem
# tower0 / cannon0 (także pośrednio) są przepinane pod ten węzeł z zachowaniem położenia w świecie.
# Wspólne z water_unit.gd (Etap 252): po przepięciu części cannon0 → pod tower0, wyloty → pod cannon0.
static func attach_parts(tower: Node3D, cannon: Node3D, muzzles: Array, model: Node3D) -> void:
	_attach_parts_to(tower, cannon, muzzles, model)
	if tower and cannon and cannon.get_parent() == tower.get_parent():
		cannon.reparent(tower, true)   # cannon w CCF jest dzieckiem tower [kod: rodzic z extras.ccf_parent]
	for m in muzzles:
		if cannon and m.get_parent() != cannon:
			m.reparent(cannon, true)

static func _attach_parts_to(tower: Node3D, cannon: Node3D, muzzles: Array, model: Node3D) -> void:
	var holder_root: Node = tower.get_parent() if tower else (cannon.get_parent() if cannon else model)
	var by_name := {}
	for c in holder_root.get_children():
		by_name[String(c.name)] = c
	for c in holder_root.get_children():
		if not (c is Node3D) or c == tower or c == cannon or c in muzzles:
			continue
		var p := _ccf_parent(c)
		var hops := 0
		var holder: Node3D = null
		while p != "" and hops < 16:
			if tower and p == String(tower.name):
				holder = tower
				break
			if cannon and p == String(cannon.name):
				holder = cannon
				break
			var pn = by_name.get(p)
			p = _ccf_parent(pn) if pn else ""
			hops += 1
		if holder:
			(c as Node3D).reparent(holder, true)

static func _ccf_parent(n: Node) -> String:
	if n == null or not n.has_meta("extras"):
		return ""
	var ex = n.get_meta("extras")
	return String(ex.get("ccf_parent", "")) if ex is Dictionary else ""

func _aggr() -> float:
	return min(float(game.actors[uid]["aggression"]) * 0.01, 1.0)

func _fire_interval_ai() -> float:
	return (1.0 - _aggr()) * 3.0 + (0.05 if kind in ["tank", "aa"] else 0.3)

func _fire_range() -> float:
	var a := float(game.actors[uid]["aggression"]) * 0.01
	return (a + 1.0) * 8.0 if kind in ["tank", "aa"] else a * 16.0 + 8.0

func _set_aggression(_v) -> void:
	# SetFireInterval losuje pierwszy odstęp z [0, odstęp] [kod]
	ai_cooldown = OaRand.randf() * _fire_interval_ai()

# ------------------------------------------------------------------ pętla

func update(delta: float) -> void:
	var a: Dictionary = game.actors[uid]
	if not a["alive"]:
		return
	if kind == "searchlight":
		_searchlight(delta)
		return
	if a["ai"] and not cls.get("unarmed", false):
		think_acc += delta
		if think_acc >= THINK:
			_think(think_acc)
			think_acc = 0.0
	else:
		turn_rate = 0.0
		pitch_rate = 0.0
		fire_flag = false
	_cannon_refresh(delta)
	if body:
		if a["ai"]:
			if cls.get("unarmed", false):   # pojazd zwykły: Think 0x10004180 = postrzeganie + jazda [kod]
				think_acc += delta
				if think_acc >= THINK:
					think_acc = 0.0
					_perceive()
			_drive(delta)
		else:
			body.set_controls(0.0, 0.0)
		body.update(delta)

func _think(dt: float) -> void:
	if body:
		_perceive()
	var a: Dictionary = game.actors[uid]
	ai_cooldown -= dt
	# tryb 1: cel wskazany przez skrypt (AISetTargetActor); inaczej skan otoczenia
	if a["target"] and game.actors.has(a["target"]) and game.actors[a["target"]]["alive"]:
		target = a["target"]
	else:
		_scan()
	fire_flag = false
	turn_rate = 0.0
	pitch_rate = 0.0
	if target == 0 or not game.actors.has(target) or not game.actors[target]["alive"]:
		target = 0
		return
	var tp: Vector3 = game.actors[target]["node"].global_position   # środek bryły celu, bez wyprzedzenia [kod]
	var cp := _cannon_world_pos()
	var to := tp - cp
	var dist2 := to.length_squared()
	if dist2 > _fire_range() * _fire_range():
		target = 0   # TargetOutOfRange → cel porzucony [kod]
		return
	var dir := to.normalized()
	var aim := _aim_dir()
	var right := _aim_right()
	# AfCannonAI: sterowanie proporcjonalne; GetRelative dzieli przez zakres kontroli (±90 obrót, ±32 pochylenie),
	# AfCannon::SetTurn/SetPitch obcina do prędkości obrotu działa [kod]
	# SetValue obcina do ±100 %, GetRelative mapuje na zakres, SetTurn/SetPitch obcina do prędkości działa —
	# w praktyce obrót z pełną prędkością aż do małego błędu [kod]
	turn_rate = clamp(clamp(right.dot(dir) * 140.0, -100.0, 100.0) / 100.0 * CTRL_TURN_RANGE, -cls["turn"], cls["turn"])
	pitch_rate = clamp(clamp(-(dir.y - aim.y) * 0.5 * 140.0, -100.0, 100.0) / 100.0 * CTRL_PITCH_RANGE, -cls["turn"], cls["turn"])
	if ai_cooldown <= 0.0 and aim.dot(dir) > FIRE_THRESHOLD:
		fire_flag = true
		ai_cooldown = _fire_interval_ai()

func _scan() -> void:
	# Skan po 6 aktorów na myślenie, wynik = odległość², próg (8a + 4)² [kod]
	var a: Dictionary = game.actors[uid]
	var ids: Array = game.actors.keys()
	if ids.is_empty():
		return
	var p: Vector3 = root.global_position
	for k in SCAN_PER_THINK:
		if scan_index >= ids.size():
			# koniec obiegu: najlepszy kandydat zostaje celem
			if scan_best:
				target = scan_best
			scan_best = 0
			var r := _aggr() * 8.0 + 4.0
			scan_best_score = r * r
			scan_index = 0
		var u: int = ids[scan_index]
		scan_index += 1
		var b: Dictionary = game.actors[u]
		if u == uid or not b["alive"] or b["kind"] in ["interactive", "breakable", "flammable"] or b["team"] == a["team"]:
			continue
		var q: Vector3 = b["node"].global_position
		var d2 := p.distance_squared_to(q)
		if d2 > SCAN_RANGE2:
			continue
		if not _los(p + Vector3(0, 0.1, 0), q + Vector3(0, 0.1, 0)):
			continue
		var score := d2 * (SQUAD_PREF if b["squad"] == a.get("target_squad", -1) else 1.0)
		if score < scan_best_score:
			scan_best_score = score
			scan_best = u

# ------------------------------------------------------------------ reflektor (Etap 251)

# GuSearchlight, krok 0x10008950 [kod; GROUND_UNITS.md „Etap 251”]. Najpierw krok pojazdu (0x10001a40 — AfCannon::Refresh:
# obrót / pochylenie += dt·prędkość, obcięte do Restrict), potem nowe prędkości. Wiersze macierzy działa (GetMatrix =
# macierz świata węzła cannon0) w układzie Godota: X = B.x, Z = −B.z (odbicie z); promień świeci wzdłuż −Z [pomiar Wine].
func _searchlight(dt: float) -> void:
	# SetRotY (AfEngine 0x10021de0): kąt zawijany do [−π, π], potem obcięty do Restrict (±2π — bez skutku) [kod]
	sl_turn = wrapf(sl_turn + turn_rate * dt, -PI, PI)
	pitch = clampf(pitch + pitch_rate * dt, float(cls["pitch_min"]), float(cls["pitch_max"]))
	yaw = -sl_turn
	_apply_pose()
	# pokój z flagą +0x4c (światło włączone): promień Unhide i praca, inaczej Hide i nic więcej (prędkości działa zostają)
	var room: String = game.actor_room(uid)
	var lit: bool = game.is_room_lit(room)
	if beam:
		beam.visible = lit
	sl_diag_t += dt
	if OS.has_environment("OA_SL_DIAG") and sl_diag_t >= 1.0:   # diagnostyka reflektora (Etap 251)
		sl_diag_t = 0.0
		var bd := (beam.global_transform.basis.z.normalized() if beam else Vector3.ZERO)
		var near := ""
		for u in game.actors:
			var b: Dictionary = game.actors[u]
			if u != uid and b["alive"] and b["kind"] in ["air", "ground"]:
				var tp: Vector3 = b["node"].global_position
				if tp.distance_to(root.global_position) < 15.0:
					near += " %s[t%d](%s, d=%.1f, p=%.1f)" % [b["name"], int(b["team"]), game.actor_room(u), tp.distance_to(root.global_position),
						(root.global_position - tp).dot(-cannon.global_transform.basis.z.normalized())]
		game._log("reflektor %d[t%d]: pokój %s światło %s pochylenie %.3f obrót %.3f prędkości %.3f / %.3f cel %d promień %s wrogowie%s" % [
			uid, int(game.actors[uid]["team"]), room, lit, pitch, sl_turn, pitch_rate, turn_rate, target, bd, near])
	if not lit:
		return
	var ms := int(dt * 1000.0)   # ftol(dt·1000) [kod]
	sl_t_ms += ms
	sl_acc_ms += ms
	if cannon == null:
		return
	var B := cannon.global_transform.basis.orthonormalized()
	var zr := -B.z
	var xr := B.x
	var me: Vector3 = root.global_position
	if sl_acc_ms >= 125 and target == 0:
		sl_acc_ms = 0
		pitch_rate = clampf(sin(float(sl_t_ms) * 0.00054) * 0.5, -float(cls["turn"]), float(cls["turn"]))
		turn_rate = clampf(cos(float(sl_t_ms) * 0.000031) * 0.41, -float(cls["turn"]), float(cls["turn"]))
		var a: Dictionary = game.actors[uid]
		for u in game.actors:
			var b: Dictionary = game.actors[u]
			if u == uid or not b["alive"] or not (b["kind"] in ["air", "ground"]) or int(b["team"]) == int(a["team"]):
				continue
			if game.actor_room(u) != room:
				continue
			var tp: Vector3 = b["node"].global_position
			var p := (me - tp).dot(zr)
			if p <= 0.0 or p >= 9.8:
				continue
			var r := 50.0 * (0.0525 + 0.0803571 * p)
			if (tp - me).length_squared() - p * p < r * r:
				target = u   # +0x53c [kod]
				break
	if target == 0:
		return
	if not game.actors.has(target) or not game.actors[target]["alive"]:
		target = 0
		return
	var d: Vector3 = game.actors[target]["node"].global_position - me
	var d2 := d.length_squared()
	if d2 >= 96.04:   # 9.8² [kod]
		target = 0
		return
	var n := d if is_equal_approx(d2, 1.0) else d / sqrt(d2)
	pitch_rate = clampf(4.0 * (zr.y + n.y), -float(cls["turn"]), float(cls["turn"]))
	turn_rate = clampf(4.0 * xr.dot(n), -float(cls["turn"]), float(cls["turn"]))

# ------------------------------------------------------------------ działo

func _cannon_refresh(dt: float) -> void:
	cannon_cooldown -= dt
	if fire_flag and cannon_cooldown <= 0.0:
		cannon_cooldown = cls["interval"]
		_fire()
	fire_flag = false
	yaw = wrapf(yaw + turn_rate * dt, -PI, PI)
	pitch = clamp(pitch + pitch_rate * dt, cls["pitch_min"], 0.0)
	_apply_pose()

# Etap 251 [kod + pomiar Wine]: AfCannon::UpdateCcObjects (AfEngine 0x10021c80) ustawia węzłom CcAxisRot — cannon0
# (pochylenie, 0, 0), tower0 (0, obrót, 0) — i SetAxisRotation, więc obrót spoczynkowy węzłów z CCF znika, a dzieci
# zachowują macierze względem rodzica z wczytania (w AlliedMission7 macierz świata „beam” = macierz cannon0 [pomiar]).
# Port: cannon0 pod tower0, części pod swoim węzłem (_attach_parts), węzły z samym obrotem działa i położeniem
# spoczynkowym; wcześniej obroty składane z obrotem spoczynkowym w układzie modelu (różnica tylko dla wież z obrotem
# w CCF: GuGunEmplacement 90°, GuSearchlight 180°).
func _apply_pose() -> void:
	if tower:
		tower.transform = Transform3D(Basis(Vector3.UP, yaw), tower_pivot)
	if cannon:
		if tower and cannon.get_parent() == tower:
			cannon.transform = Transform3D(Basis(Vector3.RIGHT, pitch), cannon_pivot)
		else:
			cannon.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), cannon_pivot)

func _aim_dir() -> Vector3:
	# lufa w spoczynku wzdłuż +Z modelu
	var local := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, 1)
	return (root.global_transform.basis * local).normalized()

func _aim_right() -> Vector3:
	# oś, wzdłuż której dodatni obrót wieży przesuwa lufę (lewe skrzydło = +X w układzie modelu)
	var local := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	return (root.global_transform.basis * local).normalized()

func _cannon_world_pos() -> Vector3:
	return cannon.global_position if cannon else root.global_transform * Vector3(0, 0.1, 0)

func _fire() -> void:
	var dir := _aim_dir()
	var origin := _cannon_world_pos() + dir * 0.15
	if muzzles.size() > 0:
		origin = muzzles[0].global_position
	var v := dir * SHELL_SPEED
	v += Vector3(OaRand.randf() - 0.5, OaRand.randf() - 0.5, OaRand.randf() - 0.5) * SHELL_SPREAD
	game.weapons.fire_bullet(uid, origin, Vector3(), 0.0, cls["damage"], v, String(cls.get("snd", "")), int(cls.get("snd_tech", 0)),
		float(cls.get("prox_r", 0.0)))
	if OS.has_environment("OA_DMG") and target and game.actors.has(target):
		var tp: Vector3 = game.actors[target]["node"].global_position
		game._log("diag strzał %d: z %s v=%s cel %s kąt=%.1f° (wieża %.1f° lufa %.1f°)" % [uid, origin, v, tp,
			rad_to_deg(dir.angle_to(tp - origin)), rad_to_deg(yaw), rad_to_deg(pitch)])

# ------------------------------------------------------------------ jazda

func set_route_point(i: int, p: Vector3) -> void:
	while route.size() <= i:
		route.append(Vector3())
	route[i] = p

func init_route(loop: bool) -> void:
	route_loop = loop
	route_i = 0
	goto_pos = null
	if OS.has_environment("OA_ROUTE_DIR") and route.size() > 0:   # diagnostyka Etapu 59: punkt trasy przed czy za
		var f := -root.global_transform.basis.z
		var d := route[0] - root.global_position
		d.y = 0.0
		game._log("TRASA %s %s: cos(przód, pierwszy punkt) = %.2f, odległość %.1f" % [game.actors[uid]["name"], game.actors[uid]["type"], Vector3(f.x, 0, f.z).normalized().dot(d.normalized()), d.length()])

# PhLine w pokoju pojazdu (GetRoom, vtable+0x68), z portalami, obiekty statyczne i dynamiczne (+0x8c/+0x8d = 1)
# — 0x1000a1eb…0x1000a281 [kod]; bez świata BSP: promień fizyki Godota
func _los(a: Vector3, b: Vector3) -> bool:
	if OaAircraft.world_room_count() > 0 and String(game.actors[uid].get("room", "")) != "":
		var ri := OaAircraft.world_room_index(game.actors[uid]["room"])
		if ri >= 0:
			return not OaAircraft.trace_world(a, b, ri, false, true)["hit"]
	return game.weapons.line_clear(a, b)

# Postrzeganie (0x10009750) [kod]: przegródki zerowane; na postoju (|v| < 0.01 we wszystkich osiach) bez promieni;
# sloty przesuwane o ruch pojazdu od poprzedniego postrzegania; 2 promienie: i = (i + 13) mod 32, początek
# położenie + (i − 16)·w·oś X + (0, 0.02, 0), koniec + 4·przód, w = 0.125·√(hx² + hz²) (0x100095dc); trafienie
# → punkt względem pojazdu, brak → slot pusty; przegródka = trunc((X·p + 16w)/(32w)·10) dla przód·p > 0
# i |X·p| < 16w, wartość = najmniejsze przód·p.
func _perceive() -> void:
	if OS.has_environment("OA_GU_AROUND") and String(root.name) == OS.get_environment("OA_GU_AROUND") and game.time > float(OS.get_environment("OA_GU_AROUND_T")) and not has_meta("around"):
		set_meta("around", true)
		var rm: int = body._room()
		var c0: Vector3 = root.global_transform * body.center
		print("WOKÓŁ %s c=%s fwd=%s half=%s" % [root.name, str(c0), str(-root.global_transform.basis.z), str(body.half)])
		for dy in [-0.05, 0.0, 0.08]:
			var s2 := ""
			for ang in range(0, 360, 30):
				var d := Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
				var a0: Vector3 = c0 + Vector3(0, dy, 0)
				var h1: Dictionary = OaAircraft.trace_line_flags(a0, a0 + d * 1.0, rm, root, true, false, true, true)
				var h2: Dictionary = OaAircraft.trace_line_flags(a0, a0 + d * 1.0, rm, root, false, true, true, true)
				s2 += " %d:%s/%s" % [ang, ("%.2f" % h1["t"]) if h1["hit"] else "-", ("%.2f %s" % [h2["t"], str(h2["actor"])]) if h2["hit"] else "-"]
			print("WOKÓŁ dy=%.2f%s" % [dy, s2])
	bins.fill(0.0)
	var pos := root.global_position
	var v: Vector3 = body.p / body.MASS
	if absf(v.x) <= 0.01 and absf(v.y) <= 0.01 and absf(v.z) <= 0.01:
		return
	var dpos := pos - last_pos
	for k in 32:
		if slots[k] != Vector3.ZERO:
			slots[k] -= dpos
	var b := root.global_transform.basis.orthonormalized()
	var sx := b.x
	var fw := -b.z
	var w: float = 0.125 * sqrt(body.half.x * body.half.x + body.half.z * body.half.z)
	var room: int = body._room()
	for n in 2:
		ray_i = (ray_i + 13) % 32
		var a: Vector3 = pos + sx * (float(ray_i - 16) * w) + Vector3(0, 0.02, 0)
		var e: Vector3 = a + fw * 4.0
		var hit := false
		var t := 1.0
		if room >= 0:
			# PhLine 0x10009760: portale = !(+0x308), +0x35 = 1 (obiekty dynamiczne), jednostronnie, bez filtra [kod]
			var h: Dictionary = OaAircraft.trace_line_flags(a, e, room, root, true, true, true, false)
			hit = h["hit"]
			t = float(h["t"])
			if hit and OS.has_environment("OA_GU_RAYS") and String(root.name).begins_with(OS.get_environment("OA_GU_RAYS")):
				var hp: Vector3 = a + (e - a) * t
				print("[%.2f] PROMIEŃ %s i=%d t=%.2f p=(%.2f, %.2f, %.2f) n=%s pow=%s aktor=%s" % [game.time, root.name, ray_i, t, hp.x, hp.y, hp.z, str(h.get("normal")), str(h.get("surface")), str(h.get("actor"))])
		else:
			hit = not _los(a, e)
		slots[ray_i] = (a + (e - a) * t - pos) if hit else Vector3.ZERO
	for k in 32:
		var q: Vector3 = slots[k]
		if q == Vector3.ZERO:
			continue
		var lat := sx.dot(q)
		var fwd_d := fw.dot(q)
		if fwd_d <= 0.0 or absf(lat) >= 16.0 * w:
			continue
		var bi := int((lat + 16.0 * w) / (32.0 * w) * 10.0)
		if bins[bi] == 0.0 or bins[bi] > fwd_d:
			bins[bi] = fwd_d
	last_pos = pos

func _drive(delta: float) -> void:
	var goal = null
	if goto_pos != null:
		goal = goto_pos
		if Vector2(goal.x - root.global_position.x, goal.z - root.global_position.z).length() < 1.0:
			goto_pos = null   # TaskCompleted: odległość < 1.0 [kod]
			goal = null
	elif route.size() > 0:
		var p: Vector3 = route[route_i]
		var flat := Vector2(p.x - root.global_position.x, p.z - root.global_position.z)
		var blocked: bool = not _los(root.global_position + Vector3(0, 0.5, 0), Vector3(p.x, root.global_position.y + 0.5, p.z))
		route_blocked = route_blocked + delta if blocked else 0.0
		if flat.length() < 2.0 or route_blocked > 5.0:
			# następny punkt; przy zasłonięciu ponad 5 s — poprzedni [kod]
			route_i += -1 if route_blocked > 5.0 else 1
			route_blocked = 0.0
			if route_i >= route.size():
				route_i = 0 if route_loop else route.size() - 1
				if not route_loop:
					route.clear()
					body.set_controls(0.0, 0.0)
					return
			route_i = max(route_i, 0)
		goal = route[route_i] if route.size() > 0 else null
	if goal == null:
		body.set_controls(0.0, 0.0)   # bez celu jazdy gaz 0 — czołg stoi [kod]
		return
	# cel w innym pokoju: przejście z grafu pokoi (AfAIrouter::GetNextLink) — tylko w trybach 1 i 4 (+0x304,
	# 0x1000a3e5…0x1000a430), czyli przy jeździe do punktu (AISetTargetPos); patrol (tryb 3) jedzie wprost do
	# punktów trasy [kod]. Pokój jednostki śledzony przez portale (CcPosition::SetPosAndTracePortals).
	if goto_pos != null:
		var link = game.next_link(game.actor_room(uid), game.room_of(goal))
		if link != null:
			goal = link["pos"]
	dbg_goal = goal
	var b := root.global_transform.basis.orthonormalized()
	var fwd := -Vector3(b.z.x, 0, b.z.z).normalized()   # przód pojazdu = −z węzła (ground_body.gd) [kod + odbicie z, Etap 59/257]
	var left := Vector3(b.x.x, 0, b.x.z).normalized()   # oś X bryły (S w kodzie; po odbiciu osi z — lewa strona w Godot)
	var to := Vector3(goal.x - root.global_position.x, 0, goal.z - root.global_position.z)
	var d := to.normalized()
	var c := fwd.dot(d)
	var side := left.dot(d)
	# skręt i gaz w procentach kontrolek (0x10009f30) [kod]: cel z przodu (cos ≥ 0.5) → bok·220, z tyłu i dalej niż 2
	# → pełny; gaz 100, przy cos ≤ 0.4 — 50
	var steer := 0.0
	if c >= 0.5:
		steer = clamp(side * 220.0, -100.0, 100.0)
	elif to.length_squared() > 4.0:
		steer = 100.0 if side >= 0.0 else -100.0
	elif cls.get("unarmed", false) and (goal - root.global_position).length() <= 2.0:
		steer = last_steer   # pojazd zwykły: odległość 3D +0x414 ≤ 2 — skręt bez zmiany (0x10004d91 → 0x10004e22) [kod]
	var thr := 100.0 if c > 0.4 else 50.0
	# omijanie (0x1000a6d1…0x1000aa16) [kod]: w każdej grupie (przegródki 0–4 i 5–10) największe |waga/d|;
	# grupa z d > 8 — waga 0; bliższa grupa daje waga/(d + 1); gdy najbliższa przeszkoda < 2 j., skręt
	# waga/(d + 1)·30 zastępuje skręt jazdy, jeśli jest od niego większy co do modułu. Przegródka 6 bliżej niż 0.8
	# → 1 s jazdy wstecz (+0x780): gaz −100 (pojazd zwykły −80), gdy gaz ≠ 0.
	var best := [[0.0, 1.0], [0.0, 1.0]]   # [waga, d]
	for g in 2:
		for i in (range(0, 5) if g == 0 else range(5, 11)):
			var dd: float = bins[i]
			if dd == 0.0:
				continue
			var wv: float = FAN_WEIGHTS[i]
			if best[g][0] == 0.0 or absf(wv / dd) > absf(best[g][0] / best[g][1]):
				best[g] = [wv, dd]
		if best[g][1] > 8.0:
			best[g][0] = 0.0
	if cls.get("unarmed", false):
		# AI pojazdu zwykłego (klasa z konstruktorem 0x10004020, omijanie 0x10004f48…0x10005133) [kod]:
		# wsteczny −80 %, gdy flaga +0x770 (z poprzedniego myślenia); brak przeszkód → flaga 0; kandydat
		# c = waga/(d + 1) bliższej grupy; |c| < 5 → flaga 0, inaczej najbliższa d < 0.8 → 1, d > 1.2 → 0
		# (histereza); d < 2 i c ≠ 0 → skręt c·30 bez porównania z bieżącym. Liczniki +0x75c/+0x758 w tym
		# pliku nigdy nie dostają wartości > 0 — pominięte.
		if reverse_flag:
			thr = -80.0
		if best[0][0] == 0.0 and best[1][0] == 0.0:
			reverse_flag = false
		else:
			var dl2: float = absf(best[0][1])
			var dr2: float = absf(best[1][1])
			var g2 := 1 if dr2 < dl2 else 0
			var cand2: float = best[g2][0] / (best[g2][1] + 1.0)
			var dmin := minf(dl2, dr2)
			if absf(cand2) < 5.0:
				reverse_flag = false
			elif dmin < 0.8:
				reverse_flag = true
			elif dmin > 1.2:
				reverse_flag = false
			if dmin < 2.0 and cand2 != 0.0:
				steer = clamp(cand2 * 30.0, -100.0, 100.0)
		last_steer = steer
		if OS.has_environment("OA_GU_DRIVE") and String(root.name) == OS.get_environment("OA_GU_DRIVE") and absf(game.time - float(OS.get_environment("OA_GU_DRIVE_T"))) < 1.0:
			print("[%.3f] JAZDA c=%.2f bok=%.2f skręt=%.0f gaz=%.0f fl=%s góra=%s X=%s" % [game.time, c, side, steer, thr, str(reverse_flag), str(root.global_transform.basis.y), str(root.global_transform.basis.x)])
		body.set_controls(thr, steer)
		return
	if bins[6] != 0.0 and bins[6] < 0.8:
		reverse_t = 1.0
	elif reverse_t > 0.0:
		reverse_t = maxf(reverse_t - delta, 0.0)
	if best[0][0] != 0.0 or best[1][0] != 0.0:
		var dl: float = absf(best[0][1])
		var dr: float = absf(best[1][1])
		var g := 1 if dr < dl else 0
		var cand: float = (best[g][0] / (best[g][1] + 1.0) * 30.0) if minf(dl, dr) < 2.0 else 0.0
		if absf(steer) < absf(cand):
			steer = clamp(cand, -100.0, 100.0)
	if reverse_t > 0.0 and thr != 0.0:
		thr = -80.0 if cls.get("unarmed", false) else -100.0
	body.set_controls(thr, steer)
