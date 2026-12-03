# Profil pilota — User\Rosters\<pilot>.roster (Etap 51) [format: pomiar kopii roboczej; zapis: kod Dogfighter.exe].
# Plik: nagłówek [u32 0][u32 długość reszty], potem bloki [4 znaki][u32 długość][dane]:
#   NAME — nazwa (napis z \0), PICT — zdjęcie pilota (napis), MEDA — medal: napis z \0 + i32 (1),
#   ALMI / AXMI — najwyższa ukończona misja aliantów / Osi, THRD — 1 = ostatnio kampania aliantów,
#   ACKI GUKI WUKI FOOK FRIK DEAT PKIL PDEA SCOR — i32.
# Aktualizacja po misji:
#   NfPlayer::RegisterStats (AfEngine 0x10058220): ACKI += zestrzelenia samolotów, GUKI += naziemne, WUKI += wodne,
#   FOOK += „inne” (+0x48), FRIK += +0x48 gdy zabito sojusznika (+0x4c ≠ 0) — w oryginale dodawane jest pole +0x48,
#   nie +0x4c (błąd oryginału, odtworzony), DEAT += rozbicia;
#   Dogfighter.exe 0x40665a: SCOR += wynik misji (sukces i porażka); 0x405be3…0x405cd9 (tylko sukces):
#   THRD = 1 dla mission_thread „allied”, ALMI/AXMI = max(poprzednia, numer misji).
extends RefCounted

var chunks: Array = []   # [[id, PackedByteArray], …] w kolejności pliku

func load_file(path: String) -> bool:
	chunks.clear()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var d := f.get_buffer(f.get_length())
	var off := 8
	while off + 8 <= d.size():
		var id := d.slice(off, off + 4).get_string_from_ascii()
		var n := d.decode_u32(off + 4)
		chunks.append([id, d.slice(off + 8, off + 8 + n)])
		off += 8 + n
	return true

func save_file(path: String) -> void:
	var body := PackedByteArray()
	for c in chunks:
		var h := PackedByteArray()
		h.resize(8)
		var idb: PackedByteArray = String(c[0]).to_ascii_buffer()
		for i in 4:
			h[i] = idb[i]
		h.encode_u32(4, (c[1] as PackedByteArray).size())
		body.append_array(h)
		body.append_array(c[1])
	var out := PackedByteArray()
	out.resize(8)
	out.encode_u32(0, 0)
	out.encode_u32(4, body.size())
	out.append_array(body)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(out)

func get_int(id: String, def := 0) -> int:
	for c in chunks:
		if c[0] == id and (c[1] as PackedByteArray).size() >= 4:
			return (c[1] as PackedByteArray).decode_s32(0)
	return def

func set_int(id: String, v: int) -> void:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_s32(0, v)
	for c in chunks:
		if c[0] == id:
			c[1] = b
			return
	chunks.append([id, b])

func get_string(id: String, def := "") -> String:
	for c in chunks:
		if c[0] == id:
			return (c[1] as PackedByteArray).get_string_from_ascii()
	return def

func set_string(id: String, s: String) -> void:
	var b := s.to_ascii_buffer()
	b.append(0)
	for c in chunks:
		if c[0] == id:
			c[1] = b
			return
	chunks.append([id, b])

func medals() -> Array:
	var out := []
	for c in chunks:
		if c[0] == "MEDA":
			out.append((c[1] as PackedByteArray).get_string_from_ascii())
	return out

func add_medal(name: String) -> void:
	if name in medals():
		return
	var b := name.to_ascii_buffer()
	b.append(0)
	var t := PackedByteArray()
	t.resize(4)
	t.encode_s32(0, 1)
	b.append_array(t)
	chunks.append(["MEDA", b])

# stats: wynik mission_score()["counts"] + "otherkills"; success: czy misja wygrana
func register_mission(counts: Dictionary, other: int, total: int, success: bool, side: String, number: int, new_medals: Array) -> void:
	set_int("ACKI", get_int("ACKI") + int(counts.get("ackills", 0)))
	set_int("GUKI", get_int("GUKI") + int(counts.get("gukills", 0)))
	set_int("WUKI", get_int("WUKI") + int(counts.get("wukills", 0)))
	set_int("FOOK", get_int("FOOK") + other)
	if int(counts.get("friendlykills", 0)) != 0:
		set_int("FRIK", get_int("FRIK") + other)   # pole +0x48 zamiast +0x4c — jak w oryginale
	set_int("DEAT", get_int("DEAT") + int(counts.get("crashes", 0)))
	set_int("SCOR", get_int("SCOR") + total)
	if success:
		set_int("THRD", 1 if side == "allied" else 0)
		var key := "ALMI" if side == "allied" else "AXMI"
		set_int(key, max(get_int(key), number))
		for m in new_medals:
			add_medal(m)
