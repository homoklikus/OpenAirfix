# Poziomy użytkownika edytora domu (Etap 79): pliki .level / .afs i świat .world.
#
# .level — AfChunkContainer o identyfikatorze FHOU: HOUS (ścieżka .world), GCCS (int), OBJE/MODL (obiekty w kolejności
# listy), IAOB (obiekty interaktywne). Zapis jak 0x42a1b0 (Dogfighter.exe), skrypt .afs jak 0x42edd0 — oba
# odtworzone bajt w bajt na 11 poziomach z gry (work/pomiary/etap79) [kod].
#   OBJE: 6×float (x, y, z, a1, a2, a3) + pokój + ścieżka obiektu
#   MODL: OBJE + nazwa + int team + napis squad + int ai + napis pickup + int stayroom + int aggression
#   IAOB: klasa + mesh + inty (IaDoor 8, IaHatch 8, IaWindow 2, IaLightswitch 1, IaBlind 2)
# .world — kontener HOUS: NAME, TEXU, CCFF, BCKD, MMSK (+ dwa MIMG) na piętro (≤ 5), ROOM (char id, nazwa, napis
# @tekst, char piętro), FLRY, LLST/LDAT [kod: 0x429c80, 0x42e470, 0x42e840].
extends RefCounted
class_name OaHouseLevel

const SAVE_DIR := "user://Save/Levels"
const T := [3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59]

# ------------------------------------------------------------------ kontener chunków

static func chunks(b: PackedByteArray) -> Array:
	var out := []
	var o := 8
	while o + 8 <= b.size():
		var id := b.slice(o, o + 4).get_string_from_ascii()
		var n := b.decode_u32(o + 4)
		out.append([id, b.slice(o + 8, o + 8 + n)])
		o += 8 + n
	return out

static func container_id(b: PackedByteArray) -> String:
	return b.slice(0, 4).get_string_from_ascii() if b.size() >= 8 else ""

class Reader:
	var b: PackedByteArray
	var o := 0
	func _init(data: PackedByteArray) -> void:
		b = data
	func s() -> String:
		var e := o
		while e < b.size() and b[e] != 0:
			e += 1
		var r := ""
		for i in range(o, e):
			r += String.chr(b[i])     # bajty gry (cp1252/latin1) → znaki 0–255
		o = e + 1
		return r
	func i() -> int:
		var v := b.decode_s32(o)
		o += 4
		return v
	func f() -> float:
		var v := b.decode_float(o)
		o += 4
		return v
	func c() -> int:
		var v := b.decode_s8(o)
		o += 1
		return v
	func left() -> int:
		return b.size() - o

class Writer:
	var b := PackedByteArray()
	func s(t: String) -> void:
		for ch in t:
			b.append(ch.unicode_at(0) & 0xff)
		b.append(0)
	func i(v: int) -> void:
		var n := b.size()
		b.resize(n + 4)
		b.encode_s32(n, v)
	func f(v: float) -> void:
		var n := b.size()
		b.resize(n + 4)
		b.encode_float(n, v)

static func _chunk(id: String, data: PackedByteArray) -> PackedByteArray:
	var out := id.to_ascii_buffer()
	out.resize(8)
	out.encode_u32(4, data.size())
	out.append_array(data)
	return out

# ------------------------------------------------------------------ .level

# Słownik poziomu: {world, gccs, objects: [{kind, pos: Vector3 (gra), rot: Vector3 (a1, a2, a3), room, path,
# name, team, squad, ai, pickup, stay, aggr}], ias: [{class, mesh, ints: Array[int]}], other: [[id, dane]]}
static func parse_level(b: PackedByteArray) -> Dictionary:
	var lv := {"world": "", "gccs": 0, "objects": [], "ias": [], "other": []}
	if container_id(b) != "FHOU":
		return {}
	for ch in chunks(b):
		var r := Reader.new(ch[1])
		match ch[0]:
			"HOUS":
				lv["world"] = r.s()
			"GCCS":
				lv["gccs"] = r.i()
			"OBJE", "MODL":
				var o := {"kind": ch[0]}
				var x := r.f(); var y := r.f(); var z := r.f()
				var a1 := r.f(); var a2 := r.f(); var a3 := r.f()
				o["pos"] = Vector3(x, y, z)
				o["rot"] = Vector3(a1, a2, a3)
				o["room"] = r.s()
				o["path"] = r.s()
				if ch[0] == "MODL":
					o["name"] = r.s()
					o["team"] = r.i()
					o["squad"] = r.s()
					o["ai"] = r.i()
					o["pickup"] = r.s()
					o["stay"] = r.i()
					o["aggr"] = r.i()
				lv["objects"].append(o)
			"IAOB":
				var ia := {"class": r.s(), "mesh": r.s(), "ints": []}
				while r.left() >= 4:
					ia["ints"].append(r.i())
				lv["ias"].append(ia)
			_:
				lv["other"].append(ch)
	return lv

