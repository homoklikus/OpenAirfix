class_name OaLevelGen
extends RefCounted
# Etap 285 (E7) [rozszerzenie]: generator poziomów pojedynku z istniejących zasobów gry.
#
# Wynik to zwykły poziom użytkownika edytora domu (.level + .afs w user://Save/Levels, OaHouseLevel.save) — gra go
# wczytuje jak poziomy z User\Save\Levels (pojedynek bez sieci, serwer gry sieciowej; klienci pobierają plik
# z serwera jak w Etapie 210). Świat: jeden z domów pojedynku Game\Worlds\Dogfights\df_1…9.
#
# Miejsca wybierane na geometrii kolizji pokoi (converted/collision/df_N.json: statyczne BSP pokoju + obiekty
# z kolizją, współrzędne Godota). Promienie przez PhysicsServer3D (osobna przestrzeń, kształty trójkątów):
#   - punkt na poziomym trójkącie (|n.y| > 0.85), 0.05 nad nim;
#   - „wnętrze”: promień w górę trafia (sufit) i co najmniej 6 z 8 promieni poziomych (60 j.) trafia ściany;
#   - wolne miejsce: promień w górę ≥ prześwit, 8 promieni poziomych na dwóch wysokościach bez przeszkody ≥ promień
#     wolny (miejsce startu 1.2 j., znajdźka 0.6 j., obiekt 0.3 j.);
#   - odstęp od już wybranych miejsc (start 4 j., reszta 1.5 j.).
# Rozstawienie (wszystko z katalogu obiektów, którego używają poziomy z gry):
#   - HeYellow — miejsca startu (AddStartPos), 4–6;
#   - Pu* — znajdźki (SpawnPickup), 8–14, 0.3–2.5 j. nad podłogą (znajdźki nie spadają — GRAV 0, Etap 119);
#   - Ia* — przedmioty do rozbicia na podłogach i meblach, 3–8;
#   - trudność ≥ 1: działka i stanowiska Gu* (AI), trudność 2: samoloty AI Ac* bez drużyny.
# Losowanie: RandomNumberGenerator z ziarnem (ten sam świat i ziarno → ten sam poziom); ciąg rozgrywki (OaRand) nietknięty.

const WORLD_DIR := "Game\\Worlds\\Dogfights\\"
const PICKUPS := ["PuAmmo", "PuRepairs", "PuFuel", "PuRocket", "PuHmissile", "PuCannon", "PuParticlebeam",
	"PuTeslacoil", "PuParamine", "PuAbomb", "PuCross10", "PuStar10"]
const BREAKABLES := ["IaBlackVase1", "IaBlackVase2", "IaPerfumeBottle", "IaWhiskeyBottle", "IaWhitePot", "IaEarthPot",
	"IaFlowerVase", "IaGreenVase", "IaBrownUrn", "IaFruitBowl", "IaBeerGlass", "IaTrophy", "IaBottleVase"]
const GROUND := ["GuM20AA", "GuGunEmplacement", "GuSWS43"]
const AIRCRAFT := ["AcMustang", "AcBf109", "AcSpitfire", "AcFw190", "AcZero", "AcHurricane", "AcHoverfly", "AcKolibri", "AcF16"]   # Etap 290: + śmigłowiec

var rng := RandomNumberGenerator.new()
var _space := RID()
var _bodies: Array = []
var _shapes: Array = []
var _rooms: Array = []        # nazwy pokoi (kolejność json)
var _floors: Array = []       # pokój → PackedVector3Array trójkątów poziomych (po 3 wierzchołki)
# Etap 295: konstrukcje pokoi Rozszerzonej (kratownice, klosze lamp, pnie palm) — przeszkoda, ale nie podłoga
# (w danych kolizji gry powierzchnia 11 nie występuje — pomiar Etapu 295)
const NO_FLOOR_SURFACE := 11
var _waters := PackedVector3Array()   # Etap 294: trójkąty wody (powierzchnia 15) — miejsca nie na wodzie ani pod nią
var _picked: Array = []       # położenia Godota już wybranych miejsc
var _model_n := 1             # numer kolejnego modelu (nazwy modelN jak edytor)
var _avoid: Array = []        # [położenie Godota, najmniejsza odległość] — np. wrogowie z dala od startu (Etap 286)
var log_lines: Array = []

