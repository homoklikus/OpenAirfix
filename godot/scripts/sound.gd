# OpenAirfix — dźwięk i muzyka (Etap 56). Model z AfEngine.dll / *.type [kod, adresy przy funkcjach]:
#  * próbki: Sound\… z archiwów gry (WAV PCM, NfSampleBank::AddSample — szukanie po kolejnych ścieżkach wyszukiwania);
#  * głośność: NfSoundDevice::CalcVolume (0x100509b0) — mB = 1000·ln(v), obcięte do −10000…0;
#  * odległość (NfSound::Update 0x10051b30, tryb programowy): d ≤ rmin → mB(v); rmin < d ≤ rmax → liniowo w mB
#    od mB(v) do −10000; d > rmax → cisza; wysokość: częstotliwość = pitch·częstotliwość próbki (< 100 Hz → pauza);
#  * dźwięki aktorów AfActorSample (ctor 0x100258b0: nazwa, id, rmin, rmax, pętla, głośność, d1, d2, …, pitch)
#    i AfActorSound::Update (0x10025b70): głośność = param0 · narastanie (t/d1) albo wygaszanie (1 − t/d2 po Stop)
#    · głośność próbki, wysokość = param1 · pitch próbki; PlaySound tworzy nowy egzemplarz (0x10026cb0),
#    StopSound (0x10025d20) zaczyna wygaszanie, SetSoundParam 0 = głośność, 1 = wysokość (0x10025a90).
#  * panorama (NfSound::Update 0x10051cd5…0x10051d84): x = kierunek do źródła · oś prawa słuchacza,
#    pan = −1000·log2(1 − x²) mB (najwyżej 10000) ze znakiem x, przy odległości ≤ 0.1 — 0; DirectSound SetPan
#    wycisza kanał przeciwny: amplituda = 10^(−pan/2000) = (1 − x²)^(½·log2 10). Etap 58: odtworzone dokładnie
#    na szynach z AudioEffectPanner (l = 1 − pan, r = 1 + pan), po jednej na głos z puli PAN_BUSES.
class_name OaSound
extends Node

static var _streams := {}          # ścieżka (małe litery) → AudioStreamWAV albo null
static var _loops := {}            # ścieżka → kopia z pętlą
static var sfx_volume := 1.0
static var music_volume := 0.8
static var log_enabled := false
static var instance: OaSound

var voices: Array = []             # aktywne głosy 3D i 2D
const PAN_BUSES := 32
static var _pan_free: Array = []   # wolne szyny panoramy (nazwy)
var listener: Node3D               # zwykle kamera