static func write_level(lv: Dictionary) -> PackedByteArray:
	var body := PackedByteArray()
	var w := Writer.new()
	w.s(lv.get("world", ""))
	body.append_array(_chunk("HOUS", w.b))
	w = Writer.new()
	w.i(gccs(lv))
	body.append_array(_chunk("GCCS", w.b))
	for o in lv.get("objects", []):
		w = Writer.new()
		var p: Vector3 = o["pos"]
		var a: Vector3 = o["rot"]
		for v in [p.x, p.y, p.z, a.x, a.y, a.z]:
			w.f(v)
		w.s(o.get("room", ""))
		w.s(o.get("path", ""))
		if o.get("kind", "OBJE") == "MODL":
			w.s(o.get("name", ""))
			w.i(int(o.get("team", 0)))
			w.s(o.get("squad", ""))
			w.i(int(o.get("ai", 0)))
			w.s(o.get("pickup", ""))
			w.i(int(o.get("stay", 0)))
			w.i(int(o.get("aggr", 0)))
		body.append_array(_chunk(o.get("kind", "OBJE"), w.b))
	for ia in lv.get("ias", []):
		w = Writer.new()
		w.s(ia["class"])
		w.s(ia["mesh"])
		for v in ia["ints"]:
			w.i(int(v))
		body.append_array(_chunk("IAOB", w.b))
	var out := "FHOU".to_ascii_buffer()
	out.resize(8)
	out.encode_u32(4, body.size())
	out.append_array(body)
	return out

# ------------------------------------------------------------------ GCCS (suma kontrolna dla gry sieciowej)

static func _h(s: String) -> int:
	# len + Σ tolower(s[i]) · T[len − i] po ostatnich 15 znakach [kod]
	var n := s.length()
	var acc := n
	for i in range(max(0, n - 15), n):
		var c := s.unicode_at(i)
		if c >= 65 and c <= 90:   # tolower w locale „C”
			c += 32
		acc += c * T[n - i]
	return acc

static func _ftol(x: float) -> int:
	return int(x)   # obcięcie w stronę zera (ftol)

static func _f32(x: float) -> float:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_float(0, x)
	return b.decode_float(0)

static func _i32(x: int) -> int:
	x = x & 0xffffffff
	return x - 0x100000000 if x >= 0x80000000 else x