static func _world_file(world: String) -> String:
	return world if OaCompositeWorld.is_composite(world) else WORLD_DIR + world + ".world"

# Etap 287 (E7 część 3): dom złożony z pokoi domów gry (OaCompositeWorld) — zwraca ścieżkę świata albo ""
# Etap 294 (E9): mode 0 — dom z pokoi gry, 1 — sam basen (OaCompositeWorld.compose_single), 2 — dom z basenem
const MODE_HOUSE := 0
const MODE_POOL := 1
const MODE_HOUSE_POOL := 2
const MODE_POOL2 := 3          # Etap 295: basen tropikalny (pool_hall2)
const MODE_HOUSE_POOL2 := 4
func compose_world(seed_value: int, difficulty: int, name: String, mode := MODE_HOUSE) -> String:
	var cw := OaCompositeWorld.new()
	var d := {}
	var pool_room := "pool_hall2" if mode in [MODE_POOL2, MODE_HOUSE_POOL2] else "pool_hall"
	if mode in [MODE_POOL, MODE_POOL2]:
		d = cw.compose_single(pool_room, name)
	else:
		d = cw.compose(seed_value, clampi(2 + difficulty, 2, 4), name, [pool_room] if mode in [MODE_HOUSE_POOL, MODE_HOUSE_POOL2] else [])
	log_lines.append_array(cw.log_lines)
	if d.is_empty() or not OaCompositeWorld.save(d):
		return ""
	return OaCompositeWorld.world_path(name)

# Etap 296b [rozszerzenie]: stałe poziomy Rozszerzonej na liście poziomów (wybierane jak poziomy z gry, bez generatora):
# złożone raz ze stałym ziarnem do user://Save/Levels i składane od nowa, gdy zmieni się plik pokoju (md5 json) albo
# wersja poniżej. Znacznik: <nazwa>.rozsz (md5 i wersja). Trudność 0: znajdźki i przedmioty, bez działek.
const BUILTIN_VERSION := 2
const BUILTIN_LEVELS := [
	{"name": "Basen", "mode": MODE_POOL, "seed": 2941, "room_world": "basen"},
	{"name": "Basen_tropikalny", "mode": MODE_POOL2, "seed": 2951, "room_world": "basen2"},
]

static func ensure_builtin_levels() -> Array:
	var made: Array = []
	for b in BUILTIN_LEVELS:
		var nm: String = b["name"]
		var stamp := "%s %d" % [FileAccess.get_md5(OaCompositeWorld.EXT_DIR + String(b["room_world"]) + ".json"), BUILTIN_VERSION]
		var sp := OaHouseLevel.SAVE_DIR.path_join(nm + ".rozsz")
		var f := FileAccess.open(sp, FileAccess.READ)
		var old := f.get_as_text().strip_edges() if f else ""
		f = null
		if old == stamp and FileAccess.file_exists(OaHouseLevel.SAVE_DIR.path_join(nm + ".level")) \
				and FileAccess.file_exists(OaCompositeWorld.data_path(OaCompositeWorld.world_path(nm))):
			continue
		var lg := OaLevelGen.new()
		var w := lg.compose_world(int(b["seed"]), 0, nm, int(b["mode"]))
		if w == "" or OaLevelGen.new().generate_and_save(w, int(b["seed"]), 0, nm) != nm:
			push_warning("poziom Rozszerzonej %s: nie udało się złożyć %s" % [nm, lg.log_lines])
			continue
		var g := FileAccess.open(sp, FileAccess.WRITE)
		if g:
			g.store_string(stamp)
		made.append(nm)
	return made