# ---------------------------------------------------------------- definicje próbek aktorów [kod]
# [nazwa, id ACTORSAMPLE, rmin, rmax, pętla, głośność, d1, d2, pitch]
const AC_SAMPLES := {   # AirCraft.type 0x10001a5d…0x10001ba0; ścieżki: Sound\Ingame\Models\<typ>, potem …\Ac
	29: ["enginestart", 4.0, 30.0, false, 0.5, 0.0, 0.8, 1.0],
	30: ["enginestop", 4.0, 30.0, false, 0.5, 0.0, 0.0, 1.0],
	26: ["engineon", 4.0, 30.0, true, 0.5, 0.5, 0.5, 1.0],
	27: ["engineidle", 4.0, 30.0, true, 0.5, 0.5, 0.5, 1.0],
	28: ["engineturn", 4.0, 30.0, true, 0.5, 0.0, 0.0, 1.0],
	32: ["enginedive", 4.0, 30.0, true, 0.5, 0.0, 0.0, 1.0],
}
const GU_SAMPLES := {26: ["engineon", 1.0, 15.0, true, 0.5, 1.0, 1.0, 1.0]}     # GroundUnit.type 0x100016bd
const WU_SAMPLES := {26: ["engineon", 0.5, 15.0, true, 1.0, 0.0, 0.0, 1.0]}     # WaterUnit.type 0x10002d38
const IA_SAMPLES := {   # AfEngine (typy interaktywne), Sound\Ingame\Interactives; tłuczki — Sound\Ingame\Breakables
	1: ["lightswitch", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 3: ["breakglass", 5.0, 40.0, false, 1.0, 0.0, 0.0, 1.0],
	4: ["door", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 5: ["dooropen", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0],
	6: ["doorclose", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 7: ["curtaindown", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0],
	8: ["curtainup", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 9: ["hatchopen", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0],
	10: ["elevatoralarm", 25.0, 35.0, true, 1.0, 0.0, 0.0, 1.0], 11: ["elevatorfall", 25.0, 35.0, false, 1.0, 0.0, 0.0, 1.0],
	12: ["elevatorsmash", 25.0, 35.0, false, 1.0, 0.0, 0.0, 1.0], 13: ["elevatoron", 25.0, 35.0, false, 1.0, 0.0, 0.0, 1.0],
	14: ["metalsqueek", 15.0, 30.0, false, 1.0, 0.0, 0.0, 1.0], 15: ["treethud", 20.0, 30.0, false, 1.0, 0.0, 0.0, 1.0],
	16: ["waterin", 7.0, 30.0, true, 0.7, 2.0, 4.0, 1.0], 17: ["waterout", 7.0, 30.0, true, 0.7, 2.0, 2.0, 1.0],
	18: ["knobturn", 7.0, 30.0, false, 1.0, 0.0, 0.0, 1.0],
	19: ["lawnmoverstart", 15.0, 40.0, false, 1.0, 0.0, 0.0, 1.0], 20: ["lawnmoveron", 15.0, 40.0, true, 1.0, 1.0, 1.0, 1.0],
	21: ["lawnmoverstop", 15.0, 40.0, false, 1.0, 0.0, 0.0, 1.0],
	22: ["glass", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 23: ["stone", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0],
	24: ["pottery", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0], 25: ["porcelain", 15.0, 25.0, false, 1.0, 0.0, 0.0, 1.0],
}
# Strzały i pociski (Projectiles.type): [próbka, rmin, rmax, głośność, pętla]; %d = poziom techniki + 1 — konstruktor
# typu efektu amunicji (0x10003200…0x10003233): +0x20 = poziom + 1 dla 0…4, inaczej 1; sprintf „machinegun%d”, +0x20
# (0x100032b0…0x100032be) [kod, Etap 257]
const WEAPON_SOUNDS := {
	"MGun": ["machinegun%d", 4.0, 14.0, 0.8, false],          # 0x100033db
	"MGunGround": ["machinegunground", 4.0, 14.0, 0.8, false],
	"Cannon": ["cannon%d", 17.0, 28.0, 0.8, false],           # 0x10002640
	"CannonGround": ["cannonground", 17.0, 28.0, 0.8, false],
	"CannonTravel": ["cannontravel", 3.0, 10.0, 0.5, true],   # 0x100026ab
	"Rocket": ["rocket%d", 6.0, 20.0, 0.7, false],            # 0x1000204d
	"RocketTravel": ["rockettravel", 3.0, 10.0, 0.5, true],   # 0x100020be
	"Bomb": ["bombdetach", 3.0, 10.0, 0.8, false],            # 0x10003884
	"BombFall": ["bombfall", 0.2, 1.5, 0.6, true],            # 0x100038f3
	"ParaMine": ["bombdetach", 3.0, 10.0, 0.8, false],        # 0x10006920
	"MineTrigger": ["minetrigger", 6.0, 10.0, 0.8, false],    # 0x10006987
	"Missile": ["rocket%d", 6.0, 20.0, 0.7, false],
	"ABomb": ["bombdetach", 3.0, 10.0, 0.8, false],
	# Etap 96 [kod]: próbki typów TeslaCoilAmmoFx / ParticleAmmoFx (konstruktory 0x10003b4d…, 0x1000527d…) i ich
	# role z komunikatów błędów: „eject” (+0x8) — TeslaDischarge / ParticleDischarge, „engine” (+0xc) — TeslaFire /
	# ParticleFire, „impact” (+0x1c) — ParticleHit. Odtwarzanie: eject raz (Play(0)), engine i impact w pętli
	# (Play(1)): 0x10004f3f (+0x8, 3–10), 0x10004fa9 (+0xc, 2–8), 0x10006615 (+0x8, 3–10), 0x10006685 (+0xc, 10–15),
	# 0x10005f35 (+0x1c, 3–10). Do Etapu 95 port miał role i promienie zamienione.
	"TeslaDischarge": ["TeslaDischarge", 3.0, 10.0, 1.0, false],   # 0x10004f3f
	"TeslaFire": ["teslafire", 2.0, 8.0, 1.0, true],               # 0x10004fa9
	"ParticleDischarge": ["particledischarge", 3.0, 10.0, 1.0, false],   # 0x10006615
	"ParticleFire": ["particlefire", 10.0, 15.0, 1.0, true],       # 0x10006685
	"ParticleHit": ["particlehit", 3.0, 10.0, 1.0, true],          # 0x10005f35
}
const WEAPON_DIRS := ["Sound\\Ingame\\Weapons\\Standard", "Sound\\Ingame\\Weapons\\Special", "Sound\\Ingame\\Effects"]

# ---------------------------------------------------------------- próbki

static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://openairfix.cfg") == OK:
		sfx_volume = float(cfg.get_value("dzwiek", "efekty", 1.0))
		music_volume = float(cfg.get_value("dzwiek", "muzyka", 0.8))
	log_enabled = OS.has_environment("OA_SOUND_LOG")
	_bus("SFX", sfx_volume)
	_bus("Music", music_volume)

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://openairfix.cfg")
	cfg.set_value("dzwiek", "efekty", sfx_volume)
	cfg.set_value("dzwiek", "muzyka", music_volume)
	cfg.save("user://openairfix.cfg")
	_bus("SFX", sfx_volume)
	_bus("Music", music_volume)

static func _bus(name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)

# WAV z archiwum gry: RIFF/fmt/data, PCM 8/16 bit, mono/stereo (docs/FILE_FORMATS.md) [kod formatu: standard]
static func stream(path: String, loop := false) -> AudioStreamWAV:
	if not path.to_lower().ends_with(".wav"):
		path += ".wav"
	var key := path.to_lower()
	if not _streams.has(key):
		# Etap 290 (E8): własne dźwięki Rozszerzonej (assets/rozszerzenie/dzwieki) — plik z projektu [rozszerzenie]
		if path.begins_with("res://"):
			var fp := path.replace("\\", "/")
			_streams[key] = _parse_wav(FileAccess.get_file_as_bytes(fp)) if FileAccess.file_exists(fp) else null
		else:
			_streams[key] = _parse_wav(OaUi.read(path))
	var s: AudioStreamWAV = _streams[key]
	if s == null or not loop:
		return s
	if not _loops.has(key):
		var l: AudioStreamWAV = s.duplicate()
		l.loop_mode = AudioStreamWAV.LOOP_FORWARD
		l.loop_begin = 0
		var bpf := (2 if l.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if l.stereo else 1)
		l.loop_end = l.data.size() / bpf
		_loops[key] = l
	return _loops[key]

static func _parse_wav(d: PackedByteArray) -> AudioStreamWAV:
	if d.size() < 44 or d.slice(0, 4).get_string_from_ascii() != "RIFF" or d.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var p := 12
	var ch := 1
	var rate := 22050
	var bits := 16
	var data := PackedByteArray()
	while p + 8 <= d.size():
		var id := d.slice(p, p + 4).get_string_from_ascii()
		var n := d.decode_u32(p + 4)
		if id == "fmt ":
			ch = d.decode_u16(p + 10)
			rate = d.decode_u32(p + 12)
			bits = d.decode_u16(p + 22)
		elif id == "data":
			data = d.slice(p + 8, min(p + 8 + n, d.size()))
		p += 8 + n + (n & 1)
	if data.is_empty():
		return null
	var s := AudioStreamWAV.new()
	s.mix_rate = rate
	s.stereo = ch == 2
	if bits == 8:
		# PCM 8 bit WAV jest bez znaku, Godot oczekuje ze znakiem
		for i in data.size():
			data[i] = (data[i] + 128) & 0xff
		s.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		s.format = AudioStreamWAV.FORMAT_16_BITS
	s.data = data
	return s

# Ścieżki wyszukiwania NfSampleBank: pierwsza, w której jest plik
static func find(dirs: Array, name: String) -> String:
	for dd in dirs:
		var p: String = String(dd) + "\\" + name
		if stream(p) != null:
			return p
	return ""

# ---------------------------------------------------------------- model głośności [kod]

static func mb(v: float) -> float:
	if v <= 0.0:
		return -10000.0
	return clamp(1000.0 * log(v), -10000.0, 0.0)

static func distance_mb(v: float, d: float, rmin: float, rmax: float) -> float:
	var c := mb(v)
	if d <= rmin:
		return c
	if d <= rmax:
		return c + (-10000.0 - c) * (d - rmin) / max(rmax - rmin, 1e-6)
	return -10000.0

# ---------------------------------------------------------------- głosy

func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	_setup_pan_buses()

static func _setup_pan_buses() -> void:
	if AudioServer.get_bus_index("SfxPan0") >= 0:
		return
	_pan_free.clear()
	for k in PAN_BUSES:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		var nm := "SfxPan%d" % k
		AudioServer.set_bus_name(i, nm)
		AudioServer.set_bus_send(i, "SFX")
		AudioServer.add_bus_effect(i, AudioEffectPanner.new())
		_pan_free.append(nm)

# wartość panera Godota z panoramy oryginału (x — cosinus kąta do osi prawej słuchacza)
static func pan_value(x: float, dist: float) -> float:
	if dist <= 0.1:
		return 0.0
	var pmb: float = minf(-1000.0 * log(maxf(1.0 - x * x, 1e-12)) / log(2.0), 10000.0)
	var amp := pow(10.0, -pmb / 2000.0)
	return (1.0 - amp) if x > 0.0 else -(1.0 - amp)

func _exit_tree() -> void:
	if instance == self:
		instance = null

# Zamknięcie programu (wycieki ObjectDB, poprawka po Etapie 64): odtwarzacze zatrzymane i odłączone od strumieni,
# żeby wątek dźwięku zwolnił swoje AudioStreamPlayback przed wyjściem, oraz wyczyszczone statyczne pamięci
# podręczne strumieni (zmienne statyczne skryptu żyją dłużej niż sprawdzenie ObjectDB). [projekt własny]
static func shutdown(tree: SceneTree) -> void:
	if tree and tree.root:
		for pl in tree.root.find_children("*", "AudioStreamPlayer", true, false):
			(pl as AudioStreamPlayer).stop()
			(pl as AudioStreamPlayer).stream = null
	if instance:
		instance.voices.clear()
	_streams.clear()
	_loops.clear()
	instance = null

# głos 2D (NfSample::Play2DSound 0x10051700: głośność, wysokość, pętla) — bez położenia
func play2d(path: String, vol := 1.0, pitch := 1.0) -> Dictionary:
	var s := stream(path)
	if s == null:
		return {}
	var pl := AudioStreamPlayer.new()
	pl.stream = s
	pl.bus = "SFX"
	pl.volume_db = mb(vol) / 100.0
	pl.pitch_scale = max(pitch, 0.01)
	add_child(pl)
	pl.play()
	var v := {"p2": pl, "loop": false, "path": path}
	voices.append(v)
	_log("2D %s vol %.2f pitch %.2f" % [path, vol, pitch])
	return v

# głos 3D: na węźle (porusza się z aktorem) albo w punkcie
func play3d(path: String, at, rmin: float, rmax: float, vol := 1.0, pitch := 1.0, loop := false, d1 := 0.0, d2 := 0.0) -> Dictionary:
	var s := stream(path, loop)
	if s == null:
		return {}
	var pl := AudioStreamPlayer.new()
	pl.stream = s
	var bus := "SFX"
	if not _pan_free.is_empty():
		bus = _pan_free.pop_back()
	pl.bus = bus
	add_child(pl)
	var v := {"p3": pl, "node": at if at is Node3D else null, "pos": at if at is Vector3 else Vector3(),
		"rmin": rmin, "rmax": rmax, "vol": vol, "pitch": pitch, "pvol": 1.0, "ppitch": 1.0,
		"loop": loop, "d1": d1, "d2": d2, "t": 0.0, "fadein": d1 > 0.0, "stopping": false, "path": path, "id": -1,
		"bus": bus}
	_place(v)
	_apply(v)
	pl.play()
	voices.append(v)
	_log("3D %s r %.1f…%.1f vol %.2f pitch %.2f%s" % [path, rmin, rmax, vol, pitch, " pętla" if loop else ""])
	return v

func stop(v: Dictionary) -> void:
	if v.is_empty():
		return
	if v.has("p3") and float(v.get("d2", 0.0)) > 0.0 and not v["stopping"]:
		v["stopping"] = true
		v["fadein"] = false
		v["t"] = 0.0
		return
	_free(v)

func _free(v: Dictionary) -> void:
	for k in ["p2", "p3"]:
		if v.has(k) and is_instance_valid(v[k]):
			v[k].queue_free()
	var b := String(v.get("bus", "SFX"))
	if b != "SFX" and not b in _pan_free:
		_pan_free.append(b)
	v["bus"] = "SFX"
	voices.erase(v)

func _place(v: Dictionary) -> void:
	var n = v.get("node")
	if n != null and is_instance_valid(n):
		v["pos"] = n.global_position

func _listener_pos() -> Vector3:
	if listener and is_instance_valid(listener):
		return listener.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3()

func _apply(v: Dictionary) -> void:
	var f := 1.0
	if v["fadein"] and v["d1"] > 0.0:
		if v["t"] > v["d1"]:
			v["fadein"] = false
		else:
			f = v["t"] / v["d1"]
	if v["stopping"]:
		f = 1.0 - v["t"] / max(v["d2"], 1e-6)
	var vol: float = clamp(float(v["pvol"]) * f * float(v["vol"]), 0.0, 1.0)
	var d := _listener_pos().distance_to(v["pos"])
	var m := distance_mb(vol, d, v["rmin"], v["rmax"])
	var pl: AudioStreamPlayer = v["p3"]
	pl.volume_db = m / 100.0
	var bi := AudioServer.get_bus_index(String(v.get("bus", "SFX")))
	if bi >= 0 and String(v["bus"]) != "SFX":
		var rgt := Vector3.RIGHT
		var lp := _listener_pos()
		if listener and is_instance_valid(listener):
			rgt = listener.global_transform.basis.x.normalized()
		else:
			var cam := get_viewport().get_camera_3d()
			if cam:
				rgt = cam.global_transform.basis.x.normalized()
		var dv: Vector3 = Vector3(v["pos"]) - lp
		var x := dv.normalized().dot(rgt) if d > 1e-9 else 0.0
		(AudioServer.get_bus_effect(bi, 0) as AudioEffectPanner).pan = pan_value(x, d)
	var pitch: float = float(v["ppitch"]) * float(v["pitch"])
	var s: AudioStreamWAV = pl.stream
	pl.stream_paused = pitch * float(s.mix_rate) < 100.0
	pl.pitch_scale = clamp(pitch, 0.01, 4.0)

func _process(dt: float) -> void:
	for i in range(voices.size() - 1, -1, -1):
		var v: Dictionary = voices[i]
		if v.has("p2"):
			if not is_instance_valid(v["p2"]) or not v["p2"].playing:
				_free(v)
			continue
		if not is_instance_valid(v["p3"]):
			voices.remove_at(i)
			continue
		v["t"] += dt
		if v["stopping"] and v["t"] > v["d2"]:
			_free(v)
			continue
		var n = v.get("node")
		if n != null and not is_instance_valid(n):
			v["node"] = null
			if v["loop"]:          # aktor usunięty — dźwięk w pętli (silnik, lot pocisku) kończy się
				stop(v)
		_place(v)
		_apply(v)
		if not v["loop"] and not v["p3"].playing and not v["p3"].stream_paused:
			_free(v)

func _log(s: String) -> void:
	if log_enabled:
		print("DŹWIĘK: ", s)

# ---------------------------------------------------------------- dźwięki aktorów (AfActorSample)

# defs: słownik id → definicja; dirs: ścieżki wyszukiwania typu
func actor_play(a: Dictionary, defs: Dictionary, dirs: Array, id: int) -> void:
	if not defs.has(id):
		return
	var d: Array = defs[id]
	var path := find(dirs, d[0])
	if path == "":
		return
	var v := play3d(path, a["node"], d[1], d[2], d[4], d[7], d[3], d[5], d[6])
	if v.is_empty():
		return
	v["id"] = id
	v["actor"] = a["uid"]
	var pr: Dictionary = a.get("_snd_param", {})
	if pr.has(id):
		v["pvol"] = pr[id][0]
		v["ppitch"] = pr[id][1]

func actor_stop(a: Dictionary, id: int) -> void:
	for v in voices.duplicate():
		if v.get("actor", -1) == a["uid"] and v["id"] == id:
			stop(v)

func actor_stop_all(uid: int) -> void:
	for v in voices.duplicate():
		if v.get("actor", -1) == uid:
			_free(v)

# SetSoundParam (0 = głośność, 1 = wysokość) — działa na istniejące egzemplarze; nowe startują od 1
func actor_param(a: Dictionary, id: int, param: int, value: float) -> void:
	for v in voices:
		if v.get("actor", -1) == a["uid"] and v["id"] == id:
			v["pvol" if param == 0 else "ppitch"] = value

func actor_playing(a: Dictionary, id: int) -> bool:
	for v in voices:
		if v.get("actor", -1) == a["uid"] and v["id"] == id and not v["stopping"]:
			return true
	return false

static func model_dirs(type: String, generic: String) -> Array:
	if OaExtAircraft.has(type):   # Etap 290 (E8): najpierw własne dźwięki maszyny, potem wspólne samolotów gry
		return ["res://assets/rozszerzenie/dzwieki/" + type, "Sound\\Ingame\\Models\\" + generic]
	return ["Sound\\Ingame\\Models\\" + type, "Sound\\Ingame\\Models\\" + generic]

# Silnik samolotu (AirCraft.type 0x10003626…0x10003997, co 4 kroki fizyki) [kod]:
#  zgaszenie (obroty < 0.001 przy pracy/rozruchu) → stop 29, 28, 26, 27, start 30 (enginestop);
#  ruszenie obrotów → 29 (enginestart); po 4 s rozruchu → stop 29, start 27, 26, 28;
#  wrak (zdrowie ≤ 0): 32 (enginedive), wysokość 1, głośność clamp(−0.15·vy − 0.2, 0, 1); inaczej stop 32;
#  s = |v|·(0.2·rpm + 0.3) + rpm; engineon: wysokość 0.2·s + 1, głośność min(s, 1); engineturn: wysokość jak on,
#  głośność |+0x558|·min(s, 1); engineidle: wysokość 0.5·s + 1, głośność max(1 − s, 0).
func update_aircraft(a: Dictionary) -> void:
	var ac = a.get("node")
	if not (ac is OaAircraft) or not is_instance_valid(ac):
		return
	var dirs := model_dirs(String(a.get("type", "")), "Ac")
	var st: Dictionary = a.get("_snd", {})
	var was_run: bool = st.get("run", false)
	var was_start: bool = st.get("start", false)
	var run: bool = ac.is_engine_running()
	var start: bool = ac.is_engine_starting()
	if (was_run or was_start) and not run and not start:
		for id in [29, 28, 26, 27]:
			actor_stop(a, id)
		actor_play(a, AC_SAMPLES, dirs, 30)
	elif not was_run and not was_start and start:
		actor_play(a, AC_SAMPLES, dirs, 29)
	elif not was_run and run:
		actor_stop(a, 29)
		for id in [27, 26, 28]:
			actor_play(a, AC_SAMPLES, dirs, id)
	st["run"] = run
	st["start"] = start
	var vel: Vector3 = ac.get_velocity()
	var pr: Dictionary = a.get("_snd_param", {})
	if float(a.get("health", 1.0)) <= 0.0:
		if not st.get("dive", false):
			actor_play(a, AC_SAMPLES, dirs, 32)
			st["dive"] = true
		var dv: float = clamp(vel.y * -0.15 - 0.2, 0.0, 1.0)
		pr[32] = [dv, 1.0]
		actor_param(a, 32, 1, 1.0)
		actor_param(a, 32, 0, dv)
	elif st.get("dive", false):
		actor_stop(a, 32)
		st["dive"] = false
	var rpm: float = ac.get_rpm()
	var s := vel.length() * (rpm * 0.2 + 0.3) + rpm
	var v: float = s if s < 0.0 else min(s, 1.0)
	var p_on := s * 0.2 + 1.0
	var turn := absf(ac.get_slip()) * v
	pr[26] = [v, p_on]
	pr[28] = [turn, p_on]
	pr[27] = [max(1.0 - s, 0.0), s * 0.5 + 1.0]
	for id in [26, 28, 27]:
		actor_param(a, id, 1, pr[id][1])
		actor_param(a, id, 0, pr[id][0])
	a["_snd_param"] = pr
	a["_snd"] = st

# Pojazd naziemny (GroundUnit.type 0x10001a5f…0x10001b58) [kod]: s = (0.5·|v| + 0.6)·|przepustnica +0x444|;
# s ≥ 0.001 → engineon (raz), s < 0.001 → stop; głośność clamp(0.8·s, 0, 1), wysokość głośność + 0.7.
# Pływający (WaterUnit.type 0x1000404b…) — gra stale, wysokość clamp(0.8·s, 0, 1) + 0.7.
func update_vehicle(a: Dictionary, throttle: float, water := false) -> void:
	var n = a.get("node")
	if not (n is Node3D) or not is_instance_valid(n):
		return
	var st: Dictionary = a.get("_snd", {})
	var prev: Vector3 = st.get("p", n.global_position)
	var dt: float = max(get_process_delta_time(), 1e-3)
	var vel: Vector3 = (n.global_position - prev) / dt
	st["p"] = n.global_position
	var s: float = (vel.length() * 0.5 + 0.6) * absf(throttle)
	var defs := WU_SAMPLES if water else GU_SAMPLES
	var dirs := model_dirs(String(a.get("type", "")), "Wu" if water else "Gu")
	var on: bool = st.get("on", false)
	if (water or s >= 0.001) and not on:
		actor_play(a, defs, dirs, 26)
		on = true
	elif not water and s < 0.001 and on:
		actor_stop(a, 26)
		on = false
	st["on"] = on
	var v: float = clamp(s * 0.8, 0.0, 1.0)
	var pr: Dictionary = a.get("_snd_param", {})
	pr[26] = [1.0 if water else v, v + 0.7]
	if not water:
		actor_param(a, 26, 0, v)
	actor_param(a, 26, 1, v + 0.7)
	a["_snd_param"] = pr
	a["_snd"] = st

# Strzał / pocisk (Projectiles.type): CreateSound, SetPosition, SetRadius, SetVolume, Play [kod]
func weapon(kind: String, at, tech := 0) -> Dictionary:
	if not WEAPON_SOUNDS.has(kind):
		return {}
	var w: Array = WEAPON_SOUNDS[kind]
	var name: String = String(w[0])
	if name.contains("%d"):
		name = name % (clamp(tech, 0, 4) + 1)
	var path := find(WEAPON_DIRS, name)
	if path == "":
		return {}
	return play3d(path, at, w[1], w[2], w[3], 1.0, w[4])

# Wybuch (AfFX.type) [kod]: FxExplosion/FxExplosionAnim/FxUwExplosionAnim (0x100035ff, 0x10006c0c, 0x10007c25):
# Xplo1, rmin = 2R, rmax = 32R, głośność 1, wysokość 1.1 − 0.15R; FxABombExplosion (0x10005367): Abomb,
# wysokość 1.2 − 0.2R; R = promień efektu (+0xac).
func explosion(p: Vector3, r: float, abomb := false) -> void:
	var path := "Sound\\Ingame\\Effects\\" + ("Abomb" if abomb else "Xplo1")
	play3d(path, p, 2.0 * r, 32.0 * r, 1.0, (1.2 - 0.2 * r) if abomb else (1.1 - 0.15 * r))

# FxRicochet (AfFX.type) [kod]: tworzy go tylko pocisk karabinu trafiający świat (Projectiles 0x1000b44c) ze
# zdarzeniami 0xa0 = 1.0 (R, +0xac — 0x1000183d), 0xa2 = 0.2 (+0xa0), 0xb6 = materiał wielokąta (+0xc8 — 0x10001806).
# Start (0x1000bfe0): materiał 15 → próbka +0x74 + 4·(−trunc(−rand/32767)) — ImpactWater, ImpactWater2 tylko przy
# rand() = 32767; inny → +0x60 + 4·(−trunc(−4·rand/32767)) — Rico1…Rico4 (Rico5 nieosiągalny przez obcięcie _ftol).
# Dźwięk gra tylko gdy rand() > 0x4000 (≈ 50 %), rmin = R, rmax = 10·R, głośność 1, wysokość 0.8 + 0.5·rand
# (0x1000c48d…0x1000c52b).
func ricochet(p: Vector3, water := false) -> void:
	if OaRand.rand() <= 0x4000:
		return
	var path := ""
	if water:
		path = "Sound\\Ingame\\Effects\\ImpactWater2" if OaRand.rand() == 32767 else "Sound\\Ingame\\Effects\\ImpactWater"
	else:
		# Rico1…Rico5: indeks 0x18 − int(rand·(−4)/32767), Rico5 tylko przy rand = 32767 (FxRicochet 0x1000c024) [kod]
		path = "Sound\\Ingame\\Effects\\Rico%d" % (1 + int(4.0 * float(OaRand.rand()) / 32767.0))
	play3d(path, p, 1.0, 10.0, 1.0, 0.8 + 0.5 * float(OaRand.rand()) / 32767.0)

# ---------------------------------------------------------------- muzyka (płyta CD w oryginale)
# Dogfighter.exe: „cd_play 2” — ekran 0x409560 (menu główne: ShowMouseCursor 0x409618, podpowiedzi 0x408e49…) [kod], „cd_play 4” — 0x402000
# (wybór misji; ścieżka gra dalej w misji, bo NfMain::CdNotify 0x10048570 powtarza bieżącą), „cd_play 5” —
# okno wygranej (tekst 529), „cd_play 6” — przegranej (530), „cd_play 3” — edytor domu i inne ekrany [kod wywołań].
# Plików CD nie ma w instalacji: OpenAirfix szuka zgranych ścieżek trackNN.(ogg|mp3|wav) w katalogach niżej.
static var music_track := 0

static func music_dirs() -> Array:
	var r := []
	if OS.has_environment("OA_MUSIC"):
		r.append(OS.get_environment("OA_MUSIC"))
	r.append("user://music")
	r.append(ProjectSettings.globalize_path("res://").path_join("../work/music"))
	if OaUi.game_dir != "":
		r.append(OaUi.game_dir.path_join("Music"))
		r.append(OaUi.game_dir.path_join("music"))
	return r

static func _music_file(track: int) -> String:
	for d in music_dirs():
		for nm in ["track%02d" % track, "Track%02d" % track, "%02d" % track, "track%d" % track]:
			for ext in ["ogg", "mp3", "wav"]:
				var p := String(d).path_join(nm + "." + ext)
				if FileAccess.file_exists(p):
					return p
	return ""

static func music(tree: SceneTree, track: int) -> void:
	if track == music_track:
		return
	music_track = track
	var pl: AudioStreamPlayer = tree.root.get_node_or_null("OaMusic")
	if pl == null:
		pl = AudioStreamPlayer.new()
		pl.name = "OaMusic"
		pl.bus = "Music"
		pl.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(pl)
		pl.finished.connect(func(): pl.play())    # CdNotify: po końcu ścieżki gra ją od nowa
	var f := _music_file(track)
	if log_enabled:
		print("DŹWIĘK: muzyka ścieżka %d → %s" % [track, f if f != "" else "(brak pliku)"])
	if f == "":
		pl.stop()
		return
	var s: AudioStream = null
	match f.get_extension().to_lower():
		"ogg": s = AudioStreamOggVorbis.load_from_file(f)
		"mp3":
			var m := AudioStreamMP3.new()
			m.data = FileAccess.get_file_as_bytes(f)
			s = m
		"wav": s = AudioStreamWAV.load_from_file(f)
	pl.stream = s
	if pl.is_inside_tree():
		pl.play()
	else:
		pl.ready.connect(func(): pl.play(), CONNECT_ONE_SHOT)
