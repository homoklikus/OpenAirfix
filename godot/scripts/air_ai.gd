# OpenAirfix — pilot AI samolotu (docs/AIR_AI.md).
#
# Odtwarza klasę pilota z AirCraft.type: myślenie co 0.1 s (0x10009650), postrzeganie co 0.5 s
# (0x100096c0: podłoga, sufit, wachlarz przeszkód, wybór celu w promieniu 8) i lot (0x1000a370:
# atak z wyprzedzeniem, serie ognia, wyrównywanie, unik, podłoga/sufit, patrol, rozbieg).
# Kontrolki oryginału (procent ±100 → gaz ±255, stery ±32) są przeliczane na wejścia OaAircraft
# jak w AIControls::GetRelative i AfVehicle::ProcessEvent.
extends RefCounted

const THINK := 0.1               # [kod]
const TICK := 0.012              # krok pojazdu AfVehicle (12 ms) — rytm AfAI::Refresh [kod, Etap 215]
const PERCEIVE_EVERY := 5        # co 5 myśleń [kod]
const SCAN_RANGE2 := 64.0        # 8² [kod]
const ATTACK_ACTIVE := 30.0      # zadanie ataku ze skanu jako bieżące: 30 000 ms (dane +0x2c → +0x28, 0x1000a05c;
								# AfAItask::Refresh 0x10037360 z flagą „bieżące” z 0x1003773d) [kod + pomiar Etapu 216: 30.0 s];
								# 10 000 ms (0x1000a06e) to czas życia zadania czekającego w kolejce [kod]
const FIRE_RANGE2 := 256.0       # 16² [kod]
const FIRE_COS := 0.96           # [kod]
const FLOOR_RAY := 4.0           # [kod]
const CEIL_RAY := 2.0            # [kod]
const FLOOR_LIMIT := 0.8         # +0x44c [kod]
const FAN_LEN := 8.0             # [kod]
const IGNORE_BEYOND := 12.0      # „Don't care about things too far ahead” [kod]
const BIN_W_LEFT := [3.0, 5.0, 7.0, 8.0, 9.0]          # [kod]
const BIN_W_RIGHT := [-9.0, -8.0, -7.0, -5.0, -3.0, -3.0]  # [kod]
const STEER := 0.043             # wartość kontrolki → pole pojazdu [kod]

var game
var uid := 0
var ac: OaAircraft
var think_acc := 0.0
var last_sim := -1.0            # czas kroków pojazdu przy poprzednim update (Etap 215)
var thinks := 0
var floor_t := 1.0
var ceil_t := 1.0
var bins: Array = []            # 11 przegródek: najbliższa przeszkoda (0 = brak)
var fan_pts: Array = []         # +0x600: 32 zapamiętane trafienia promieni wachlarza (względem samolotu; ZERO = brak)
var fan_idx := 0                # +0x450
var fan_prev := Vector3()       # +0x794: pozycja przy poprzednim postrzeganiu
var floor_cnt := 0              # +0x7cc
var ceil_cnt := 0               # +0x7c8
var scan_target := 0
var scan_uid := 0              # +0x424: uid kursora listy aktorów silnika (0 → koniec listy)
var scan_best := 0              # +0x42c
var scan_best_d := 0.0          # +0x428
# Etap 219: zadanie ataku ze skanu jak AfAItaskScheduler (AfEngine 0x10037710 / AfAItask::Refresh 0x10037360) —
# liczniki w całkowitych ms (int64), odejmowane na początku AfAI::Refresh (0x10036547: ftol(+0x344·1000) = 108 ms)
# przed myśleniem; zadanie ze skanu najpierw czeka w kolejce (+0x20 = 10 000 ms), bieżące staje się dopiero przy
# następnym myśleniu i wtedy liczy +0x28 = 30 000 ms; koniec przy liczniku ≤ 0 [kod + pomiar Etapu 219: kolejka przy
# postrzeganiu 13.41 s, zadanie 1 i cel od 13.52 s, 278 myśleń z zadaniem 1]
var attack_ms := 0              # licznik bieżącego zadania ataku (+0x28)
var pending_target := 0         # zadanie ataku w kolejce (jeszcze nie bieżące)
var pending_ms := 0             # licznik zadania w kolejce (+0x20)
var attack_t: float:            # zgodność z tests/_replay.gd (sekundy)
	get:
		return attack_ms / 1000.0
	set(v):
		attack_ms = int(round(v * 1000.0))
var burst := 0.0                # +0x7b8
var firing_until := 0.0
# Broń poboczna AI (Etap 43): AISetProperty(uid, 1, n) → AirCraft 0x1000c680 [kod]:
# 1 cannon, 2 rocket, 4 teslacoil, 5 particlebeam, 6 missile → broń „powietrzna” +0x788 (tryb +0x790: 0, dla 4/5: 1);
# 3 bomb, 7 paramine, 8 abomb → broń „naziemna” +0x78c. Domyślnie rocket / bomb (konstruktor 0x100095f0…0x100095fa).
var weap_air := "Rocket"         # +0x788
var weap_ground := "Bomb"        # +0x78c
var weap_mode := 0               # +0x790
var sec_timer := 0.0             # +0x7c0
var beam_t := 0.0                # +0x7bc — cykl broni trybu 1 (Beam/Tesla)
var sec_until := 0.0
var sec_shots := 0               # licznik strzałów pobocznych (testy)
var dodge_side := 0.0           # +0x7ac: zapamiętana strona uniku
var dodge_clear := 0.0          # +0x7a4: czas bez przeszkód
var route: Array[Vector3] = []
var route_i := 0
var route_loop := false
var goto_pos = null
# AIControls (konstruktor AfEngine 0x10036fd0) zeruje wartości; AirCraft.type nie zeruje ich na początku myślenia —
# SetValue (0x10037020) nadpisuje tylko ustawiane kontrolki, reszta zostaje z poprzedniego myślenia [kod, Etap 162]
var ctl := {"thr": 0.0, "elev": 0.0, "ail": 0.0}
# Szyk (Etap 71) [kod]: +0x3e4 prowadzący (uid), +0x3e8 miejsce (1/2), +0x7a8 licznik odczepienia
var leader := 0
var leader_slot := 0
var leader_t := 0.0
var stuck := 0.0
static var DBG_NAME: String = OS.get_environment("OA_AI_THINK")
static var UNSTICK: bool = OS.get_environment("OA_UNSTICK") == "1"
var dbg_mind := -1.0           # diagnostyka Etapu 211
var bursts := 0                 # licznik serii (testy)

