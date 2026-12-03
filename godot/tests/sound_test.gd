# Test modelu dźwięku (Etap 56): odczyt WAV z archiwum, ścieżki wyszukiwania, CalcVolume i tłumienie odległością.
# Uruchomienie: godot --headless --path . -s res://tests/sound_test.gd -- --game=<katalog gry>
extends SceneTree
var fails := 0
func ok(name: String, cond: bool, info := "") -> void:
	print(("OK    " if cond else "FAIL  ") + name + (": " + info if info != "" else ""))
	if not cond:
		fails += 1
func _init():
	var gd := OS.get_environment("HOME") + "/mnt/Airfix Dogfighter"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="): gd = a.substr(7)
	OaUi.setup(gd, "Polski")
	var s = OaSound.stream("Sound\\Ingame\\Models\\Ac\\enginestart")
	ok("WAV enginestart: 22050 Hz, 16 bit, mono", s != null and s.mix_rate == 22050 and s.format == AudioStreamWAV.FORMAT_16_BITS and not s.stereo, str(s.mix_rate if s else 0))
	var l = OaSound.stream("Sound\\Ingame\\Models\\Ac\\engineon", true)
	ok("pętla: LOOP_FORWARD do końca danych", l != null and l.loop_mode == AudioStreamWAV.LOOP_FORWARD and l.loop_end == l.data.size() / 2)
	ok("ścieżki: AcKomet ma własny engineon", OaSound.find(OaSound.model_dirs("AcKomet", "Ac"), "engineon").contains("AcKomet"))
	ok("ścieżki: AcHurricane → Ac", OaSound.find(OaSound.model_dirs("AcHurricane", "Ac"), "engineon") == "Sound\\Ingame\\Models\\Ac\\engineon")
	ok("ścieżki: GuFireTender ma własny engineon", OaSound.find(OaSound.model_dirs("GuFireTender", "Gu"), "engineon").contains("GuFireTender"))
	ok("CalcVolume(1) = 0 mB", is_equal_approx(OaSound.mb(1.0), 0.0))
	ok("CalcVolume(0.5) = 1000·ln 0.5 = −693 mB", absf(OaSound.mb(0.5) + 693.147) < 0.01, str(OaSound.mb(0.5)))
	ok("CalcVolume(0) = −10000", OaSound.mb(0.0) == -10000.0)
	ok("odległość ≤ rmin — pełna", is_equal_approx(OaSound.distance_mb(0.5, 3.0, 4.0, 30.0), OaSound.mb(0.5)))
	var mid := OaSound.distance_mb(0.5, 17.0, 4.0, 30.0)
	ok("odległość w połowie — liniowo w mB", absf(mid - (-693.147 + (-10000.0 + 693.147) * 0.5)) < 0.01, str(mid))
	ok("odległość > rmax — cisza", OaSound.distance_mb(1.0, 31.0, 4.0, 30.0) == -10000.0)
	# panorama (NfSound::Update 0x10051cd5…, Etap 58): pan = −1000·log2(1 − x²) mB, amplituda kanału przeciwnego
	# 10^(−pan/2000); paner Godota l = 1 − pan
	ok("panorama: źródło na wprost — środek", is_equal_approx(OaSound.pan_value(0.0, 5.0), 0.0))
	var p5 := OaSound.pan_value(0.5, 5.0)
	ok("panorama: x = 0.5 → lewy kanał 10^(−415/2000) ≈ 0.620", absf((1.0 - p5) - pow(10.0, 1000.0 * log(0.75) / log(2.0) / 2000.0)) < 1e-4 and absf(1.0 - p5 - 0.620) < 0.002, str(1.0 - p5))
	ok("panorama: x = −0.5 symetrycznie w lewo", is_equal_approx(OaSound.pan_value(-0.5, 5.0), -p5))
	ok("panorama: z boku — przeciwny kanał wyciszony (10000 mB)", OaSound.pan_value(1.0, 5.0) > 0.9999)
	ok("panorama: odległość ≤ 0.1 — środek", OaSound.pan_value(1.0, 0.05) == 0.0)
	# Etap 96: role próbek broni wyładowczych (eject raz, engine i impact w pętli) i promienie z wywołań [kod]
	var W: Dictionary = OaSound.WEAPON_SOUNDS
	ok("TeslaDischarge — eject 3–10, raz (0x10004f3f)", W["TeslaDischarge"][1] == 3.0 and W["TeslaDischarge"][2] == 10.0 and not W["TeslaDischarge"][4])
	ok("teslafire — engine 2–8, pętla (0x10004fa9)", W["TeslaFire"][0] == "teslafire" and W["TeslaFire"][1] == 2.0 and W["TeslaFire"][2] == 8.0 and W["TeslaFire"][4])
	ok("particlefire — engine 10–15, pętla (0x10006685)", W["ParticleFire"][1] == 10.0 and W["ParticleFire"][2] == 15.0 and W["ParticleFire"][4])
	ok("particlehit — impact 3–10, pętla (0x10005f35)", W["ParticleHit"][1] == 3.0 and W["ParticleHit"][2] == 10.0 and W["ParticleHit"][4])
	for k in ["TeslaDischarge", "TeslaFire", "ParticleDischarge", "ParticleFire", "ParticleHit", "CannonGround", "MGunGround"]:
		ok("próbka %s w archiwum" % W[k][0], OaSound.find(OaSound.WEAPON_DIRS, String(W[k][0])) != "")
	print("WYNIK: %d błędów" % fails)
	quit()