static func worlds() -> Array:
	var out := []
	for i in range(1, 10):
		if FileAccess.file_exists("res://converted/collision/df_%d.json" % i):
			out.append("df_%d" % i)
	return out

# poziom: {"name", "lv"} albo {} przy błędzie
func generate(world: String, seed_value: int, difficulty := 1, name := "") -> Dictionary:
	rng.seed = seed_value
	if not _load(world):
		return {}
	var objects: Array = []
	_model_n = 1
	var add_modl := func(kind: String, path: String, p: Vector3, a: float, extra := {}) -> void:
		var o := {"kind": kind, "pos": Vector3(p.x, p.y, -p.z), "rot": Vector3(0.0, a, 0.0),
			"room": String(extra.get("room", "")), "path": path}
		if kind == "MODL":
			o["name"] = "model%d" % _model_n
			o["team"] = int(extra.get("team", 0))
			o["squad"] = ""
			o["ai"] = 1
			o["pickup"] = ""
			o["stay"] = int(extra.get("stay", 1))
			o["aggr"] = int(extra.get("aggr", 50))
		objects.append(o)
	# miejsca startu
	var n_start := rng.randi_range(4, 6)
	for i in n_start:
		var s := _spot(2.0, 1.2, 4.0, 400)
		if s.is_empty():
			break
		add_modl.call("MODL", "Game\\Objects\\Units\\HeYellow.object", s["pos"] + Vector3(0, 0.25, 0), rng.randf_range(-PI, PI), {"room": s["room"]})
		_model_n += 1
	if _model_n - 1 < 2:
		_free()
		log_lines.append("za mało miejsc startu w %s" % world)
		return {}
	# znajdźki
	for i in rng.randi_range(8, 14):
		var s := _spot(1.0, 0.6, 1.5, 200)
		if s.is_empty():
			break
		var h := rng.randf_range(0.3, minf(2.5, float(s["up"]) - 0.4))
		add_modl.call("MODL", "Game\\Objects\\Units\\%s.object" % PICKUPS[rng.randi() % PICKUPS.size()], s["pos"] + Vector3(0, h, 0),
			rng.randf_range(-PI, PI), {"room": s["room"]})
		_model_n += 1
	# przedmioty do rozbicia
	for i in rng.randi_range(3, 8):
		var s := _spot(0.6, 0.3, 1.5, 200)
		if s.is_empty():
			break
		add_modl.call("OBJE", "Game\\Objects\\Dynamic\\%s.object" % BREAKABLES[rng.randi() % BREAKABLES.size()], s["pos"] + Vector3(0, 0.0, 0),
			rng.randf_range(-PI, PI), {"room": s["room"]})
	# zagrożenia
	if difficulty >= 1:
		for i in rng.randi_range(1, 2 + difficulty):
			var s := _spot(1.5, 0.8, 3.0, 200)
			if s.is_empty():
				break
			add_modl.call("MODL", "Game\\Objects\\Units\\%s.object" % GROUND[rng.randi() % GROUND.size()], s["pos"],
				rng.randf_range(-PI, PI), {"room": s["room"], "aggr": rng.randi_range(60, 100)})
			_model_n += 1
	if difficulty >= 2:
		for i in rng.randi_range(1, 2):
			var s := _spot(2.0, 1.2, 4.0, 200)
			if s.is_empty():
				break
			add_modl.call("MODL", "Game\\Objects\\Aircrafts\\%s.object" % AIRCRAFT[rng.randi() % AIRCRAFT.size()], s["pos"] + Vector3(0, 0.25, 0),
				rng.randf_range(-PI, PI), {"room": s["room"], "aggr": rng.randi_range(70, 100)})
			_model_n += 1
	_free()
	if name == "":
		name = "Gen_" + world.replace("\\", "/").get_file().get_basename() if OaCompositeWorld.is_composite(world) \
			else "Gen_%s_%d" % [world, seed_value]
	var lv := {"world": _world_file(world), "gccs": 0, "objects": objects, "ias": [], "other": []}
	log_lines.append("%s: %d obiektów (%d modeli)" % [name, objects.size(), _model_n - 1])
	return {"name": name, "lv": lv}