# Algorytm z kodu zapisu (0x42a1b0 i metody obiektów) [kod]. Wartości w plikach z gry różnią się od wyniku stałą
# resztą (+691, +19700 na drzwi, …) — prawdopodobnie inna wersja programu; silnik porównuje GCCS tylko między
# graczami sieciowymi, port go nie sprawdza [kod: „GCCS” czytają tylko 0x1002d973 / 0x1002da17 / 0x1002db90 AfEngine —
# porównanie z nl_checksum serwera; Dogfighter.exe tylko zapisuje (0x42a262)].
static func gccs(lv: Dictionary) -> int:
	var s := 109
	var no := 0
	var ni := 0
	for o in lv.get("objects", []):
		var p: Vector3 = o["pos"]
		var a: Vector3 = o["rot"]
		var x := _f32(p.x); var y := _f32(p.y); var z := _f32(p.z)
		var a1 := _f32(a.x); var a2 := _f32(a.y); var a3 := _f32(a.z)
		var c := _h(o.get("room", "")) + _h(o.get("path", "")) + _ftol(53.0 * y) + _ftol(37.0 * z) + _ftol(41.0 * x) \
			+ _ftol(59.0 * a3) + _ftol(47.0 * a2) + _ftol(31.0 * a1)
		if o.get("kind", "OBJE") == "MODL":
			c += 53 * int(o.get("team", 0)) + 59 * (int(o.get("ai", 0)) + 3) + 5 * (int(o.get("stay", 0)) + 3) \
				+ 7 * (int(o.get("aggr", 0)) + 2) + _h(o.get("name", "")) + _h(o.get("pickup", "")) + _h(o.get("squad", ""))
		s += c
		no += 1
	for ia in lv.get("ias", []):
		var v: Array = ia["ints"]
		var cls: String = ia["class"]
		var hh := _h(cls) + _h(ia["mesh"])
		var g := 0
		if cls == "IaDoor" and v.size() >= 8:
			g = (hh + 17 * v[3] + 19 * v[4] + 23 * v[5] + 29 * v[6] + 31 * v[7] + 37 * v[0] + 41 * v[1] + 13 * (v[2] + 1)) * 100
		elif cls == "IaHatch" and v.size() >= 8:
			g = (hh + 17 * v[3] + 19 * v[4] + 23 * v[5] + 29 * v[6] + 31 * v[7] + 37 * v[0] + 41 * v[1] + 13 * (v[2] + 1)) * 1000
		elif cls == "IaWindow" and v.size() >= 2:
			g = (hh + 31 * (v[0] + 1) + 29 * (v[1] + 1)) * 10000
		elif cls == "IaLightswitch" and v.size() >= 1:
			g = (hh + 41 * (v[0] + 1)) * 10
		elif v.size() >= 2:
			g = 13 * v[0] + 17 * v[1]
		s += g
		ni += 1
	return absi(_i32(s + 7 * no + 3 * ni))

# ------------------------------------------------------------------ .afs (FUN_0042edd0)

static func _base(p: String) -> String:
	return p.replace("\\", "/").get_file().get_basename()

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s

static func _fl(v: float) -> String:
	return "%f" % (v + 0.0)

static func _atoi(s: String) -> int:
	var t := s.strip_edges(true, false)
	var i := 0
	var neg := false
	if i < t.length() and (t[i] == "-" or t[i] == "+"):
		neg = t[i] == "-"
		i += 1
	var v := 0
	while i < t.length() and t[i] >= "0" and t[i] <= "9":
		v = v * 10 + int(t[i])
		i += 1
	return -v if neg else v