func setup(g, actor_uid: int, node: OaAircraft) -> void:
	game = g
	uid = actor_uid
	ac = node
	bins.resize(11)
	bins.fill(0.0)
	fan_pts.resize(32)
	fan_pts.fill(Vector3())

func update(delta: float) -> void:
	var a: Dictionary = game.actors[uid]
	if not a["alive"] or not a["ai"]:
		return
	# Mechanizm diagnostyczny (nie z oryginału), domyślnie WYŁĄCZONY: przy OA_UNSTICK=1 samolot, który utknął
	# (prędkość < 0.2 przez 3 s), staje na kołach przodem do najbardziej otwartego kierunku. Etap 34: w normalnej
	# grze nie wolno maskować nim błędów zderzeń.
	stuck = stuck + delta if UNSTICK and ac.get_speed() < 0.2 and not ac.shot_down else 0.0
	if stuck > 3.0:
		stuck = 0.0
		var d := _open_direction(ac.global_position + Vector3(0, 0.3, 0))
		var pos := ac.global_position + Vector3(0, 0.15, 0)
		var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), pos - Vector3(0, 2.0, 0)))
		if not hit.is_empty():
			pos.y = hit["position"].y + 0.08   # na podłodze pod samolotem
		ac.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), pos)
		ac.reset_motion()
	# Etap 215: AfAI::Refresh (AfEngine 0x10036520) wołane w kroku pojazdu (0x1001c453, co 12 ms): +0x344 += dt;
	# gdy ≥ +0x340 (0.1) — myślenie z dt = +0x344, potem +0x344 = 0 (bez odejmowania) [kod]. Myślenie co 9 kroków
	# = 0.108 s (zapis pamięci: średnio 0.1080 s w 100 s) [pomiar]; wcześniej port liczył klatki (0.1 s).
	var st := ac.get_sim_time()
	if last_sim < 0.0 or st < last_sim:
		last_sim = st
	var ticks := int(round((st - last_sim) / TICK))
	last_sim += ticks * TICK
	for _k in ticks:
		think_acc += TICK
		if think_acc >= THINK:
			_think(think_acc)
			think_acc = 0.0
	# kontrolki → OaAircraft (zdarzenia 99/95/101)
	# AIControls::SetValue przyjmuje procent ±100; GetRelative mapuje go na zakres kontrolki
	# (gaz ±255 → /255, stery ±32 → ·0.043) [kod]
	ac.throttle_input = 0.0
	# Etap 215: zdarzenia sterowania niosą liczbę całkowitą — AfVehicle::ProcessEvent: +0x444 = n·(1/255),
	# +0x448 / +0x44c = n·0.043 (fild, 0x1001e478…0x1001e50e) [kod]; n = obcięcie GetRelative (0x10037100:
	# min + |max − min|·0.5·(v + 100)·0.01, zakresy ±255 / ±32) — w zapisie pamięci oryginału pola są wielokrotnościami
	# 1/255 i 0.043, obcięcie zgadza się w 150 z 213 zmian steru wobec 65 dla zaokrąglenia [pomiar]
	ac.throttle = clamp(_ctl_int(ctl["thr"], 255.0) / 255.0, 0.0, 1.0)
	# bez obcinania do ±1: w oryginale pole pojazdu dostaje ±32·0.043 = ±1.376 (Etap 33, pomiar toru Fw190)
	ac.elevator = -_ctl_int(ctl["elev"], 32.0) * STEER   # oryginał: ujemny = nos w górę (pole portu = −(+0x448))
	ac.aileron = _ctl_int(ctl["ail"], 32.0) * STEER
	if game.time < firing_until:
		game.weapons.try_fire(uid, delta)
	# kontrolka 6 (broń dodatkowa) ustawiona na jedno myślenie [kod]
	if game.time < sec_until:
		var before := int(game.actors[uid].get("weapons", {}).get(game.weapons.secondary_of(uid), 0))
		game.weapons.try_fire_secondary(uid, delta)
		if int(game.actors[uid].get("weapons", {}).get(game.weapons.secondary_of(uid), 0)) < before:
			sec_shots += 1

# ------------------------------------------------------------------ myślenie

static func _pct(v: float) -> float:
	return clamp(v, -100.0, 100.0) / 100.0

# AIControls::SetValue (0x10037020: obcięcie do ±100) i GetRelative (0x10037100) dla zakresu ±r, potem liczba
# całkowita zdarzenia (obcięcie w stronę zera) [kod + pomiar, Etap 215]
static func _ctl_int(v: float, r: float) -> float:
	var x: float = -r + 2.0 * r * 0.5 * (clampf(v, -100.0, 100.0) + 100.0) * 0.01
	return float(int(x))

func _think(dt: float) -> void:
	# 0x10009650: licznik +0x430 (0 w konstruktorze); gdy ≥ 5 → zero i postrzeganie, potem lot i licznik + 1,
	# więc pierwsze postrzeganie w 6. myśleniu, dalej co 5 [kod]
	_task_refresh(_think_ms(dt))
	if thinks >= PERCEIVE_EVERY:
		thinks = 0
		_perceive(dt)
	_fly(dt)
	thinks += 1

# 0x10036547: czas myślenia w ms = ftol(+0x344 · 1000) — obcięcie, rachunek na float32 (+0x344 zapisywane fst) [kod]
static func _think_ms(dt: float) -> int:
	var b := PackedFloat32Array([dt * 1000.0])
	return int(b[0])