func generate_and_save(world: String, seed_value: int, difficulty := 1, name := "") -> String:
	var g := generate(world, seed_value, difficulty, name)
	if g.is_empty():
		return ""
	return String(g["name"]) if OaHouseLevel.save(String(g["name"]), g["lv"]) else ""

# ------------------------------------------------------------------ misje (Etap 286, E7 część 2)
#
# Misja = poziom użytkownika (jak wyżej, OaHouseLevel.save) + skrypt misji <nazwa>_misja.afs w tym samym katalogu,
# zbudowany jak skrypty kampanii: #include "<nazwa>.afs" (LevelData z SetupLevelData) i obiekt misji dziedziczący
# LevelData z SetupServer / Spawned / akcjami. Używa tylko funkcji AFS, które grają misje kampanii (TriggerKilled,
# TriggerSquadKilled, TriggerPickedup, CreatePickup, LoadType, Message, MissionSuccess / MissionFail).
# Cele (losowo 2 z 3, na trudnym wszystkie):
#   - „ground”: zniszcz stanowiska Gu* (eskadra 10, drużyna Luftwaffe) — TriggerSquadKilled(10, TEAM_LW);
#   - „air”: zestrzel samoloty Ac* (eskadra 20) — TriggerSquadKilled(20, TEAM_LW);
#   - „items”: zbierz 2–4 przedmioty (PuPlans, PuKit… — każdy innego typu) z miejsc HeGreen Item1…N.
# Komunikaty mają numery 9900+ (brak w pakietach języka): tekst angielski w skrypcie, tłumaczenia w <nazwa>_teksty.json
# (mission_game.gd dokłada je do tekstów pakietu). Wrogowie i przedmioty co najmniej 6 j. od startu.

const ITEMS := ["PuPlans", "PuKit", "PuPaint", "PuGlue", "PuSchem"]
const ITEM_PL := {"PuPlans": "plany", "PuKit": "zestaw modelarski", "PuPaint": "farba", "PuGlue": "klej", "PuSchem": "schematy"}
const SQUAD_GROUND := 10
const SQUAD_AIR := 20
const TEAM_ENEMY := 3