static func afs_text(level_name: String, lv: Dictionary, respawn := false) -> String:
	var objs: Array = lv.get("objects", []).filter(func(o): return o.get("kind", "") == "MODL")
	var out := PackedStringArray()
	out.append("//===================================================\n//\n")
	out.append("//  This file was generated by Airfix Dogfighter.\n")
	out.append("//  Do NOT modify!!\n//\n")
	out.append("//===================================================\n\n\n")
	out.append("object LevelData\n{\n")
	for m in objs:
		var bn := _base(m["path"]).to_lower()
		var nm := _cap(m.get("name", ""))
		if bn == "heblue" and nm != "":
			out.append("  coord3d   m_ai%s;\n" % nm)
		elif bn == "hegreen" and nm != "":
			out.append("  coord3d   m_loc%s;\n" % nm)
			out.append("  coord3d   m_loc%s_rot;\n" % nm)
			out.append("  string    m_loc%s_room;\n" % nm)
		elif nm != "" and not bn.begins_with("pu"):
			out.append("  int       m_uid%s;\n" % nm)
	out.append("\n  event SetupLevelData\n  {\n")
	out.append("\n    LoadUserLevel( \"%s\" );\n" % level_name)
	for m in objs:
		var b0 := _base(m["path"])
		var bn := b0.to_lower()
		var nm := _cap(m.get("name", ""))
		var p: Vector3 = m["pos"]
		var a: Vector3 = m["rot"]
		var room: String = m.get("room", "")
		var pc := "coord3d(%s, %s, %s)" % [_fl(p.x), _fl(p.y), _fl(p.z)]
		if bn.begins_with("pu"):
			if not respawn:
				out.append("    SpawnPickup( \"%s\", \"%s\", %s, %s );\n" % [b0, room, pc, _fl(30.0)])
			else:
				out.append("    CreatePickup( \"%s\", \"%s\", %s );\n" % [b0, room, pc])
			continue
		if bn == "heyellow":
			out.append("    // Start position\n")
			out.append("    AddStartPos( \"%s\", %s, coord3d(%s, %s, %s) );\n" % [room, pc, _fl(a.x), _fl(a.y), _fl(a.z)])
		elif bn == "heblue" and nm != "":
			out.append("    m_ai%s = %s;\n" % [nm, pc])
		elif bn == "hegreen" and nm != "":
			out.append("    // Named location %s\n" % nm)
			out.append("    m_loc%s = %s;\n" % [nm, pc])
			out.append("    m_loc%s_rot = coord3d(%s, %s, %s);\n" % [nm, _fl(a.x), _fl(a.y), _fl(a.z)])
			out.append("    m_loc%s_room = \"%s\";\n" % [nm, room])
		elif nm == "":
			out.append("    // Noname '%s' ignored.\n" % b0)
		else:
			out.append("    // Actor %s\n" % nm)
			out.append("    m_uid%s = CreateActor( \"%s\", \"%s\", \"%s\", %s, coord3d(%s, PI+%s, %s) );\n" % [
				nm, b0, nm, room, pc, _fl(a.x), _fl(a.y), _fl(a.z)])
			out.append("    SetPickupType( m_uid%s, \"%s\" );\n" % [nm, m.get("pickup", "")])
			out.append("    SetSquad( m_uid%s, %d );\n" % [nm, _atoi(m.get("squad", ""))])
			out.append("    SetTeam( m_uid%s, %d );\n" % [nm, int(m.get("team", 0))])
			out.append("    SetRank( m_uid%s, %d );\n" % [nm, 0])
			if int(m.get("ai", 0)) != 0:
				out.append("    AIActivate( m_uid%s );\n" % nm)
			out.append("    AISetStayRoom( m_uid%s, %d );\n" % [nm, int(m.get("stay", 0))])
			out.append("    AISetAggression( m_uid%s, %d );\n" % [nm, int(m.get("aggr", 0))])
			out.append("    AISetPickupPrio( m_uid%s, %d );\n" % [nm, 50])
			out.append("    AISetAttackPrio( m_uid%s, %d );\n" % [nm, 50])
		out.append("\n")
	out.append("\n    //\n    //  Interactive objects\n    //\n\n")
	var tf := func(v): return "true" if int(v) != 0 else "false"
	for ia in lv.get("ias", []):
		var cls: String = String(ia["class"]).to_lower()
		var mesh: String = ia["mesh"]
		var v: Array = ia["ints"]
		if cls == "iadoor" and v.size() >= 8:
			if v[0] != 0:
				out.append("    DoorSetOpen( GetActorByName(\"%s\") );\n" % mesh)
			if v[1] != 0 or v[3] != 0 or v[2] != 0 or v[4] != 0 or v[5] != 0 or v[6] != 0 or v[7] != 0:
				out.append("    DoorLock( GetActorByName(\"%s\"), %s, %s, %s, %s, %s, %s );\n" % [mesh, tf.call(v[3]),
					tf.call(v[2]), tf.call(v[4]), tf.call(v[5]), tf.call(v[6]), tf.call(v[7])])
		elif cls == "iawindow" and v.size() >= 2:
			if v[0] != 0:
				out.append("    DoorSetOpen( GetActorByName(\"%s\") );\n" % mesh)
			if v[1] != 0:
				out.append("    DoorLock( GetActorByName(\"%s\"), false, false, false, false, false, false );\n" % mesh)
		elif cls == "ialightswitch" and v.size() >= 1:
			if v[0] == 0:
				out.append("    DoorSetOpen( GetActorByName(\"%s\") );\n" % mesh)
		else:
			out.append("    // Unknown type %s\n" % ia["class"])
	out.append("\n  }\n\n}\n")
	return "".join(out)