# AfAItaskScheduler::Refresh (0x10037710) dla zadań ataku ze skanu [kod]: każde zadanie — bieżące licznik +0x28, w kolejce
# +0x20 — maleje o ms; licznik ≤ 0 → zadanie usunięte; potem wybór najlepszego zadania → bieżące (vtable+0x24:
# zadanie +0x304 = 1 i cel +0x318 od tego myślenia).
func _task_refresh(ms: int) -> void:
	if scan_target != 0:
		attack_ms -= ms
		if attack_ms <= 0 or not game.actors.has(scan_target) or not game.actors[scan_target]["alive"]:
			if OS.has_environment("OA_AI_SCAN") and game.actors.has(uid):
				print("[%7.2f] AISCAN %s atak koniec" % [game.time, game.actors[uid]["name"]])
			scan_target = 0
			attack_ms = 0
	if pending_target != 0:
		pending_ms -= ms
		if pending_ms <= 0 or not game.actors.has(pending_target) or not game.actors[pending_target]["alive"]:
			pending_target = 0
		elif scan_target == 0:
			scan_target = pending_target
			attack_ms = int(ATTACK_ACTIVE * 1000.0)
			pending_target = 0
			if OS.has_environment("OA_AI_SCAN") and game.actors.has(uid):
				print("[%7.2f] AISCAN %s atak start cel=%s" % [game.time, game.actors[uid]["name"], game.actors[scan_target]["name"]])

func _perceive(dt: float) -> void:
	# AirCraft.type 0x100096c0…0x10009e9e [kod, Etap 34]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var p := ac.global_position
	var v := ac.get_velocity()
	if abs(v.x) < 0.01 and abs(v.y) < 0.01 and abs(v.z) < 0.01:
		# prawie stoi: podłoga 0, sufit 1, bez wachlarza (skok do wyboru celu)
		floor_t = 0.0
		ceil_t = 1.0
	else:
		_perceive_rays(space, p)
	# wybór celu (0x10009ea0…0x1000a346) [kod, Etap 212]: tylko gdy +0x309, AISetAttackPrio (+0x34c) > 0 i bieżące
	# zadanie ≠ atak (+0x304 ≠ 1). Kursor po liście aktorów silnika (+0x424 = uid, GetNextActor) — po 2 aktorów na
	# postrzeganie; kandydat: pojazd, aktywny, nie on sam, odległość² < 64, widoczny, wroga drużyna (eskadra celu ×0.04),
	# najlepszy w +0x428 / +0x42c. Na końcu listy najlepszy trafia do kolejki AfAItaskScheduler jako zadanie ataku
	# 0x01100001 (bieżące 30 s, w kolejce 10 s — Etap 216), najlepszy zerowany, kursor = pierwszy aktor i koniec skanu w tym
	# postrzeganiu. Kolejność i skład listy jak w pamięci serwera oryginału (Etap 216, `_scan_step`).
	var a: Dictionary = game.actors[uid]
	var attacking: bool = scan_target != 0 and game.actors.has(scan_target) and game.actors[scan_target]["alive"] \
			and attack_ms > 0
	if float(a.get("attack_prio", 0)) > 0.0 and not _script_target() and not attacking:
		_scan_step(p, dt)