# {"name", "lv", "script", "texts", "goals"} albo {} przy błędzie
func generate_mission(world: String, seed_value: int, difficulty := 1, name := "", player_aircraft := "AcSpitfire") -> Dictionary:
	rng.seed = seed_value
	if not _load(world):
		return {}
	if name == "":
		name = "Misja_" + world.replace("\\", "/").get_file().get_basename() if OaCompositeWorld.is_composite(world) \
			else "Misja_%s_%d" % [world, seed_value]
	var objects: Array = []
	_model_n = 1
	var add := func(kind: String, path: String, p: Vector3, a: float, room: String, extra := {}) -> void:
		var o := {"kind": kind, "pos": Vector3(p.x, p.y, -p.z), "rot": Vector3(0.0, a, 0.0), "room": room, "path": path}
		if kind == "MODL":
			o["name"] = String(extra.get("name", "model%d" % _model_n))
			o["team"] = int(extra.get("team", 0))
			o["squad"] = str(extra.get("squad", ""))
			o["ai"] = int(extra.get("ai", 1))
			o["pickup"] = ""
			o["stay"] = int(extra.get("stay", 1))
			o["aggr"] = int(extra.get("aggr", 50))
			_model_n += 1
		objects.append(o)
	var start := _spot(2.0, 1.2, 4.0, 400)
	if start.is_empty():
		_free()
		log_lines.append("brak miejsca startu w %s" % world)
		return {}
	add.call("MODL", "Game\\Objects\\Units\\HeYellow.object", start["pos"] + Vector3(0, 0.25, 0), rng.randf_range(-PI, PI), start["room"])
	_avoid.append([start["pos"], 6.0])
	var kinds := ["ground", "air", "items"]
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	var want := kinds.slice(0, 3 if difficulty >= 2 else 2)
	var goals := {}
	if "ground" in want:
		var n := 0
		for i in 2 + difficulty:
			var s := _spot(1.5, 0.8, 3.0, 300)
			if s.is_empty():
				break
			add.call("MODL", "Game\\Objects\\Units\\%s.object" % GROUND[rng.randi() % GROUND.size()], s["pos"], rng.randf_range(-PI, PI),
				s["room"], {"team": TEAM_ENEMY, "squad": SQUAD_GROUND, "aggr": rng.randi_range(40, 70) + 15 * difficulty})
			n += 1
		if n > 0:
			goals["ground"] = n
	if "air" in want:
		var n := 0
		var pool := AIRCRAFT.filter(func(x): return x != player_aircraft)
		for i in 1 + difficulty:
			var s := _spot(2.0, 1.2, 4.0, 300)
			if s.is_empty():
				break
			add.call("MODL", "Game\\Objects\\Aircrafts\\%s.object" % pool[rng.randi() % pool.size()], s["pos"] + Vector3(0, 0.25, 0),
				rng.randf_range(-PI, PI), s["room"], {"team": TEAM_ENEMY, "squad": SQUAD_AIR, "stay": 0,
				"aggr": rng.randi_range(30, 60) + 20 * difficulty})
			n += 1
		if n > 0:
			goals["air"] = n
	if "items" in want:
		var types := ITEMS.duplicate()
		for i in range(types.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t = types[i]
			types[i] = types[j]
			types[j] = t
		var got := []
		for i in mini(2 + difficulty, types.size()):
			var s := _spot(1.0, 0.6, 3.0, 300)
			if s.is_empty():
				break
			var h := rng.randf_range(0.4, minf(1.5, float(s["up"]) - 0.4))
			add.call("MODL", "Game\\Objects\\Units\\HeGreen.object", s["pos"] + Vector3(0, h, 0), 0.0, s["room"],
				{"name": "Item%d" % (got.size() + 1), "ai": 0})
			got.append(types[i])
		if got.size() > 0:
			goals["items"] = got
	_avoid = []
	# pomocnicze znajdźki (naprawa, amunicja, paliwo) i przedmioty do rozbicia
	for i in rng.randi_range(3, 6):
		var s := _spot(1.0, 0.6, 1.5, 200)
		if s.is_empty():
			break
		add.call("MODL", "Game\\Objects\\Units\\%s.object" % ["PuRepairs", "PuAmmo", "PuFuel", "PuRocket"][rng.randi() % 4],
			s["pos"] + Vector3(0, rng.randf_range(0.3, minf(1.5, float(s["up"]) - 0.4)), 0), rng.randf_range(-PI, PI), s["room"])
	for i in rng.randi_range(3, 6):
		var s := _spot(0.6, 0.3, 1.5, 200)
		if s.is_empty():
			break
		add.call("OBJE", "Game\\Objects\\Dynamic\\%s.object" % BREAKABLES[rng.randi() % BREAKABLES.size()], s["pos"],
			rng.randf_range(-PI, PI), s["room"])
	_free()
	if goals.is_empty():
		log_lines.append("%s: nie udało się rozstawić celów" % name)
		return {}
	var lv := {"world": _world_file(world), "gccs": 0, "objects": objects, "ias": [], "other": []}
	var sc := mission_script(name, goals)
	log_lines.append("%s: cele %s, %d obiektów" % [name, str(goals.keys()), objects.size()])
	return {"name": name, "lv": lv, "script": sc["script"], "texts": sc["texts"], "goals": goals}

func generate_mission_and_save(world: String, seed_value: int, difficulty := 1, name := "", player_aircraft := "AcSpitfire") -> String:
	var g := generate_mission(world, seed_value, difficulty, name, player_aircraft)
	if g.is_empty() or not OaHouseLevel.save(String(g["name"]), g["lv"]):
		return ""
	var n := String(g["name"])
	var f := FileAccess.open(mission_path(n), FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(g["script"])
	f.close()
	f = FileAccess.open(texts_path(n), FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(g["texts"], "\t"))
	f.close()
	return n

static func mission_path(n: String) -> String:
	return OaHouseLevel.SAVE_DIR.path_join(n + "_misja.afs")

static func texts_path(n: String) -> String:
	return OaHouseLevel.SAVE_DIR.path_join(n + "_teksty.json")

# skrypt misji (tekst ASCII: AFS czyta bajty jako cp1252; polskie litery tylko w JSON tekstów) i teksty komunikatów {"Polski": {id: tekst}, "English": {...}}
static func mission_script(level_name: String, goals: Dictionary) -> Dictionary:
	var en := {}
	var pl := {}
	var msg := func(id: int, e: String, p: String, t: float) -> String:
		en[str(id)] = e
		pl[str(id)] = p
		return "    Message( %d, \"%s\", %s );\n" % [id, e, String.num(t, 1)]
	var o := PackedStringArray()
	o.append("// ###########################################################\n// #\n")
	o.append("// #  OpenAirfix Rozszerzona - generated mission %s\n// #\n" % level_name)
	o.append("// ###########################################################\n\n")
	o.append("#include \"%s.afs\"\n\n" % level_name)
	o.append("object GeneratedMission\n{\n  inherit LevelData;\n\n")
	o.append("  trigger m_tPlayerKilled;\n")
	var conds := PackedStringArray()
	if goals.has("ground"):
		o.append("  trigger m_tGroundKilled;\n")
		conds.append("m_tGroundKilled")
	if goals.has("air"):
		o.append("  trigger m_tAirKilled;\n")
		conds.append("m_tAirKilled")
	var items: Array = goals.get("items", [])
	for i in items.size():
		o.append("  trigger m_tItem%d;\n" % (i + 1))
		conds.append("m_tItem%d" % (i + 1))
	o.append("\n  event SetupClient\n  {\n    int dummy;\n  }\n\n")
	o.append("  event SetupServer\n  {\n    Console( \"spawn\" );\n    SetTeam( GetActorByName(\"\"), TEAM_USAF );\n\n")
	o.append("    m_tPlayerKilled = TriggerKilled( \"\" );\n")
	if goals.has("ground"):
		o.append("    m_tGroundKilled = TriggerSquadKilled( %d, TEAM_LW );\n" % SQUAD_GROUND)
	if goals.has("air"):
		o.append("    m_tAirKilled = TriggerSquadKilled( %d, TEAM_LW );\n" % SQUAD_AIR)
	for i in items.size():
		o.append("    m_tItem%d = TriggerPickedup( \"%s\", \"\" );\n" % [i + 1, items[i]])
	for i in items.size():
		o.append("    LoadType( \"%s\" );\n" % items[i])
		o.append("    CreatePickup( \"%s\", m_locItem%d_room, m_locItem%d );\n" % [items[i], i + 1, i + 1])
	o.append("  }\n\n  event Spawned\n  {\n    SetTeam( GetActorByName(\"\"), TEAM_USAF );\n")
	if goals.has("ground"):
		o.append(msg.call(9901, "Destroy %d enemy gun positions." % goals["ground"], "Zniszcz wrogie stanowiska: %d." % goals["ground"], 8.0))
		o.append("    wait( 2.0 );\n")
	if goals.has("air"):
		o.append(msg.call(9902, "Shoot down %d enemy aircraft." % goals["air"], "Zestrzel wrogie samoloty: %d." % goals["air"], 8.0))
		o.append("    wait( 2.0 );\n")
	if items.size() > 0:
		o.append(msg.call(9903, "Find and collect %d items." % items.size(), "Znajdź i zbierz przedmioty: %d." % items.size(), 8.0))
	o.append("  }\n\n")
	if goals.has("ground"):
		o.append("  action aGround( m_tGroundKilled )\n  {\n")
		o.append(msg.call(9911, "Enemy gun positions destroyed.", "Wrogie stanowiska zniszczone.", 6.0))
		o.append("  }\n\n")
	if goals.has("air"):
		o.append("  action aAir( m_tAirKilled )\n  {\n")
		o.append(msg.call(9912, "Enemy aircraft shot down.", "Wrogie samoloty zestrzelone.", 6.0))
		o.append("  }\n\n")
	for i in items.size():
		o.append("  action aItem%d( m_tItem%d )\n  {\n" % [i + 1, i + 1])
		o.append(msg.call(9920 + i + 1, "Item collected: %s." % String(items[i]).substr(2).to_lower(),
			"Zebrano: %s." % ITEM_PL.get(items[i], String(items[i]).substr(2).to_lower()), 5.0))
		o.append("  }\n\n")
	o.append("  action aMissionSuccess( %s )\n  {\n" % " && ".join(conds))
	o.append("    wait( 1.0 );\n")
	o.append("    Message( 1003, \"Mission success.\", 10.0 );\n")
	o.append("    MissionSuccess( true );\n  }\n\n")
	o.append("  action aMissionFail( m_tPlayerKilled )\n  {\n")
	o.append("    Message( 1004, \"Mission failure.\", 10.0 );\n")
	o.append("    MissionFail( true );\n  }\n}\n")
	return {"script": "".join(o), "texts": {"Polski": pl, "English": en}}

# ------------------------------------------------------------------ geometria

func _load(world: String) -> bool:
	var d = null
	if OaCompositeWorld.is_composite(world):   # Etap 287: dom złożony
		d = OaCompositeWorld.load_data(world).get("collision", null)
	else:
		var f := FileAccess.open("res://converted/collision/%s.json" % world, FileAccess.READ)
		if f == null:
			log_lines.append("brak kolizji %s" % world)
			return false
		d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		log_lines.append("brak kolizji %s" % world)
		return false
	_rooms = d["rooms"]
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	var per_room: Array = []
	for i in _rooms.size():
		per_room.append(PackedFloat32Array(d["static"][i]["tris"]))
	for o in d.get("objects", []):
		var ri := int(o.get("room", -1))
		if bool(o.get("collide", true)) and ri >= 0 and ri < per_room.size() and o.has("tris"):
			per_room[ri].append_array(PackedFloat32Array(o["tris"]))
	_floors = []
	_waters = PackedVector3Array()
	for i in _rooms.size():
		var t: PackedFloat32Array = per_room[i]
		var sf: Array = d["static"][i].get("surface", [])
		var faces := PackedVector3Array()
		var fl := PackedVector3Array()
		for k in range(0, t.size() - 8, 9):
			var a := Vector3(t[k], t[k + 1], t[k + 2])
			var b := Vector3(t[k + 3], t[k + 4], t[k + 5])
			var c := Vector3(t[k + 6], t[k + 7], t[k + 8])
			faces.append_array([a, b, c])
			var n := (b - a).cross(c - a)
			if k / 9 < sf.size() and int(sf[k / 9]) == NO_FLOOR_SURFACE:
				continue
			if k / 9 < sf.size() and int(sf[k / 9]) == 15:
				_waters.append_array([a, b, c])   # woda nie jest podłogą (lot przez nią — flaga „w wodzie”)
				continue
			if n.length_squared() > 1e-8 and absf(n.normalized().y) > 0.85 and n.length() * 0.5 > 0.02:
				fl.append_array([a, b, c])
		_floors.append(fl)
		if faces.is_empty():
			continue
		var sh := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(sh, {"faces": faces, "backface_collision": true})
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_add_shape(body, sh)
		PhysicsServer3D.body_set_collision_layer(body, 1 << i % 30)
		PhysicsServer3D.body_set_space(body, _space)
		_bodies.append(body)
		_shapes.append(sh)
	_picked = []
	_avoid = []
	return true

func _under_water(p: Vector3) -> bool:
	for k in range(0, _waters.size(), 3):
		var a := _waters[k]
		var b := _waters[k + 1]
		var c := _waters[k + 2]
		# Etap 296b: także tuż nad wodą (≤ 0.6 j.) — materace dmuchane, koła ratunkowe (start na materacu)
		if minf(a.y, minf(b.y, c.y)) + 0.6 < p.y:
			continue
		var q := Vector2(p.x, p.z)
		var d1 := (Vector2(b.x, b.z) - Vector2(a.x, a.z)).cross(q - Vector2(a.x, a.z))
		var d2 := (Vector2(c.x, c.z) - Vector2(b.x, b.z)).cross(q - Vector2(b.x, b.z))
		var d3 := (Vector2(a.x, a.z) - Vector2(c.x, c.z)).cross(q - Vector2(c.x, c.z))
		if (d1 >= 0 and d2 >= 0 and d3 >= 0) or (d1 <= 0 and d2 <= 0 and d3 <= 0):
			return true
	return false

func _free() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	for s in _shapes:
		PhysicsServer3D.free_rid(s)
	_bodies = []
	_shapes = []
	if _space.is_valid():
		PhysicsServer3D.free_rid(_space)
	_space = RID()

func _ray(ri: int, from: Vector3, to: Vector3) -> Dictionary:
	var st := PhysicsServer3D.space_get_direct_state(_space)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 << ri % 30)
	q.hit_back_faces = true
	return st.intersect_ray(q)

# losowe miejsce na poziomym trójkącie pokoju: prześwit w górę `up`, wolny promień poziomy `free`, odstęp `gap`
func _spot(up: float, free: float, gap: float, tries: int) -> Dictionary:
	var total := 0
	for fl in _floors:
		total += (fl as PackedVector3Array).size() / 3
	if total == 0:
		return {}
	for t in tries:
		var ri := rng.randi() % _rooms.size()
		var fl: PackedVector3Array = _floors[ri]
		if fl.is_empty():
			continue
		var k := (rng.randi() % (fl.size() / 3)) * 3
		var r1 := rng.randf()
		var r2 := rng.randf()
		if r1 + r2 > 1.0:
			r1 = 1.0 - r1
			r2 = 1.0 - r2
		var p := fl[k] + (fl[k + 1] - fl[k]) * r1 + (fl[k + 2] - fl[k]) * r2 + Vector3(0, 0.05, 0)
		var ok := true
		for q in _picked:
			if (q as Vector3).distance_to(p) < gap:
				ok = false
				break
		for av in _avoid:
			if (av[0] as Vector3).distance_to(p) < float(av[1]):
				ok = false
				break
		if not ok:
			continue
		if _under_water(p):
			continue
		# wnętrze: sufit i ściany
		var hu := _ray(ri, p, p + Vector3(0, 60, 0))
		if hu.is_empty():
			continue
		var upc := (hu["position"] as Vector3).y - p.y
		if upc < up:
			continue
		var walls := 0
		for j in 8:
			var dir := Vector3(cos(j * TAU / 8.0), 0, sin(j * TAU / 8.0))
			if not _ray(ri, p + Vector3(0, 0.3, 0), p + Vector3(0, 0.3, 0) + dir * 60.0).is_empty():
				walls += 1
			for hh in [0.15, minf(1.0, up * 0.6)]:
				if not _ray(ri, p + Vector3(0, hh, 0), p + Vector3(0, hh, 0) + dir * free).is_empty():
					ok = false
		if not ok or walls < 6:
			continue
		_picked.append(p)
		return {"pos": p, "room": String(_rooms[ri]), "up": upc}
	return {}
