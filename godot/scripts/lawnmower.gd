extends RefCounted
class_name OaLawnmower
# Etap 270: kosiarka IaLawnmower (Game\Types\Interactive.type) — jedyny obiekt tej biblioteki używany w danych
# (AlliedMission10_setup.afs: CreateActor „IaLawnmower”, „Watchyourfeet”, frontyard). Opis i adresy —
# docs/INTERACTIVES.md „Etap 270”. Wszystko poniżej z kodu Interactive.type (biblioteka z nazwami importów) i AfEngine:
#
# Typ (0x10002890, Load 0x100029e0): próbki lawnmoverstart (0x13), lawnmoveron (0x14, pętla), lawnmoverstop (0x15),
# promienie 15 / 40 [kod]. Instancja (0x10002b70): AfInteractive z +0x3b8 = 1 (bez bryły sztywnej — impuls wybuchu
# jej nie dotyczy), węzły WheelFL / WheelFR / WheelBL / WheelBR (+0x3c8…+0x3d4; wszystkie cztery → +0x3d8 = 1),
# każdy przełączony na kąty (SetAxisRotation), kąty startowe z macierzy węzła (FromMatrixRot), y startowe w +0x3dc… [kod].
# Refresh (vtable+0xa4, 0x10002da0), tylko przy aktywnym obiekcie (+0x49):
#   - pierwsze wywołanie (0x100031b0): AfPathRecord(0.1), InitPlayback, Load("game\missions\path.dat"); położenie
#     i kąty obiektu := początek nagrania (PPOS) — kosiarka przeskakuje z miejsca CreateActor na początek trasy;
#   - rozruch (+0x3f8): v += dt·0.5, przy v > 1: v = 1, pętla 0x14; zatrzymanie (+0x3f9): v −= dt·0.5, przy v < 0: v = 0,
#     koniec jazdy (+0x3f0 = 0);
#   - jazda (+0x3f0): AfPathRecord::Playback(położenie, kąty, dt·v); koła: GetCurrentData (bieżący wpis 6 × int16),
#     skręt s = s·0.5^dt + (1 − 0.5^dt)·q4·0.0003 (zmienna globalna biblioteki), każde koło: kąt z −= |q0..q2|·dt·v·0.0006,
#     przednie (FL, FR): kąt y = s + y startowe [kod].
# ProjectileCollision (vtable+0x70, 0x10003130 — wołane przy trafieniu pociskiem, NfProjectile 0x100361d6): bez rozruchu
# i zatrzymania w toku — stoi: start 0x13, rozruch, jazda; jedzie: stop 0x14, start 0x15, zatrzymanie [kod].
# AfPathRecord::Playback (AfEngine 0x10039ee0) [kod]: reszta = okres − t; t += dt; dopóki t ≥ okres: dokończenie odcinka
# (reszta·prędkości), t −= okres, następny wpis (prędkości = Δ·(1/okres)·(1/32768) dla położenia, ·(1/65536) dla kątów);
# po ostatnim wpisie kąty zawijane do (−π, π], prędkości = (początek − bieżące)·(1/okres) — powrót na początek w jednym
# okresie — i od nowa (pętla). Na końcu reszta dt z bieżącymi prędkościami.
# [uproszczenie] GetCurrentData tuż po zawinięciu nagrania czyta w grze 12 bajtów przed buforem (kursor 0 − 12); port: zero.

const PERIOD := 0.1
static var steer := 0.0   # _DAT_10006674 — wspólna dla wszystkich kosiarek [kod]

var game = null
var uid := 0
var node: Node3D = null
var loaded := false
var ok := false
var p0 := Vector3()        # PPOS: położenie i kąty początku (gra)
var r0 := Vector3()
var data := PackedInt32Array()   # wpisy po 6 liczb
var cur := 0               # kursor (liczba wpisów przeczytanych)
var t := PERIOD
var vel := Vector3()
var avel := Vector3()
var pos := Vector3()       # stan obiektu (gra)
var rot := Vector3()
var running := false       # +0x3f0
var starting := false      # +0x3f8
var stopping := false      # +0x3f9
var speed := 0.0           # +0x3f4
var wheels: Array = []     # [pivot, kąt y startowy (Godot), przedni?]
var spin: Array = [0.0, 0.0, 0.0, 0.0]

func setup(g, actor_uid: int, root: Node3D, model: Node3D) -> void:
	game = g
	uid = actor_uid
	node = root
	_rig_wheels(model)