# Krok skanu (0x10009ed2…0x1000a346) [kod; kolejność i skład listy — pomiar Etapu 216]. Lista silnika (NfEngine +0x1c,
# NfActor +0x78) dopisuje aktora na początek w konstruktorze NfActor (AfEngine 0x10025f70), więc idzie od najnowszego;
# w pamięci serwera: klient, samoloty, obiekty Ia — bez znajdziek, broni i ogonów. Kursor +0x424 = uid, GetActorByUID:
# brak aktora (koniec listy albo usunięty) → najlepszy do kolejki zadań, kursor = głowa listy, koniec kroku.
# Do 2 aktorów na krok, ale aktor w promieniu 8 j. kończy krok po obsłudze (0x10009fcd → 0x1000a0cc → 0x1000a34c):
# zasłonięty, z innego pokoju (+0x308), z tej samej drużyny (szyk) albo kandydat ataku.
func _scan_step(p: Vector3, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	var keys: Array = game.actors.keys()
	keys.reverse()   # słownik portu = kolejność tworzenia; lista silnika = od najnowszego
	for _it in 2:
		if scan_uid == 0 or not game.actors.has(scan_uid):
			if scan_best and game.actors.has(scan_best) and game.actors[scan_best]["alive"]:
				# do kolejki AfAItaskScheduler; bieżące dopiero w następnym myśleniu (_task_refresh) [kod + pomiar Etapu 219]
				pending_target = scan_best
				pending_ms = 10000
				if OS.has_environment("OA_AI_SCAN"):   # Etap 217: diagnostyka zadań ataku ze skanu
					print("[%7.2f] AISCAN %s atak w kolejce cel=%s d=%.2f" % [game.time, a["name"], game.actors[scan_best]["name"], sqrt(scan_best_d)])
			scan_best = 0
			scan_best_d = 0.0
			scan_uid = keys[0] if keys.size() > 0 else 0
			return
		var u = scan_uid
		var i := keys.find(u)
		scan_uid = keys[i + 1] if i + 1 < keys.size() else 0
		var o: Dictionary = game.actors[u]
		# vtable+0x94 ≠ 0 (pojazd), +0x7c4, IsActive, nie on sam (0x10009f0b…0x10009f73) [kod]
		if not game.weapons.is_vehicle(o):
			continue
		# +0x7c4 (AISetProperty 0): samolot (vtable+0xe4 IsAirCraft) innej drużyny pomijany (0x10009f19…) [kod]
		if a.get("ai_no_air", false) and o["node"] is OaAircraft and int(o["team"]) != int(a["team"]):
			continue
		if not o["alive"] or u == uid:
			continue
		var d2: float = p.distance_squared_to(o["node"].global_position)
		if d2 >= SCAN_RANGE2:
			continue
		# aktor w promieniu: PhLine (+0.1 w górę obu końców), pokój, drużyna — krok kończy się (0x1000a0cc…) [kod]
		if not game.weapons.line_clear(p + Vector3(0, 0.1, 0), o["node"].global_position + Vector3(0, 0.1, 0)):
			return
		if a.get("stay_room", false) and game.actor_room(u) != game.actor_room(uid):
			return
		if int(o["team"]) == int(a["team"]):
			_flock_step(o, u, dt)
			return
		if o["squad"] == a.get("target_squad", -1):
			d2 *= 0.04
		if scan_best_d == 0.0 or d2 < scan_best_d:
			scan_best_d = d2
			scan_best = u
		return

# Szyk w kroku skanu (AirCraft.type 0x1000a1e9…0x1000a2d9) [kod, Etap 71; Etap 216 — tylko aktor z kroku skanu]: dla
# widocznego aktora tej samej drużyny w promieniu 8 j.: gdy ja mam stopień 2 (GetRankId), a on 3 i nie mam prowadzącego
# — jeśli nie stoi na ziemi i jego AI przyjmie (Flock 0x1000c610: sam nie jest skrzydłowym, najwyżej 2 miejsca),
# zapamiętuję go (+0x3e4), miejsce (+0x3e8) i licznik 10 s. Gdy to mój prowadzący: ten sam pokój → licznik 10, inaczej
# licznik −= dt myślenia (argument postrzegania, 0x1000a29f); poniżej zera → Unflock (0x1000c650) i odczepienie.
func _flock_step(o: Dictionary, u: int, dt: float) -> void:
	var a: Dictionary = game.actors[uid]
	if int(a.get("rank", 0)) != 2 or int(o.get("rank", 0)) != 3:
		return
	if leader == 0:
		var on_ground: bool = o["node"].is_on_ground() if o["node"] is OaAircraft else true
		if on_ground:
			return
		var slot := _flock(o, u)
		if slot != 0:
			leader = u
			leader_slot = slot
			leader_t = 10.0
			a["leader_uid"] = u
			if game.has_method("_log"):
				game._log("szyk: %s skrzydłowym %s (miejsce %d)" % [a["name"], o["name"], slot])
	elif u == leader:
		if game.actor_room(u) == game.actor_room(uid):
			leader_t = 10.0
		else:
			leader_t -= dt
			if leader_t < 0.0:
				_unflock()

# prowadzący zniknął (0x1000a5f5…0x1000a62c, lot 0x1000a370 — co myślenie: GetActorByUID(+0x3e4) = 0) →
# +0x3e4 = +0x3e8 = 0 bez Unflock [kod]. GetActorByUID (AfEngine 0x10040000) szuka na liście aktorów silnika bez
# sprawdzania zdrowia — aktor znika z niej dopiero przy Kill, dla samolotu przy rozbiciu wraku (0x10003b15), nie przy
# zestrzeleniu [kod, Etap 257]. Port nie usuwa aktorów — „zniknął” = martwy i węzeł ukryty / zwolniony (rozbicie,
# mission_game._wreck_watch); do Etapu 256 port gubił prowadzącego już przy zestrzeleniu.
func _leader_check() -> void:
	if leader != 0 and not _actor_present(leader):
		leader = 0
		leader_slot = 0
		game.actors[uid]["leader_uid"] = 0

func _actor_present(u: int) -> bool:
	if not game.actors.has(u):
		return false
	var a: Dictionary = game.actors[u]
	if a.get("alive", true):
		return true
	var nd = a.get("node")
	return nd != null and is_instance_valid(nd) and (nd as Node3D).visible

# Flock (0x1000c610) [kod, Etap 121]: odmowa, gdy prowadzący sam ma prowadzącego (+0x3e4) albo licznik +0x3ec = 2;
# inaczej pierwszy wolny bajt +0x3f0/+0x3f1 := 1, licznik += 1, wynik = indeks + 1. Miejsce zwalnia tylko Unflock
# (0x1000c650: licznik −= 1, bajt := 0), wołany wyłącznie przy rozłące pokojów (0x1000a2cc) — śmierć skrzydłowego
# miejsca nie zwalnia. Port trzymał uid i zwalniał miejsca martwych skrzydłowych (dawne uproszczenie, usunięte); uid
# zostaje tylko do logu.
func _flock(o: Dictionary, _lu: int) -> int:
	if int(o.get("leader_uid", 0)) != 0:
		return 0
	var sl: Array = o.get("flock", [0, 0])
	for i in 2:
		if int(sl[i]) == 0:
			sl[i] = uid
			o["flock"] = sl
			return i + 1
	return 0

func _unflock() -> void:
	if leader != 0 and game.has_method("_log"):
		game._log("szyk: %s odczepiony (miejsce %d)" % [game.actors[uid]["name"], leader_slot])
	if leader != 0 and game.actors.has(leader):
		var sl: Array = game.actors[leader].get("flock", [0, 0])
		if leader_slot >= 1 and leader_slot <= 2:
			sl[leader_slot - 1] = 0
	leader = 0
	leader_slot = 0
	game.actors[uid]["leader_uid"] = 0

func _perceive_rays(space: PhysicsDirectSpaceState3D, p: Vector3) -> void:
	# podłoga (4 j. w dół) i sufit (2 j. w górę) co 3. postrzeganie, czyli co 1.5 s; na ziemi podłoga = 0 [kod]
	floor_cnt += 1
	ceil_cnt += 1
	if ac.is_on_ground():
		floor_t = 0.0
	elif floor_cnt >= 3:
		floor_cnt = 0
		floor_t = _ray_t(space, p, p - Vector3(0, FLOOR_RAY, 0))
	if ceil_cnt >= 3:
		ceil_cnt = 0
		ceil_t = _ray_t(space, p, p + Vector3(0, CEIL_RAY, 0))
	# Wachlarz: JEDEN promień na postrzeganie (co 0.5 s), indeks i = (i + 21) mod 32. Oś boczna S i przód F to osie
	# X (prawe skrzydło oryginału) i Z bryły bez składowej pionowej, znormalizowane. Początek: p + S·(16 − i)·0.7·w
	# + (0, 0.6, 0), gdzie w = +0x440 = 0.1·√(sx² + sz²); kierunek: F obrócony wokół osi Y o (i − 16)·2π/1024
	# (CcCoord3d::RotateByVector — dla i < 16 w stronę S), długość 8·(1 − |przód.y|)². Trafienie w wielokąt
	# o |n.y| < 0.8 zostaje zapamiętane jako punkt względem samolotu, inaczej slot jest zerowany [kod].
	var b := ac.global_transform.basis.orthonormalized()
	var sx := -b.x   # prawe skrzydło (u nas +X = lewe)
	var fz := b.z
	var S := Vector3(sx.x, 0, sx.z)
	if S.length_squared() > 0.0: S = S.normalized()
	var F := Vector3(fz.x, 0, fz.z)
	if F.length_squared() > 0.0: F = F.normalized()
	# w = 0.1·√(h0² + h2²) z półwymiarów OBB (GetOBB vtable+0x50, pola +0x50 / +0x58) — konstruktor AI AirCraft.type
	# 0x1000951e…0x1000960c (0x1000d7c0 = 0.1) [kod, Etap 277]; h0 = h2 = typ+0xe0·k = 0.25·skala (oa_aircraft.cpp)
	var w := 0.1 * sqrt(2.0 * pow(0.25 * ac.type_scale, 2.0))
	fan_idx = (fan_idx + 21) % 32
	var k := 16 - fan_idx
	var o := p + S * (k * 0.7 * w) + Vector3(0, 0.6, 0)
	var ang := k * 0.0061359233
	var dir := F * cos(ang) + S * sin(ang)
	var e := o + dir * (FAN_LEN * pow(1.0 - abs(fz.y), 2.0))
	var hit := _ray_hit(space, o, e)
	if not hit.is_empty() and abs(hit["normal"].y) < 0.8:
		fan_pts[fan_idx] = hit["position"] - p
	else:
		fan_pts[fan_idx] = Vector3()
	# przegródki od nowa ze wszystkich 32 punktów; punkty przesuwane o ruch samolotu od poprzedniego
	# postrzegania (zostają w miejscu w świecie). Przegródka = ⌊(boczne + 16w)/(32w)·10⌋, wartość = najmniejsza
	# odległość do przodu (> 0), tylko |boczne| < 16w [kod]
	bins.fill(0.0)
	var half := 16.0 * w
	var dp := p - fan_prev
	for j in 32:
		var sp: Vector3 = fan_pts[j]
		if sp == Vector3():
			continue
		sp -= dp
		fan_pts[j] = sp
		var lat := S.dot(sp)
		var fw := F.dot(sp)
		if fw > 0.0 and abs(lat) < half:
			var bi := int((lat + half) / (half * 2.0) * 10.0)
			if bins[bi] == 0.0 or bins[bi] > fw:
				bins[bi] = fw
	fan_prev = p

# Etap 37: w świecie kolizji z danych BSP promienie AI idą przez PhLine pokoju samolotu (domyślne flagi:
# portale, obiekty dynamiczne, jednostronnie; bez filtra materiałów — AirCraft.type 0x10009832… nie sprawdza +0x5c).
func _ray_hit(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	if OaAircraft.world_room_count() > 0 and ac.get_room() >= 0:
		var h: Dictionary = OaAircraft.trace_world(a, b, ac.get_room(), false, true)
		if not h["hit"]:
			return {}
		return {"position": a + (b - a) * float(h["t"]), "normal": h["normal"]}
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.hit_back_faces = false
	return space.intersect_ray(q)

func _ray_t(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> float:
	# Bez trafień od tyłu ściany: promień korytarza przesunięty w bok potrafi zaczynać się wewnątrz mebla obok
	# (np. Fw190 toczy się 3 cm od regału) — Godot domyślnie liczy wtedy trafienie w tylną ścianę po ~0 j.,
	# co dawało „przeszkodę tuż przed nosem”, gaz d·4 ≈ 0 i przeciągnięcie zaraz po starcie (Etap 28).
	# Odcinki BSP oryginału trafiają tylko wielokąty zwrócone ku nim. [uproszczenie zgodne z wynikiem]
	var hit := _ray_hit(space, a, b)
	if hit.is_empty():
		return 1.0
	return a.distance_to(hit["position"]) / a.distance_to(b)

func _script_target() -> int:
	var a: Dictionary = game.actors[uid]
	var t: int = a.get("target", 0)
	if t and game.actors.has(t) and game.actors[t]["alive"]:
		return t
	return 0

func _fly(dt: float) -> void:
	_leader_check()
	var a: Dictionary = game.actors[uid]
	var aggr: float = clamp(float(a["aggression"]) * 0.01, 0.0, 1.0)
	var b := ac.global_transform.basis.orthonormalized()
	var fwd := b.z
	var right := -b.x
	# „prawo” znormowane w poziomie (x, 0, z)/|…| — AirCraft 0x1000a379…0x1000a40b normuje +0x3f4 tak samo jak przód
	# (+0x40c, 0x1000a40f…); bok celu = rh·dh, na ziemi i w powietrzu [kod, Etap 218: wcześniej pełny wektor 3D]
	var rh := Vector3(right.x, 0.0, right.z).normalized()
	var p := ac.global_position
	# na początku lotu kontrolki 3 (lotki) i 1 (ster wysokości) := 0 — bezwarunkowo, w każdym myśleniu
	# (AirCraft 0x1000a4a4…0x1000a4c1: SetValue(3, 0), SetValue(1, 0)) [kod, Etap 219]; bez tego gałąź bez steru wysokości
	# (cel tuż za plecami) zostawiała stary ster zamiast wyrównywania |nos.y|·nos.y·200
	ctl["ail"] = 0.0
	ctl["elev"] = 0.0
	if burst > 0.0:
		burst = max(0.0, burst - dt)
	if sec_timer > 0.0:   # +0x7c0 (0x1000a4c3…0x1000a4f6) [kod]
		sec_timer = max(0.0, sec_timer - dt)
	# +0x7bc (0x1000a535…0x1000a596) [kod]: gdy > −2a − 1, maleje o dt; po zejściu do −2a − 1 → 20·(1 − a).
	# Ogień trybu 1 dozwolony przy +0x7bc ≤ 0: okno (2a + 1) s, potem przerwa 20·(1 − a) s.
	var lim := -2.0 * aggr - 1.0
	if lim < beam_t:
		beam_t -= dt
		if beam_t <= lim:
			beam_t = (1.0 - aggr) * 20.0

	game.actors[uid]["leader_uid"] = leader
	# Skrzydłowy (0x1000a5f5…0x1000a7a3) [kod, Etap 71]: bez zadania (+0x304 = 0) punkt = pozycja prowadzącego
	# − jego oś Z + k·jego oś X (k = −2 dla miejsca 1, +2 dla miejsca 2; X = prawe skrzydło), pokój prowadzącego;
	# gdy odległość² < 40 i cos(mój nos, jego nos) > 0.8 — kontrolka gazu := GetThrottle prowadzącego (0…1 podane
	# jako procent, więc ≈ 0–1 % gazu). Kolejne bloki nadpisują kontrolki jak w oryginale.
	var wing_goal = null
	if leader != 0 and game.actors.has(leader):
		var ln: Node3D = game.actors[leader]["node"]
		var lb := ln.global_transform.basis.orthonormalized()
		var k := -2.0 if leader_slot == 1 else 2.0
		wing_goal = ln.global_position - lb.z + (-lb.x) * k
		if p.distance_squared_to(wing_goal) < 40.0 and fwd.dot(lb.z) > 0.8 and ln is OaAircraft:
			ctl["thr"] = (ln as OaAircraft).throttle
	# cel jazdy: atak > jazda do punktu > patrol
	var target := _script_target()
	if target == 0 and scan_target and game.actors.has(scan_target) and game.actors[scan_target]["alive"] \
			and attack_ms > 0:
		target = scan_target
		# licznik zadania maleje w _task_refresh na początku myślenia (AfAItask::Refresh 0x10037360) [kod, Etap 219]
	var goal = null
	var attacking := false
	if target:
		var tn: Node3D = game.actors[target]["node"]
		var tv := Vector3()
		if tn is OaAircraft:
			tv = tn.get_velocity()
		var dist := p.distance_to(tn.global_position)
		goal = tn.global_position + tv * (dist * 0.1)   # wyprzedzenie [kod]
		attacking = true
	elif goto_pos != null:
		goal = goto_pos
		if p.distance_to(goal) < 3.0:   # +0x358 = 3.0 [kod]
			goto_pos = null
			goal = null
	elif route.size() > 0:
		var rp: Vector3 = route[route_i]
		if Vector2(rp.x - p.x, rp.z - p.z).length() < 3.0:
			route_i += 1
			if route_i >= route.size():
				route_i = 0
				if not route_loop:
					route.clear()
		if route.size() > 0:
			goal = route[route_i]
	if goal == null and not target and wing_goal != null:
		goal = wing_goal

	# Zadanie (AfAI+0x304): 1 = atak aktora, 4 = jazda do punktu, 3 = patrol, 0 = brak [kod]
	var task := 1 if target else (4 if goal != null and goto_pos != null else (3 if goal != null else 0))
	if wing_goal != null and goal == wing_goal:
		task = 0   # punkt skrzydłowego to nie zadanie (+0x304 = 0) [kod]

	# Ogień z broni głównej — w bloku celu, niezależnie od nawigacji (0x1000a8c0…0x1000af80) [kod]:
	# odległość² do celu < 256, linia widzenia (PhLine), nie na ziemi, cos(nos, punkt celowania) > 0.96
	# (w kodzie (p − cel)·przód < −0.96); serie: +0x7b8 ≤ 0 → ogień, +0x7b8 −= 1 − agresja, ≤ −2 → odwrócenie
	if target:
		var tp: Vector3 = game.actors[target]["node"].global_position
		if p.distance_squared_to(tp) < FIRE_RANGE2 and not ac.is_on_ground() \
				and game.weapons.line_clear(p, tp + Vector3(0, 0.1, 0)):
			var c_aim := fwd.dot((goal - p).normalized())
			# broń „powietrzna” (0x1000acd3…0x1000ad8c), tryb 0: +0x7c0 == 0 i cos > 0.97 → „use <+0x788>”,
			# kontrolka 6 = 100, +0x7c0 = (1 − agresja)·2 [kod]. Tryb 1: ParticleBeam i Teslacoil (Etap 44).
			if weap_mode == 0 and sec_timer == 0.0 and c_aim > 0.97:
				_fire_secondary(weap_air)
				sec_timer = (1.0 - aggr) * 2.0
			elif weap_mode == 1 and c_aim > 0.93 and beam_t <= 0.0:
				# tryb 1 (0x1000ad91…0x1000ae2c): cos > 0.93 i +0x7bc ≤ 0 → „use <+0x788>”, kontrolka 6 [kod]
				_fire_secondary(weap_air)
			if weap_mode == 1 and c_aim > 0.93 and OS.has_environment("OA_WLOG") and int(game.time * 10) % 5 == 0:
				print("[%7.2f] broń: AI %d tryb 1, cel w stożku 0.93, +0x7bc = %.2f, agresja %.2f" % [game.time, uid, beam_t, aggr])
			if c_aim > FIRE_COS:
				if burst <= 0.0:
					firing_until = game.time + dt   # kontrolka 5 do następnego myślenia (Etap 215: dt = 0.108 s)
					bursts += 1
					if OS.has_environment("OA_AI_SCAN"):
						print("[%7.2f] AISCAN %s ogień cel=%s" % [game.time, a["name"], str(target)])
					burst -= (1.0 - aggr)
					if burst <= -2.0:
						burst = -burst
			else:
				# broń „naziemna” (0x1000aea1…0x1000afdd): punkt zrzutu = pozycja + prędkość·0.5; samolot wyżej niż
				# cel + 1 i odległość² w poziomie punktu zrzutu od celu < 0.36 → „use <+0x78c>”, kontrolka 6 [kod]
				var drop := p + ac.get_velocity() * 0.5
				if p.y > tp.y + 1.0 and Vector2(drop.x - tp.x, drop.z - tp.z).length_squared() < 0.36:
					_fire_secondary(weap_ground)

	# Cel w innym pokoju (0x1000b2a0…0x1000b5a8) [kod]: pokoje z CcPosition::GetRoom — dla samolotu pokój śledzony
	# przez portale (BSP), dla celu-aktora jego pokój (Etap 89; wcześniej prostopadłościany room_of), graf AfAIrouter
	# w mission_game.next_link.
	# D = oś przejścia·1.5 zwrócona ku samolotowi; najpierw punkt PRZED przejściem (lp + D), a punkt ZA nim (lp − D),
	# gdy samolot leży na osi przejścia (|cos| > 0.9 względem lp − D) albo jest bliżej niż 4 j. od punktu przed nim.
	var routing := false
	if goal != null:
		var groom: String = game.actor_room(target) if target else game.room_of(goal)
		var link = game.next_link(game.actor_room(uid), groom)
		if link != null:
			routing = true
			var lp: Vector3 = link["pos"]
			var ldir: Vector3 = link["dir"]
			if ldir == Vector3():
				ldir = (lp - p).normalized()   # [uproszczenie trybu bez archiwum: przejście bez osi w grafie prototypu; z archiwum — AfAIrouter, R80]
			var D: Vector3 = ldir * 1.5
			if D.dot(lp - p) > 0.0:
				D = -D
			var far_p: Vector3 = lp - D
			var v := (p - far_p).normalized()
			if abs(v.dot(ldir)) > 0.9 or p.distance_squared_to(lp + D) < 16.0:
				goal = far_p
			else:
				goal = lp + D

	var horiz2 := 0.0
	if goal == null:
		ctl["thr"] = 50.0   # bez celu: gaz 50, stery 0 [kod]
		ctl["elev"] = 0.0   # 0x1000b60b, 0x1000b613: kontrolki 1 i 3 := 0 [kod]
		ctl["ail"] = 0.0
	elif ac.is_on_ground():
		var to: Vector3 = goal - p
		horiz2 = to.x * to.x + to.z * to.z
		var dirh := Vector3(to.x, 0, to.z).normalized()
		# na ziemi (0x1000b664…0x1000b865) [kod]: lotki = bok·100, a cel za plecami i dalej niż 10 j. → pełne ±100;
		# ster wysokości +100 (i gaz 100), gdy cel jest wyżej albo niżej o ponad 0.5, inaczej 0
		var side_g := rh.dot(dirh)
		if fwd.dot(dirh) < 0.0 and to.length_squared() > 100.0:
			side_g = -1.0 if side_g < 0.0 else 1.0
		ctl["ail"] = side_g * 100.0
		# 0x1000b7f5…0x1000b865 [kod, Etap 162]: cel wyżej albo niżej o ponad 0.5 → gaz 100 i ster 100;
		# inaczej tylko ster wysokości 0 — gaz zostaje z poprzedniego myślenia (na starcie 0)
		if p.y < goal.y or goal.y + 0.5 < p.y:
			ctl["thr"] = 100.0
			ctl["elev"] = 100.0
		else:
			ctl["elev"] = 0.0
	else:
		# w powietrzu (0x1000b8a0…0x1000be2e) [kod]
		var to: Vector3 = goal - p
		var dir := to.normalized()
		horiz2 = to.x * to.x + to.z * to.z
		var fh := Vector3(fwd.x, 0, fwd.z).normalized()
		var dh := Vector3(dir.x, 0, dir.z).normalized()
		var side := rh.dot(dh)             # bok celu w poziomie (rh — Etap 218)
		var ahead := fh.dot(dh)            # przód w poziomie
		var cos3 := fwd.dot(dir)           # przód w 3D
		var full_thr := 0.0
		var behind_limit := 36.0 if (task == 1 and not routing) else 64.0
		var head_on: bool = task == 1 and not routing and _target_head_on(target, p, goal)   # +0x434
		if ahead > 0.0 or cos3 > 0.0:
			# cel z przodu: odwrócenie skrętu, gdy cel jest bliżej w poziomie niż 2·|bok| (tuż obok/pod samolotem)
			if horiz2 <= pow(2.0 * abs(side), 2.0) and not head_on:
				side = -side
		elif horiz2 > behind_limit or head_on:
			side = 1.0 if side >= 0.0 else -1.0   # cel z tyłu i daleko: pełny skręt i pełny gaz
			full_thr = 100.0
		else:
			side = -abs(side) * side             # cel tuż za plecami: odbicie
		var pitch := 0.0
		if ahead > 0.2 or cos3 > 0.2:
			# ster wysokości ±|cos(Δ pochylenia)|·130 (0x1000bab8…0x1000bb36): wartość = poziom(dir)·poziom(nos)
			# + dir.y·nos.y, czyli prawie zawsze ±130 → ±100 (pełne wychylenie). Znak: ujemny (nos w górę), gdy
			# cel jest wyżej niż nos; odwrócony, gdy samolot leci na plecach (góra.y < 0).
			var hd := sqrt(dir.x * dir.x + dir.z * dir.z)
			var hf := sqrt(fwd.x * fwd.x + fwd.z * fwd.z)
			pitch = abs(hd * hf + dir.y * fwd.y)
			if b.y.y < 0.0:
				pitch = -pitch
			if fwd.y < dir.y:
				pitch = -pitch
		if side != 0.0:
			ctl["ail"] = (1.0 - abs(fwd.y)) * side * 130.0
		if pitch != 0.0:
			ctl["elev"] = pitch * 130.0
		if full_thr != 0.0:
			ctl["thr"] = full_thr
		else:
			ctl["thr"] = 90.0 + 10.0 * cos3 if cos3 > 0.0 else 90.0

	# wyrównywanie, gdy ster wysokości = 0 (GetAbsolute(1) == 0) [kod]
	if ctl["elev"] == 0.0:
		ctl["elev"] = abs(fwd.y) * fwd.y * 200.0

	# Unik przed przeszkodą (0x1000beb0…0x1000c31f) [kod]; pomijany na ziemi przy |v|² ≤ 1.
	# Grupa lewa (przegródki 0–4, wagi 3…9) i prawa (5–10, wagi −9…−3); w każdej najbliższa niezerowa.
	# +0x7ac pamięta stronę uniku: > 0 → tylko lewa grupa, < 0 → tylko prawa; zerowane po 1 s bez przeszkód.
	if not (ac.is_on_ground() and ac.get_velocity().length_squared() <= 1.0):
		var ld := 100000.0
		var lw := 0.0
		var rd := 100000.0
		var rw := 0.0
		if dodge_side >= 0.0:
			for i in 5:
				var d: float = bins[i]
				if d != 0.0 and (lw == 0.0 or abs(d) < abs(ld)):
					lw = BIN_W_LEFT[i]
					ld = d
		if dodge_side <= 0.0:
			for i in 6:
				var d: float = bins[5 + i]
				if d != 0.0 and (rw == 0.0 or abs(d) < abs(rd)):
					rw = BIN_W_RIGHT[i]
					rd = d
		if ld > IGNORE_BEYOND:
			lw = 0.0
		if rd > IGNORE_BEYOND:
			rw = 0.0
		if lw == 0.0 and rw == 0.0:
			dbg_mind = -1.0
			dodge_clear += dt
			if dodge_clear > 1.0:
				dodge_side = 0.0
		else:
			dodge_clear = 0.0
			var mind := ld if abs(ld) <= abs(rd) else rd
			dbg_mind = mind
			var thr_c := -1.0
			# gaz = d·4: bez zadania, cel dalej niż 4 j. w poziomie albo przeszkoda bliżej niż 1.5 j.
			if task == 0 or horiz2 > 16.0 or mind < 1.5:
				thr_c = mind * 4.0
			var steer := 0.0
			# skręt: bez zadania, cel dalej niż 4 j. albo przeszkoda bliżej niż 3.5 j.; bliższa z grup
			if task == 0 or horiz2 > 16.0 or mind < 3.5:
				steer = rw / (rd + 1.0) if abs(rd) < abs(ld) else lw / (ld + 1.0)
			if abs((mind + 1.0) * steer) <= 5.0 and mind < 3.0:
				dodge_side = steer
			if steer != 0.0:
				ctl["ail"] = steer * 120.0   # przeszkoda z lewej (waga dodatnia) → w prawo
			if not routing and thr_c >= 0.0 and abs(fwd.y) < 0.5:
				ctl["thr"] = thr_c

	# sufit i podłoga (0x1000c325…0x1000c40c) [kod]; pomijane przy nawigacji przez przejście, gdy punkt
	# przejścia jest bliżej niż 10 j. w poziomie (0 < horiz² ≤ 100)
	if horiz2 == 0.0 or horiz2 > 100.0 or not routing:
		if ceil_t < 0.9 and fwd.y > -0.3:
			ctl["elev"] = (0.9 - ceil_t) * 150.0
		# podłoga: t < 0.24 albo (t < 0.8 i nos W GÓRĘ), oraz nos.y < 0.45 (test 0x1000c3c6: fwd.y > 0)
		if (floor_t < FLOOR_LIMIT * 0.3 or (floor_t < FLOOR_LIMIT and fwd.y > 0.0)) and fwd.y < 0.45:
			ctl["elev"] = (FLOOR_LIMIT - floor_t) / FLOOR_LIMIT * -180.0
	if DBG_NAME != "" and String(game.actors[uid]["name"]) == DBG_NAME:   # diagnostyka Etapu 163 (OA_AI_THINK=<nazwa>); od Etapu 213 po wszystkich blokach sterów
		var dpl := -1.0
		if game.player_uid and game.actors.has(game.player_uid):
			dpl = p.distance_to(game.actors[game.player_uid]["node"].global_position)
		print(("AITHINK pokoje=%s/%s t=%.2f cel=%s zadanie=%d ziemia=%s cel_poz=%s poz=%s ctl=%s gracz=%.2f" % [game.actor_room(uid), game.actor_room(target) if target else "-", game.time, str(target), task, str(ac.is_on_ground()), str(goal), str(p), str(ctl), dpl]) + " serie=%d przeszk=%.2f podl=%.2f sufit=%.2f nos=%.3f v=%.2f biny=%s" % [bursts, dbg_mind, floor_t, ceil_t, ac.global_transform.basis.orthonormalized().z.y, ac.get_velocity().length(), str(bins)])

# +0x434 (0x1000afe1…0x1000b052) [kod]: cel jest samolotem (vtable+0xe4 = IsAirCraft, AirCraft 0x10002b60 → 1;
# bez warunku „w locie” — Etap 216) i nadlatuje z naprzeciwka, tj. cos(prędkość celu, p − punkt celowania) > 0.4
func _target_head_on(target: int, p: Vector3, aim: Vector3) -> bool:
	var tn: Node3D = game.actors[target]["node"]
	if not (tn is OaAircraft):
		return false
	var tv: Vector3 = tn.get_velocity()
	var bvec := (p - aim).normalized()
	var c := tv.dot(bvec)
	return c * abs(c) > 0.16 * tv.length_squared() and tv.length_squared() > 0.0

# zdarzenie 65 („use <broń>”) i kontrolka 6 na jedno myślenie; bez tej broni — nic (AfVehicle nie przełącza) [kod]
func _fire_secondary(name: String) -> void:
	var w: Dictionary = game.actors[uid].get("weapons", {})
	if w.get(name, 0) <= 0:
		return
	game.weapons.select(uid, name)
	sec_until = game.time + THINK

# AISetProperty(uid, 1, n) — 0x1000c680 [kod]
func set_weapon_property(n: int) -> void:
	match n:
		1: weap_air = "Cannon"; weap_mode = 0
		2: weap_air = "Rocket"; weap_mode = 0
		3: weap_ground = "Bomb"
		4: weap_air = "Teslacoil"; weap_mode = 1
		5: weap_air = "ParticleBeam"; weap_mode = 1
		6: weap_air = "Missile"; weap_mode = 0
		7: weap_ground = "ParaMine"
		8: weap_ground = "ABomb"
		_: weap_air = "Cannon"; weap_mode = 0   # domyślna gałąź switcha (0x1000c6a6)

func set_route_point(i: int, pos: Vector3) -> void:
	while route.size() <= i:
		route.append(Vector3())
	route[i] = pos

func init_route(loop: bool) -> void:
	route_loop = loop
	route_i = 0
	goto_pos = null

func _open_direction(p: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var best := Vector3.FORWARD
	var free := -1.0
	for i in 16:
		var d := Vector3(sin(i * TAU / 16), 0, cos(i * TAU / 16))
		var t := _ray_t(space, p, p + d * 30.0)
		if t > free:
			free = t
			best = d
	return best