# Plik .afs zapisywany jak w oryginale z końcami wierszy CRLF [kod: fopen(…, "w") — tryb tekstowy MSVCRT zamienia \n na
# CRLF (0x42edfd…0x42ee03, nagłówek „generated by Airfix Dogfighter”); pliki z gry mają CRLF] i bajtami gry.
static func afs_bytes(level_name: String, lv: Dictionary, respawn := false) -> PackedByteArray:
	var t := afs_text(level_name, lv, respawn).replace("\n", "\r\n")
	var w := Writer.new()
	w.s(t)
	w.b.resize(w.b.size() - 1)
	return w.b

# ------------------------------------------------------------------ zapis / odczyt poziomów użytkownika

static func user_path(name: String, ext: String) -> String:
	return SAVE_DIR.path_join(name + ext)

# Nazwa pliku jak przy zapisie (0x430670): spacje → '_' [kod]
static func file_name(s: String) -> String:
	return s.replace(" ", "_")

static func save(name: String, lv: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(user_path(name, ".level"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(write_level(lv))
	f.close()
	f = FileAccess.open(user_path(name, ".afs"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(afs_bytes(name, lv))
	f.close()
	return true

# Poziom po nazwie: najpierw zapisy edytora (user://), potem pliki gry User\Save\Levels.
static func load_bytes(name: String) -> PackedByteArray:
	var up := user_path(name, ".level")
	if FileAccess.file_exists(up):
		return FileAccess.get_file_as_bytes(up)
	return OaUi.read("User\\Save\\Levels\\%s.level" % name)

static func user_levels() -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(SAVE_DIR)
	if d:
		for f in d.get_files():
			if f.get_extension().to_lower() == "level":
				out.append(f.get_basename())
	return out

# Poziomy z gry (archiwum albo rozpakowane pliki) i z edytora, bez powtórzeń, posortowane.
# Etap 296 [rozszerzenie]: polskie nazwy poziomów pojedynku z gry — tylko do wyświetlania. Oryginał (także polska
# wersja) pokazuje nazwę pliku z „_” zamienionym na odstęp; pakiet Polski nie ma tłumaczeń tych nazw [pomiar: brak
# napisów poziomów w work/extracted/Polski]. Plik, nazwa w grze sieciowej i w skryptach zostają angielskie (zgodność
# z serwerami i klientami oryginału). Tłumaczenia własne.
const LEVEL_NAMES_PL := {
	"A_Clean_Fight": "Czysta walka", "Apocalypse_Now": "Czas apokalipsy", "Chaos_And_Disorder": "Chaos i nieład",
	"Chimney_Sweep": "Kominiarz", "Dark_Jungle": "Ciemna dżungla", "Furnace_Party": "Impreza w kotłowni",
	"Mana_From_Heaven": "Manna z nieba", "Narrow_Experience": "Ciasne przeżycie", "The_Flood": "Potop",
	"Trench_War": "Wojna okopowa", "Tunnel_Of_Love": "Tunel miłości",
}

# Etap 296b: stałe poziomy Rozszerzonej (OaLevelGen.BUILTIN_LEVELS) — nazwy po angielsku
const LEVEL_NAMES_EN := {"Basen": "Indoor Pool", "Basen_tropikalny": "Tropical Pool"}

static func display_name(level: String, language := "Polski") -> String:
	if language == "Polski" and LEVEL_NAMES_PL.has(level):
		return LEVEL_NAMES_PL[level]
	if language != "Polski" and LEVEL_NAMES_EN.has(level):
		return LEVEL_NAMES_EN[level]
	return level.replace("_", " ")

static func all_levels() -> Array[String]:
	var names := {}
	for n in _game_files("User\\Save\\Levels", ".level"):
		names[n.get_basename()] = true
	for n in user_levels():
		names[n] = true
	var out: Array[String] = []
	for k in names.keys():
		out.append(k)
	# lista plików poziomów: GadFileListbox::ListFiles(„User\\Save\\Levels”, „*.level”) z flagą sortowania +0x90 = 1
	# (0x42f970…0x42f99b) — Attach wstawia według GetSortString i _stricmp (AfEngine 0x100713c8…0x100713e9), czyli
	# porównanie małymi literami ('_' przed literami) [kod, Etap 257; wcześniej port: wielkie litery, '_' za literami]
	out.sort_custom(func(a, b): return a.to_lower() < b.to_lower())
	return out

static func _game_files(dir: String, ext: String) -> Array:
	var out := []
	if OaUi.mission == null:
		OaUi.setup(OaUi.game_dir, OaUi.language)
	if OaUi.game_dir != "":
		out = Array(OaUi.mission.list_game_files(dir, ext))
	if out.is_empty():
		var root := ProjectSettings.globalize_path("res://").path_join("../work/extracted").simplify_path()
		for sub in ["Resource", OaUi.language, "English"]:
			var d := DirAccess.open(root.path_join(sub).path_join(dir.replace("\\", "/")))
			if d:
				for f in d.get_files():
					if f.to_lower().ends_with(ext) and not f in out:
						out.append(f)
	return out

static func world_files(extra := false) -> Array:
	var out := []
	for f in _game_files("Game\\Worlds\\Dogfights", ".world"):
		out.append("Game\\Worlds\\Dogfights\\" + f)
	if extra:   # kod „extra”: także Game\Worlds\*.world (0x430900) [kod]
		for f in _game_files("Game\\Worlds", ".world"):
			out.append("Game\\Worlds\\" + f)
	return out

# ------------------------------------------------------------------ .world

static func parse_world(b: PackedByteArray) -> Dictionary:
	var w := {"name": "", "ccf": "", "backdrop": "", "floors": [], "rooms": []}
	if container_id(b) != "HOUS":
		return {}
	for ch in chunks(b):
		var r := Reader.new(ch[1])
		match ch[0]:
			"NAME": w["name"] = r.s()
			"CCFF": w["ccf"] = r.s()
			"BCKD": w["backdrop"] = r.s()
			"MMSK":
				if w["floors"].size() < 5:
					w["floors"].append({"mask": r.s(), "img": []})
			"MIMG":
				if w["floors"].size() > 0 and w["floors"][-1]["img"].size() < 2:
					w["floors"][-1]["img"].append(r.s())
			"ROOM":
				var id := r.c()
				var nm := r.s()
				var tx := r.s()
				w["rooms"].append({"id": id, "name": nm, "text": tx, "floor": r.c()})
	return w

# ------------------------------------------------------------------ scena poziomu (jak level2godot)

static func model_path(archive_path: String) -> String:
	var p := archive_path.replace("\\", "/")
	var l := p.to_lower()
	var cat := ""
	if l.begins_with("game/worlds/"):
		cat = "worlds"
	elif l.begins_with("game/objects/"):
		cat = p.get_base_dir().get_file().to_lower()
	if cat == "":
		return ""
	var stem := p.get_file().get_basename().to_lower()
	var d := DirAccess.open("res://converted/" + cat)
	if d == null:
		return ""
	for f in d.get_files():
		if f.get_extension().to_lower() == "glb" and f.get_basename().to_lower() == stem:
			return "res://converted/%s/%s" % [cat, f]
	return ""

static func node_name(s: String) -> String:
	for c in [".", ":", "@", "/", "\"", "%", "\\"]:
		s = s.replace(c, "_")
	return s if s != "" else "_"

static func object_transform(o: Dictionary) -> Transform3D:
	return Transform3D(OaMission.game_basis(o["rot"]), OaMission.game_position(o["pos"]))

static var _scene_cache := {}

static func _instance(res: String) -> Node3D:
	if res == "":
		return null
	if not _scene_cache.has(res):
		_scene_cache[res] = load(res)
	var ps: PackedScene = _scene_cache[res]
	return ps.instantiate() if ps else null

static func clear_cache() -> void:
	_scene_cache.clear()

# Ta sama struktura węzłów co sceny z level2godot (House, Rooms/<pokój>/<obiekt>, Interactive) — mission_game.gd
# czyta z nich metadane level_kind / object / class / target.
static func build_scene(lv: Dictionary, root_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name(root_name)
	root.set_meta("world", lv.get("world", ""))
	# Etap 287 (E7): dom złożony z pokoi domów gry (OaCompositeWorld, świat User\Gen\<nazwa>.cwld) [rozszerzenie]
	var house: Node3D = OaCompositeWorld.build_house(lv.get("world", "")) if OaCompositeWorld.is_composite(lv.get("world", "")) \
		else _instance(model_path(lv.get("world", "")))
	if house:
		house.name = "House"
		root.add_child(house)
		OaPrelit.fix(house)   # Etap 138
	var rooms := Node3D.new()
	rooms.name = "Rooms"
	root.add_child(rooms)
	var by_room := {}
	var obje_i := 0   # Etap 246: kolejność chunków OBJE (NfMission::SetUniqueName — nazwy $uniqueN w tej kolejności)
	for o in lv.get("objects", []):
		var rn := node_name(o.get("room", "") if o.get("room", "") != "" else "_bez_pokoju")
		if not by_room.has(rn):
			var rnode := Node3D.new()
			rnode.name = rn
			rooms.add_child(rnode)
			by_room[rn] = {"node": rnode, "used": {}}
		var stem := _base(o["path"])
		var base := node_name(o.get("name", "") + "_" + stem if o.get("kind", "") == "MODL" and o.get("name", "") != "" else stem)
		var used: Dictionary = by_room[rn]["used"]
		used[base] = int(used.get(base, 0)) + 1
		var nn := base if used[base] == 1 else "%s_%d" % [base, used[base]]
		var n := _instance(model_path(o["path"]))
		if n == null:
			n = Marker3D.new()
		n.name = nn
		n.transform = object_transform(o)
		n.set_meta("level_kind", o.get("kind", "OBJE"))
		n.set_meta("object", o["path"])
		if o.get("kind", "OBJE") == "OBJE":
			n.set_meta("obje_index", obje_i)
			obje_i += 1
		if o.get("kind", "") == "MODL":
			n.set_meta("level_name", o.get("name", ""))
		by_room[rn]["node"].add_child(n)
	if not lv.get("ias", []).is_empty():
		var inter := Node.new()
		inter.name = "Interactive"
		root.add_child(inter)
		var used := {}
		for ia in lv["ias"]:
			var base := node_name(ia["class"] + "_" + ia["mesh"])
			used[base] = int(used.get(base, 0)) + 1
			var n := Node.new()
			n.name = base if used[base] == 1 else "%s_%d" % [base, used[base]]
			n.set_meta("class", ia["class"])
			n.set_meta("target", ia["mesh"])
			inter.add_child(n)
	return root

# ------------------------------------------------------------------ obiekty interaktywne świata (Etap 81)

# 0x42df50: edytor tworzy obiekt dla każdego globalnego węzła CcNull z danymi INS3 klasy IaDoor / IaHatch / IaBlind /
# IaWindow / IaLightswitch (lista +0x500 w kolejności świata); nazwa węzła = mesh w IAOB [kod]. Wartości
# początkowe: drzwi 8 × 0 (0x433680), klapa 8 × 0, okno i roleta 2 × 0, światło 1 (0x435760) [kod; pola
# +0x20…+0x34 klapy niezainicjowane w konstruktorze — port zapisuje 0, uproszczenie]. Dane INS3 jak mission_game.gd (Etap 60/64).
const IA_EDIT := ["IaDoor", "IaHatch", "IaBlind", "IaWindow", "IaLightswitch"]
const IA_INTS := {"IaDoor": 8, "IaHatch": 8, "IaBlind": 2, "IaWindow": 2, "IaLightswitch": 1}

static func world_interactives(world_path: String) -> Array:
	var out := []
	# Etap 170: kolejność z kodu — CcWorld::GetNextGlobalNull (węzły świata, potem pokoje od ostatniego, w każdym węzły
	# od ostatniego wczytanego; OaMission.world_global_nulls) [kod]; zgodna z IAOB 10 z 11 poziomów gry (w 11. —
	# Chaos_And_Disorder — poziom ma dwoje drzwi, których świat df_8 nie ma jako INS3) [pomiar]. Bez archiwum —
	# przegląd pliku CCF (inna kolejność) [uproszczenie].
	if OaUi.mission and OaUi.mission.has_method("world_global_nulls"):
		var glob: Array = OaUi.mission.world_global_nulls(world_path)
		var seen0 := {}
		for g in glob:
			var d: PackedByteArray = g["data"]
			var i := 0
			while i + 0x44 <= d.size():
				if d[i] == 73 and d.slice(i, i + 4).get_string_from_ascii() == "INS3":
					var cls := d.slice(i + 4, i + 0x44).get_string_from_ascii()
					var nm: String = g["name"]
					for c in IA_EDIT:
						if c.to_lower() == cls.to_lower() and nm != "" and not seen0.has(nm.to_lower()):
							seen0[nm.to_lower()] = true
							var ints := []
							ints.resize(IA_INTS[c])
							ints.fill(0)
							if c == "IaLightswitch":
								ints[0] = 1
							out.append({"class": c, "mesh": nm, "ints": ints})
					break
				i += 1
		if not glob.is_empty():
			return out
	var wb := OaUi.read(world_path)
	var ccf_path := ""
	for ch in chunks(wb):
		if ch[0] == "CCFF":
			ccf_path = Reader.new(ch[1]).s()
	if ccf_path == "":
		return out
	var ccf := OaUi.read(ccf_path)
	var seen := {}
	var i := ccf.find(73)
	while i >= 0 and i + 0xa4 < ccf.size():
		if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
			var cls := ccf.slice(i + 4, i + 0x44).get_string_from_ascii()
			var nm := _ins3_owner(ccf, i)
			if nm == "":
				nm = ccf.slice(i + 0x44, i + 0x84).get_string_from_ascii()
			var k := ""
			for c in IA_EDIT:
				if c.to_lower() == cls.to_lower():
					k = c
			if k != "" and nm != "" and not seen.has(nm.to_lower()):
				seen[nm.to_lower()] = true
				var ints := []
				ints.resize(IA_INTS[k])
				ints.fill(0)
				if k == "IaLightswitch":
					ints[0] = 1
				out.append({"class": k, "mesh": nm, "ints": ints})
		i = ccf.find(73, i + 1)
	return out

static func _ins3_owner(ccf: PackedByteArray, i: int) -> String:
	var j := i - 6
	while j >= maxi(0, i - 0x1000):
		if ccf[j] == 0x00 and ccf[j + 1] == 0x42 and j + 26 < ccf.size() and ccf[j + 6] == 0x10 and ccf[j + 7] == 0xf0 \
				and ccf[j + 12] == 0x20 and ccf[j + 13] == 0xf0 and j + 6 + ccf.decode_u32(j + 2) > i:
			var n := ccf.decode_u32(j + 18)
			if n > 0 and n < 0x40:
				return ccf.slice(j + 22, j + 22 + n).get_string_from_ascii()
		j -= 1
	return ""

# Stan z IAOB poziomu [kod, Etap 257 — wczytanie 0x42e373…0x42e440]: dla każdego obiektu listy +0x500 (kolejność
# globalnych węzłów świata, CcWorld::GetNextGlobalNull — world_interactives, Etap 170) gra przegląda wszystkie
# chunki IAOB i gdy klasa (+0xc) i nazwa węzła (CcName) zgadzają się bez rozróżniania wielkości liter (_stricmp),
# woła vtable[1] — wczytanie wartości (ostatni pasujący wygrywa). Wpisy IAOB bez obiektu w świecie (Chaos_And_Disorder:
# dwoje drzwi door_coalshaft_*) są pomijane i przy zapisie znikają. Wcześniej port: kolejność IAOB poziomu i dopisane
# wpisy spoza świata.
static func apply_ias(world_ias: Array, level_ias: Array) -> Array:
	var out: Array = []
	for w in world_ias:
		var key := (String(w["class"]) + ":" + String(w["mesh"])).to_lower()
		var e: Dictionary = (w as Dictionary).duplicate(true)
		for ia in level_ias:
			if (String(ia["class"]) + ":" + String(ia["mesh"])).to_lower() == key:
				for k in (ia as Dictionary).keys():
					if k != "class" and k != "mesh":
						e[k] = (ia as Dictionary)[k].duplicate(true) if (ia[k] is Array or ia[k] is Dictionary) else ia[k]
		out.append(e)
	return out