# koła: węzły WheelXX z siatkami (extras ccf_parent) przepięte pod osobny węzeł obrotu w miejscu węzła koła
func _rig_wheels(model: Node3D) -> void:
	for wn in ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]:
		var w: Node3D = model.find_child(wn, true, false)
		if w == null:
			wheels.clear()
			return
		var piv := Node3D.new()
		piv.name = "_oa_" + wn
		w.get_parent().add_child(piv)
		piv.global_transform = w.global_transform
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var ex = mi.get_meta("extras") if mi.has_meta("extras") else null
			if ex is Dictionary and String(ex.get("ccf_parent", "")) == wn:
				var gt: Transform3D = mi.global_transform
				mi.get_parent().remove_child(mi)
				piv.add_child(mi)
				mi.global_transform = gt
		wheels.append([piv, piv.transform, wn.begins_with("WheelF")])

func _load() -> void:
	loaded = true
	var d: PackedByteArray = game._game_file("Game\\Missions\\path.dat")
	if d.size() < 8 or d.slice(0, 4).get_string_from_ascii() != "PATH":
		game._log("kosiarka: brak path.dat — stoi")
		return
	var i := 8
	var ppos := PackedByteArray()
	var pdat := PackedByteArray()
	while i + 8 <= d.size():
		var tag := d.slice(i, i + 4).get_string_from_ascii()
		var n := d.decode_u32(i + 4)
		if tag == "PPOS":
			ppos = d.slice(i + 8, i + 8 + n)
		elif tag == "PDAT":
			pdat = d.slice(i + 8, i + 8 + n)
		i += 8 + n
	if ppos.size() < 24:
		return
	p0 = Vector3(ppos.decode_float(0), ppos.decode_float(4), ppos.decode_float(8))
	r0 = Vector3(ppos.decode_float(12), ppos.decode_float(16), ppos.decode_float(20))
	for k in pdat.size() / 12:
		for j in 6:
			data.append(pdat.decode_s16(12 * k + 2 * j))
	pos = p0
	rot = r0
	ok = true
	_apply()

func projectile_collision() -> void:
	if starting or stopping:
		return
	var a: Dictionary = game.actors[uid]
	if not running:
		_play(a, 0x13)
		starting = true
		running = true
	else:
		if game.snd:
			game.snd.actor_stop(a, 0x14)
		_play(a, 0x15)
		stopping = true

func _play(a: Dictionary, id: int) -> void:
	if game.snd:
		game.snd.actor_play(a, OaSound.IA_SAMPLES, OaInteractives.DIRS, id)

func update(dt: float) -> void:
	if dt <= 0.0:
		return
	if not loaded:
		_load()
	if starting:
		speed += dt * 0.5
		if speed > 1.0:
			_play(game.actors[uid], 0x14)
			speed = 1.0
			starting = false
	elif stopping:
		speed -= dt * 0.5
		if speed < 0.0:
			speed = 0.0
			stopping = false
			running = false
	if not (running and ok):
		return
	var f := pow(0.5, dt)
	_playback(dt * speed)
	if wheels.size() == 4:
		var q := [0, 0, 0, 0, 0, 0]
		if cur > 0:
			for j in 6:
				q[j] = data[6 * (cur - 1) + j]
		steer = steer * f + (1.0 - f) * float(q[4]) * 0.0003
		var dz := sqrt(float(q[0] * q[0] + q[1] * q[1] + q[2] * q[2])) * dt * speed * 0.0006
		for k in 4:
			spin[k] = float(spin[k]) - dz
			var w: Array = wheels[k]
			var b: Basis = (w[1] as Transform3D).basis
			# kąt y w układzie rodzica (obrót gry +φ → Godot +φ wokół y), kąt z w układzie węzła (θ → −θ) — interactives.gd
			if w[2]:
				b = Basis(Vector3.UP, steer) * b
			b = b * Basis(Vector3.BACK, -float(spin[k]))
			(w[0] as Node3D).transform = Transform3D(b, (w[1] as Transform3D).origin)
	_apply()

func _playback(dt: float) -> void:
	var rem := PERIOD - t
	t += dt
	while t >= PERIOD:
		pos += vel * rem
		rot += avel * rem
		t -= PERIOD
		dt -= rem
		rem = PERIOD
		if cur < data.size() / 6:
			var b := 6 * cur
			cur += 1
			vel = Vector3(data[b], data[b + 1], data[b + 2]) * (1.0 / PERIOD / 32768.0)
			avel = Vector3(data[b + 3], data[b + 4], data[b + 5]) * (1.0 / PERIOD / 65536.0)
		else:
			for j in 3:
				while rot[j] > PI:
					rot[j] -= TAU
				while rot[j] < -PI:
					rot[j] += TAU
			vel = (p0 - pos) * (1.0 / PERIOD)
			avel = (r0 - rot) * (1.0 / PERIOD)
			cur = 0
			break
	pos += vel * dt
	rot += avel * dt

func _apply() -> void:
	node.global_transform = Transform3D(OaMission.game_basis(rot), OaMission.game_position(pos))
