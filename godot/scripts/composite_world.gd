class_name OaCompositeWorld
extends RefCounted
# Etap 287 (E7 część 3) [rozszerzenie]: dom złożony z pokoi domów gry połączonych wygenerowanymi korytarzami.
#
# Źródła: geometria kolizji pokoi (converted/collision/<świat>.json — statyczne BSP z polem portalu: indeks pokoju
# docelowego, -1 = ściana; portal_bsp — wielokąty portali) i siatki domów (converted/worlds/<świat>.glb, extras.room).
# Jednostka = pokój domu gry, a gdy ma poziomy portal do innego pokoju wewnątrz (klatka schodowa hol ↔ piętro, strych)
# — razem z tym pokojem (portal między nimi zostaje). Jednostki dokładane po kolei (drzewo): wolny pionowy portal
# jednostki już postawionej + portal nowej jednostki, obrót wokół osi Y tak, żeby portale patrzyły na siebie, dolne
# krawędzie portali na jednej wysokości, odstęp 8–14 j. (Etap 288: korytarz z komorą); prostopadłościany pokoi i korytarzy nie mogą na siebie
# zachodzić. Korytarz = nowy pokój: cztery ściany od prostokąta portalu A do prostokąta portalu B (własna geometria,
# tekstura ściany z pokoju A) i wielokąty obu portali. Niewykorzystane portale zamknięte: w kolizji wielokąt portalu
# staje się ścianą, w obrazie zaślepka z tą samą teksturą. Obiekty z własnym BSP (drzwi, klamki, rolety, przełączniki
# świateł) w domu złożonym nie mają kolizji ani działania (brak INS3 / IAOB); drzwi przy połączonych portalach
# i warianty „dark” lamp nie są rysowane.
# Zapis: user://Save/Levels/<nazwa>_dom.json; świat poziomu (.level) = „User\Gen\<nazwa>.cwld”. Gra sieciowa nie
# przesyła tego pliku — dom złożony tylko bez sieci.

const SAVE_DIR := "user://Save/Levels"
const EXT := ".cwld"
const WORLD_PREFIX := "User\\Gen\\"
# źródło pokoju: dom, w którym pokój ma najwięcej drzwi (pomiar converted/collision, Etap 287)
const ROOMS := {
	"kids_room": "allied_1", "upper_hall": "allied_2", "entrance_hall": "axis_2", "parents_room": "allied_2",
	"sisters_room": "allied_3", "bathroom": "allied_5", "attic_first": "allied_4", "living_room": "axis_3",
	"garage": "allied_9", "basement": "axis_10", "kitchen": "axis_2", "dining_room": "df_1", "laundryroom": "axis_4",
}
const OUTDOOR := ["gablegarden", "frontyard", "backyard", "fireshaft"]
# Etap 294 (E9) [rozszerzenie, zasób własny]: pokoje Rozszerzonej — siatki i kolizja w assets/rozszerzenie/swiaty/<świat>.glb
# i .json (ten sam format co converted/collision + „lights” i „radar”, bo nie ma pliku CCF ani .world). Pokój-zaślepka
# „na_zewnatrz” jest tylko celem portali drzwi. Nie biorą udziału w losowaniu pokoi (ROOMS) — wybierane jawnie
# (compose_single, compose(…, with_rooms)), więc domy złożone z dotychczasowych ziaren się nie zmieniają.
const EXT_DIR := "res://assets/rozszerzenie/swiaty/"
const EXT_ROOMS := {"pool_hall": "basen", "pool_hall2": "basen2"}   # Etap 295: + basen tropikalny
const EXT_PREFIX := "Ext\\"
const WALL_SURFACE := 2

var rng := RandomNumberGenerator.new()
var log_lines: Array = []
var _json := {}

static func is_composite(world: String) -> bool:
	return world.to_lower().ends_with(EXT)

static func world_path(name: String) -> String:
	return WORLD_PREFIX + name + EXT

static func data_path(world: String) -> String:
	return SAVE_DIR.path_join(world.replace("\\", "/").get_file().get_basename() + "_dom.json")

static func load_data(world: String) -> Dictionary:
	var f := FileAccess.open(data_path(world), FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

static func is_ext_world(w: String) -> bool:
	return w in EXT_ROOMS.values()

static func ext_data(world_file: String) -> Dictionary:
	var w := world_file.trim_prefix(EXT_PREFIX)
	if not world_file.begins_with(EXT_PREFIX) or not is_ext_world(w):
		return {}
	var f := FileAccess.open(EXT_DIR + w + ".json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}

static func _json_path(w: String) -> String:
	return EXT_DIR + w + ".json" if is_ext_world(w) else "res://converted/collision/%s.json" % w

static func _glb_path(w: String) -> String:
	return EXT_DIR + w + ".glb" if is_ext_world(w) else "res://converted/worlds/%s.glb" % w

func _world_json(w: String) -> Dictionary:
	if not _json.has(w):
		var f := FileAccess.open(_json_path(w), FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_json[w] = d if d is Dictionary else {}
	return _json[w]

static func _v(a: Array, i: int) -> Vector3:
	return Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])

# portale pokoju: grupy trójkątów portal_bsp o tym samym celu i bliskim środku
var _rp_cache := {}
func _room_portals(j: Dictionary, ri: int) -> Array:
	var ck := "%s:%d" % [String(j.get("world", "")), ri]
	if _rp_cache.has(ck):
		return _rp_cache[ck]
	var out := _room_portals_calc(j, ri)
	_rp_cache[ck] = out
	return out

func _room_portals_calc(j: Dictionary, ri: int) -> Array:
	var pb: Dictionary = j["portal_bsp"][ri]
	var t: Array = pb["tris"]
	var groups: Array = []
	for k in t.size() / 9:
		var a := _v(t, k * 3)
		var b := _v(t, k * 3 + 1)
		var c := _v(t, k * 3 + 2)
		var cen := (a + b + c) / 3.0
		var tgt := int(pb["portal"][k])
		var g = null
		for q in groups:
			if q["target"] == tgt and (q["center"] as Vector3).distance_to(cen) < 6.0:
				g = q
				break
		if g == null:
			g = {"target": tgt, "tris": PackedVector3Array(), "center": cen}
			groups.append(g)
		g["tris"].append_array([a, b, c])
		var s := Vector3()
		for v in g["tris"]:
			s += v
		g["center"] = s / float(g["tris"].size())
	var rt: Array = j["static"][ri]["tris"]
	var box := AABB(_v(rt, 0), Vector3())
	for i in rt.size() / 3:
		box = box.expand(_v(rt, i))
	for g in groups:
		var tr: PackedVector3Array = g["tris"]
		var n := (tr[1] - tr[0]).cross(tr[2] - tr[0]).normalized()
		g["vertical"] = absf(n.y) < 0.3
		if not g["vertical"]:
			continue
		var nh := Vector3(n.x, 0, n.z).normalized()
		if (g["center"] - box.get_center()).dot(nh) < 0.0:
			nh = -nh
		var u := Vector3(-nh.z, 0, nh.x)
		var umin := INF
		var umax := -INF
		var ymin := INF
		var ymax := -INF
		for v in tr:
			umin = minf(umin, v.dot(u))
			umax = maxf(umax, v.dot(u))
			ymin = minf(ymin, v.y)
			ymax = maxf(ymax, v.y)
		g["n"] = nh
		g["u"] = u
		g["umin"] = umin
		g["umax"] = umax
		g["ymin"] = ymin
		g["ymax"] = ymax
		g["plane"] = g["center"].dot(nh)
	return groups

# jednostka: pokój (+ pokoje połączone poziomymi portalami wewnątrz domu)
func _unit(room: String) -> Dictionary:
	var w: String = ROOMS.get(room, EXT_ROOMS.get(room, ""))
	if w == "":
		return {}
	var j := _world_json(w)
	if j.is_empty() or not (room in j["rooms"]):
		return {}
	var ri: int = j["rooms"].find(room)
	# domknięcie po poziomych portalach do pokoi wewnątrz (klatka schodowa, strych) — bez zaślepek w otworach schodów
	var members := [ri]
	var qi := 0
	while qi < members.size():
		for g in _room_portals(j, members[qi]):
			if not g["vertical"] and g["target"] >= 0 and g["target"] < j["rooms"].size() \
					and not (String(j["rooms"][g["target"]]) in OUTDOOR) and not (g["target"] in members):
				members.append(g["target"])
		qi += 1
	var ports: Array = []
	var windows: Array = []
	var box := AABB()
	var first := true
	for m in members:
		for g in _room_portals(j, m):
			if g["vertical"] and not (g["target"] in members):
				g["room"] = m
				# drzwi: pod dolną krawędzią portalu (1 j. w głąb pokoju) podłoga pokoju najwyżej 1 j. niżej, wysokość
				# ≥ 3 j.; pozostałe (okna) zostają zamknięte
				var probe := Vector3(g["center"].x, float(g["ymin"]), g["center"].z) - Vector3(g["n"])
				if float(g["ymax"]) - float(g["ymin"]) >= 3.0 and _floor_under(j, members, probe):
					ports.append(g)
				else:
					windows.append(g)
		var rt: Array = j["static"][m]["tris"]
		for i in rt.size() / 3:
			if first:
				box = AABB(_v(rt, i), Vector3())
				first = false
			else:
				box = box.expand(_v(rt, i))
	if ports.is_empty():
		return {}
	return {"world": w, "members": members, "ports": ports, "windows": windows, "box": box}

func _floor_under(j: Dictionary, members: Array, p: Vector3) -> bool:
	for m in members:
		var t: Array = j["static"][m]["tris"]
		for k in t.size() / 9:
			var a := _v(t, k * 3)
			var b := _v(t, k * 3 + 1)
			var c := _v(t, k * 3 + 2)
			var n := (b - a).cross(c - a)
			if n.length_squared() < 1e-8 or absf(n.normalized().y) < 0.9:
				continue
			var yy := (a.y + b.y + c.y) / 3.0
			if yy > p.y + 0.3 or yy < p.y - 1.0:
				continue
			var a2 := Vector2(a.x, a.z)
			var b2 := Vector2(b.x, b.z)
			var c2 := Vector2(c.x, c.z)
			var q := Vector2(p.x, p.z)
			var d1 := (b2 - a2).cross(q - a2)
			var d2 := (c2 - b2).cross(q - b2)
			var d3 := (a2 - c2).cross(q - c2)
			if (d1 >= 0 and d2 >= 0 and d3 >= 0) or (d1 <= 0 and d2 <= 0 and d3 <= 0):
				return true
	return false

static func _rot_to(n_from: Vector3, n_to: Vector3) -> float:
	return atan2(n_to.x, n_to.z) - atan2(n_from.x, n_from.z)

# {"collision": {...}, "parts": [...], "caps": [...], "corridors": [...]} albo {} przy błędzie
# Etap 294: jeden pokój bez korytarzy (np. sam basen) — wszystkie drzwi zamknięte zaślepkami
func compose_single(room: String, name: String) -> Dictionary:
	var un := _unit(room)
	if un.is_empty():
		log_lines.append("dom złożony: brak pokoju %s" % room)
		return {}
	return _build_data([{"unit": un, "xf": Transform3D(), "used": {}}], [], name)

# with_rooms (Etap 294): pokoje spoza losowania (EXT_ROOMS) postawione jako pierwsze — dom z basenem
func compose(seed_value: int, n_units: int, name: String, with_rooms: Array = []) -> Dictionary:
	rng.seed = seed_value
	var names: Array = ROOMS.keys()
	names.sort()
	for i in range(names.size() - 1, 0, -1):
		var k := rng.randi() % (i + 1)
		var tmp = names[i]
		names[i] = names[k]
		names[k] = tmp
	var units: Array = []      # {unit, xf, used: {port_i: korytarz}}
	var boxes: Array = []      # [AABB świata, jednostka albo -1 dla korytarza]
	var corridors: Array = []
	var used_rooms := {}
	# kandydaci: jednostki z co najmniej 2 portalami najpierw (drzewo rośnie dalej), pojedyncze portale na końcu
	var cand: Array = []
	for nm in names:
		var u0 := _unit(nm)
		if not u0.is_empty():
			cand.append(u0)
	var forced: Array = []
	for nm in with_rooms:
		var uf := _unit(String(nm))
		if not uf.is_empty():
			forced.append(uf)
	var multi := cand.filter(func(x): return x["ports"].size() >= 2)
	var single := cand.filter(func(x): return x["ports"].size() < 2)
	for un in forced + multi + single:
		if units.size() >= n_units:
			break
		var rnames: Array = []
		for m in un["members"]:
			rnames.append(String(_world_json(un["world"])["rooms"][m]))
		var dup := false
		for r in rnames:
			if used_rooms.has(r):
				dup = true
		if dup:
			continue
		if units.is_empty():
			units.append({"unit": un, "xf": Transform3D(), "used": {}})
			boxes.append([un["box"], 0])
		else:
			var ok := false
			for attempt in 120:
				var ua_i := rng.randi() % units.size()
				var ua: Dictionary = units[ua_i]
				var free_a: Array = []
				for pi in ua["unit"]["ports"].size():
					if not ua["used"].has(pi):
						free_a.append(pi)
				if free_a.is_empty():
					continue
				var pa_i: int = free_a[rng.randi() % free_a.size()]
				var pb_i: int = rng.randi() % un["ports"].size()
				var pa: Dictionary = ua["unit"]["ports"][pa_i]
				var pb: Dictionary = un["ports"][pb_i]
				var xa: Transform3D = ua["xf"]
				var na: Vector3 = xa.basis * Vector3(pa["n"])
				var ca: Vector3 = xa * Vector3(pa["center"])
				var ya: float = float(pa["ymin"]) + xa.origin.y   # obrót tylko wokół Y
				var bas := Basis(Vector3.UP, _rot_to(pb["n"], -na))
				var length := rng.randf_range(8.0, 14.0) + 4.0 * float(attempt / 10)   # dłuższe, gdy blisko pokoje
				var cb_rot: Vector3 = bas * Vector3(pb["center"])
				var target := ca + na * length
				var xb := Transform3D(bas, Vector3(target.x - cb_rot.x, ya - float(pb["ymin"]), target.z - cb_rot.z))
				var bbox: AABB = xb * AABB(un["box"])
				var corr := _corridor(xa, pa, xb, pb)
				var cbox: AABB = corr["box"]
				var clash := false
				var mid: AABB = corr["mid"]
				if rects_ok(corr) and bbox.intersects(mid) and _tris_hit_box(un, xb, mid.grow(-0.2)):
					clash = true   # komora w geometrii pokoju B
				for e in boxes:
					var ob: AABB = e[0]
					if ob.grow(1.0).intersects(bbox):
						clash = true
						break
					if int(e[1]) != ua_i and ob.grow(-0.3).intersects(cbox.grow(-0.3)):
						clash = true
						break
					if int(e[1]) == ua_i and mid.size != Vector3() and ob.intersects(mid) \
							and _tris_hit_box(ua["unit"], xa, mid.grow(-0.2)):
						clash = true   # komora w geometrii pokoju A (dokładnie: trójkąty, nie prostopadłościan)
						break
				if clash:
					continue
				var ci := corridors.size()
				corr["a"] = ua_i
				corr["pa"] = pa_i
				corr["b"] = units.size()
				corr["pb"] = pb_i
				corridors.append(corr)
				ua["used"][pa_i] = ci
				units.append({"unit": un, "xf": xb, "used": {pb_i: ci}})
				boxes.append([bbox, units.size() - 1])
				boxes.append([cbox, -1])
				ok = true
				break
			if not ok:
				continue
		for r in rnames:
			used_rooms[r] = true
	if units.size() < 2:
		log_lines.append("dom złożony: za mało pokoi (%d)" % units.size())
		return {}
	return _build_data(units, corridors, name)

# korytarz od prostokąta portalu A do prostokąta portalu B (układ świata)
# Etap 288: korytarz z komorą — przekroje: drzwi A, drzwi A + 0.8 j., komora (szerokość ≥ 9 j., wysokość drzwi + 3 j.)
# od 2.5 j. do L − 2.5 j., drzwi B − 0.8 j., drzwi B; między przekrojami cztery ściany (lejek na wejściu i wyjściu)
const NECK := 0.8
const FUNNEL := 2.5
const CHAMBER_W := 9.0
const CHAMBER_H := 3.0

func _corridor(xa: Transform3D, pa: Dictionary, xb: Transform3D, pb: Dictionary) -> Dictionary:
	var ca := _rect(xa, pa, false)
	var cb := _rect(xb, pb, true)
	var a_mid: Vector3 = (ca[0] + ca[1]) / 2.0
	var b_mid: Vector3 = (cb[0] + cb[1]) / 2.0
	var along := Vector3(b_mid.x - a_mid.x, 0, b_mid.z - a_mid.z)
	var length := along.length()
	along = along.normalized()
	var rects: Array = [ca]
	if length > 2.0 * FUNNEL + 1.0:
		var u: Vector3 = (ca[1] - ca[0]).normalized()
		var wa: float = (ca[1] - ca[0]).length()
		var wb: float = (cb[1] - cb[0]).length()
		var w := maxf(CHAMBER_W, maxf(wa, wb) + 4.0)
		var floor_y := minf(ca[0].y, cb[0].y)
		var top := maxf(ca[2].y, cb[2].y) + CHAMBER_H
		rects.append(_shift(ca, along * NECK))
		for d in [FUNNEL, length - FUNNEL]:
			var c: Vector3 = a_mid + along * float(d)
			rects.append([Vector3(c.x, floor_y, c.z) - u * w / 2.0, Vector3(c.x, floor_y, c.z) + u * w / 2.0,
				Vector3(c.x, top, c.z) + u * w / 2.0, Vector3(c.x, top, c.z) - u * w / 2.0])
		rects.append(_shift(cb, -along * NECK))
	rects.append(cb)
	var box := AABB(ca[0], Vector3())
	for r in rects:
		for p in r:
			box = box.expand(p)
	# komora (bez szyjek) nie może wchodzić w bryły pokoi A i B
	var mid := AABB(rects[0][0], Vector3())
	if rects.size() > 2:
		mid = AABB(rects[2][0], Vector3())
		for r in rects.slice(2, rects.size() - 2):
			for p in r:
				mid = mid.expand(p)
	return {"ra": ca, "rb": cb, "rects": rects, "box": box, "mid": mid, "along": along}

# czy któryś trójkąt statyczny jednostki (po przekształceniu) przecina prostopadłościan
func _tris_hit_box(un: Dictionary, xf: Transform3D, box: AABB) -> bool:
	var j := _world_json(un["world"])
	var inv := xf.affine_inverse()
	var lb: AABB = inv * box   # obrót tylko wokół Y — prostopadłościan w układzie domu (nieco większy przy kącie ≠ 90°)
	var corners: Array = []
	for i in 8:
		corners.append(lb.get_endpoint(i))
	for m in un["members"]:
		var t: Array = j["static"][m]["tris"]
		for k in t.size() / 9:
			var a := _v(t, k * 3)
			var b := _v(t, k * 3 + 1)
			var c := _v(t, k * 3 + 2)
			var tb := AABB(a, Vector3()).expand(b).expand(c)
			if not tb.intersects(lb):
				continue
			var n := (b - a).cross(c - a)
			if n.length_squared() < 1e-10:
				continue
			var pos := false
			var neg := false
			for q in corners:
				var dd := n.dot(q - a)
				pos = pos or dd > 0.0
				neg = neg or dd < 0.0
			if pos and neg:
				return true
	return false

static func rects_ok(c: Dictionary) -> bool:
	return c["rects"].size() > 2

static func _shift(r: Array, d: Vector3) -> Array:
	return [r[0] + d, r[1] + d, r[2] + d, r[3] + d]

# narożniki prostokąta portalu: (u-, dół), (u+, dół), (u+, góra), (u-, góra); flip — kolejność dla strony B
func _rect(xf: Transform3D, p: Dictionary, flip: bool) -> Array:
	var n: Vector3 = p["n"]
	var u: Vector3 = p["u"]
	var base: Vector3 = n * float(p["plane"])
	var us := [float(p["umin"]), float(p["umax"])]
	if flip:
		us = [float(p["umax"]), float(p["umin"])]
	var out: Array = []
	for c in [[0, "ymin"], [1, "ymin"], [1, "ymax"], [0, "ymax"]]:
		out.append(xf * (base + u * float(us[c[0]]) + Vector3(0, float(p[c[1]]), 0)))
	return out

static func _quad_out(q: Array, center: Vector3) -> PackedVector3Array:
	var t := PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var n := (t[1] - t[0]).cross(t[2] - t[0])
	var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
	if n.dot(c - center) < 0.0:   # dane gry: iloczyn krawędzi na zewnątrz pokoju (sufit +y, podłoga −y — pomiar Etapu 287)
		t = PackedVector3Array([q[0], q[2], q[1], q[0], q[3], q[2]])
	return t

static func _flat(v: PackedVector3Array) -> Array:
	var out: Array = []
	for p in v:
		out.append_array([p.x, p.y, p.z])
	return out

func _build_data(units: Array, corridors: Array, name: String) -> Dictionary:
	# indeksy pokoi: jednostki (członkowie), potem korytarze
	var rooms: Array = []
	var idx := {}   # "u:member" → nowy indeks
	for ui in units.size():
		var un: Dictionary = units[ui]["unit"]
		var j := _world_json(un["world"])
		for m in un["members"]:
			idx["%d:%d" % [ui, m]] = rooms.size()
			rooms.append("r%d_%s" % [ui, String(j["rooms"][m])])
	var corr0 := rooms.size()
	for ci in corridors.size():
		rooms.append("korytarz_%d" % ci)
	var col := {"world": world_path(name), "rooms": rooms, "static": [], "portal_bsp": [], "portals": [], "objects": []}
	var parts: Array = []
	var caps: Array = []
	for ui in units.size():
		var u: Dictionary = units[ui]
		var un: Dictionary = u["unit"]
		var xf: Transform3D = u["xf"]
		var j := _world_json(un["world"])
		var conn_centers: Array = []
		var conn_w: Array = []
		for pi in un["ports"].size():
			if u["used"].has(pi):
				conn_w.append(xf * Vector3(un["ports"][pi]["center"]))
		for m in un["members"]:
			var ni: int = idx["%d:%d" % [ui, m]]
			var st: Dictionary = j["static"][m]
			var t: Array = st["tris"]
			var tris := PackedVector3Array()
			var portal := PackedInt32Array()
			var surface := PackedInt32Array()
			var object := PackedInt32Array()
			var ports_here: Array = []
			for pi in un["ports"].size():
				if int(un["ports"][pi]["room"]) == m:
					ports_here.append(pi)
			var rbox := AABB(_v(t, 0), Vector3())
			for i in t.size() / 3:
				rbox = rbox.expand(_v(t, i))
			var room_c := rbox.get_center()
			for k in t.size() / 9:
				var a := _v(t, k * 3)
				var b := _v(t, k * 3 + 1)
				var c := _v(t, k * 3 + 2)
				var tg := int(st["portal"][k])
				var sv := int(st["surface"][k])
				if tg >= 0:
					var key := "%d:%d" % [ui, tg]
					if idx.has(key):
						tg = idx[key]   # portal wewnątrz jednostki
					else:
						var cen := (a + b + c) / 3.0
						var best := -1
						var bd := 6.0
						for pi in ports_here:
							var p: Dictionary = un["ports"][pi]
							if p["target"] == tg and Vector3(p["center"]).distance_to(cen) < bd:
								bd = Vector3(p["center"]).distance_to(cen)
								best = pi
						if best >= 0 and u["used"].has(best):
							tg = corr0 + int(u["used"][best])
						else:
							# zamknięty portal: zostaje tylko strona z normalną na zewnątrz pokoju (jak ściany w danych
							# gry); druga kopia wielokąta (portal jest w BSP dwustronnie) wypada
							if (b - a).cross(c - a).dot(cen - room_c) < 0.0:
								continue
							tg = -1
							sv = WALL_SURFACE
				tris.append_array([xf * a, xf * b, xf * c])
				portal.append(tg)
				surface.append(sv)
				object.append(int(st["object"][k]))
			# obiekty z własnym BSP (okna, drzwi, rolety…) jako stałe ściany — w domu złożonym bez działania; drzwi przy
			# połączonych portalach i warianty „dark” pominięte (jak w obrazie)
			for o in j["objects"]:
				if int(o.get("room", -1)) != m or not o.has("tris") or not bool(o.get("collide", true)):
					continue
				if _dropped(String(o.get("mesh", o.get("name", ""))), _centroid(o["tris"], xf), conn_w):
					continue
				var ot: Array = o["tris"]
				for k in ot.size() / 9:
					tris.append_array([xf * _v(ot, k * 3), xf * _v(ot, k * 3 + 1), xf * _v(ot, k * 3 + 2)])
					portal.append(-1)
					surface.append(int(o["surface"][k]) if o.has("surface") and k < o["surface"].size() else WALL_SURFACE)
					object.append(0)
			col["static"].append({"tris": _flat(tris), "portal": Array(portal), "surface": Array(surface), "object": Array(object)})
			# portal_bsp: portale wewnątrz jednostki i do korytarzy
			var pbt := PackedVector3Array()
			var pbp := PackedInt32Array()
			for g in _room_portals(j, m):
				var key2 := "%d:%d" % [ui, int(g["target"])]
				var tgt := -1
				if idx.has(key2):
					tgt = idx[key2]
				else:
					for pi in ports_here:
						var p2: Dictionary = un["ports"][pi]
						if p2["target"] == g["target"] and Vector3(p2["center"]).distance_to(g["center"]) < 0.01 and u["used"].has(pi):
							tgt = corr0 + int(u["used"][pi])
				if tgt < 0:
					continue
				for v in g["tris"]:
					pbt.append(xf * v)
				for q in (g["tris"] as PackedVector3Array).size() / 3:
					pbp.append(tgt)
			col["portal_bsp"].append({"tris": _flat(pbt), "portal": Array(pbp), "surface": _zeros(pbp.size()), "object": _zeros(pbp.size())})
			# portale do routera AI i malowania z danych domu (układ gry: z = −z), przekształcone jak część
			var mname := String(j["rooms"][m])
			for pt in j.get("portals", []):
				if String(pt["room"]) != mname:
					continue
				var ti: int = j["rooms"].find(String(pt["portal_room"]))
				if not idx.has("%d:%d" % [ui, ti]):
					continue
				var pp: Array = pt["position"]
				var pa: Array = pt["axis_z"]
				var gp: Vector3 = xf * Vector3(pp[0], pp[1], -pp[2])
				var ga: Vector3 = xf.basis * Vector3(pa[0], pa[1], -pa[2])
				col["portals"].append({"room": rooms[ni], "portal_room": rooms[idx["%d:%d" % [ui, ti]]],
					"portal_type": int(pt["portal_type"]), "position": [gp.x, gp.y, -gp.z], "axis_z": [ga.x, ga.y, -ga.z]})
		# zaślepki niewykorzystanych portali, środki połączonych (do pomijania drzwi)
		for pi in un["ports"].size():
			var p3: Dictionary = un["ports"][pi]
			if u["used"].has(pi):
				conn_centers.append(_flat(PackedVector3Array([xf * Vector3(p3["center"])])))
			else:
				var ct := PackedVector3Array()
				for v in p3["tris"]:
					ct.append(xf * v)
				caps.append({"part": ui, "tris": _flat(ct)})
		for g in un["windows"]:
			var cw2 := PackedVector3Array()
			for v in g["tris"]:
				cw2.append(xf * v)
			caps.append({"part": ui, "tris": _flat(cw2)})
		# zaślepki portali niepionowych do pokoi spoza jednostki
		for m in un["members"]:
			for g in _room_portals(j, m):
				if not g["vertical"] and not idx.has("%d:%d" % [ui, int(g["target"])]):
					var ct2 := PackedVector3Array()
					for v in g["tris"]:
						ct2.append(xf * v)
					caps.append({"part": ui, "tris": _flat(ct2)})
		var rn: Array = []
		var nn: Array = []
		for m in un["members"]:
			rn.append(String(j["rooms"][m]))
			nn.append(rooms[idx["%d:%d" % [ui, m]]])
		parts.append({"world": un["world"], "world_file": String(j.get("world", "")), "rooms": rn, "new": nn,
			"xform": _xf_arr(xf), "connected": conn_centers})
	# korytarze
	var cdata: Array = []
	for ci in corridors.size():
		var c: Dictionary = corridors[ci]
		var ra: Array = c["ra"]
		var rb: Array = c["rb"]
		var rects: Array = c["rects"]
		# ściany kolejno: odcinek po odcinku, w odcinku podłoga, bok, sufit, bok (materiały w build_house)
		var walls := PackedVector3Array()
		var outline: Array = []
		for si in rects.size() - 1:
			var r0: Array = rects[si]
			var r1: Array = rects[si + 1]
			var cen := Vector3()
			for p in r0 + r1:
				cen += p
			cen /= 8.0
			for k in 4:
				walls.append_array(_quad_out([r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]], cen))
			outline.append_array([r0[0].x, r0[0].y, r0[0].z, r1[0].x, r1[0].y, r1[0].z,
				r0[1].x, r0[1].y, r0[1].z, r1[1].x, r1[1].y, r1[1].z])
		var ri := corr0 + ci
		var tris := PackedVector3Array(walls)
		var portal := PackedInt32Array()
		var surface := PackedInt32Array()
		for k in walls.size() / 3:
			portal.append(-1)
			surface.append(WALL_SURFACE)
		var pbt := PackedVector3Array()
		var pbp := PackedInt32Array()
		for side in [["a", "pa", ra], ["b", "pb", rb]]:
			var ui2: int = c[side[0]]
			var un2: Dictionary = units[ui2]["unit"]
			var p4: Dictionary = un2["ports"][c[side[1]]]
			var tgt: int = idx["%d:%d" % [ui2, int(p4["room"])]]
			var xf2: Transform3D = units[ui2]["xf"]
			var pt := PackedVector3Array()
			for v in p4["tris"]:
				pt.append(xf2 * v)
			for k in pt.size() / 3:
				# obie strony jak w danych gry (wielokąt portalu w statycznym BSP dwukrotnie)
				tris.append_array([pt[k * 3], pt[k * 3 + 1], pt[k * 3 + 2], pt[k * 3], pt[k * 3 + 2], pt[k * 3 + 1]])
				portal.append_array([tgt, tgt])
				surface.append_array([0, 0])
				pbt.append_array([pt[k * 3], pt[k * 3 + 1], pt[k * 3 + 2]])
				pbp.append(tgt)
			var cp: Vector3 = (side[2][0] + side[2][2]) / 2.0
			var nn: Vector3 = xf2.basis * Vector3(p4["n"])   # oś portalu = normalna (jak axis_z portali z danych)
			for pr in [[rooms[ri], rooms[tgt]], [rooms[tgt], rooms[ri]]]:
				col["portals"].append({"room": pr[0], "portal_room": pr[1], "portal_type": 0,
					"position": [cp.x, cp.y, -cp.z], "axis_z": [nn.x, nn.y, -nn.z]})
		col["static"].append({"tris": _flat(tris), "portal": Array(portal), "surface": Array(surface), "object": _zeros(portal.size())})
		col["portal_bsp"].append({"tris": _flat(pbt), "portal": Array(pbp), "surface": _zeros(pbp.size()), "object": _zeros(pbp.size())})
		var al: Vector3 = c["along"]
		cdata.append({"part": c["a"], "walls": _flat(walls), "name": rooms[ri], "outline": outline,
			"along": [al.x, al.y, al.z]})
	log_lines.append("%s: %d pokoi, %d korytarzy, %d zaślepek" % [name, corr0, corridors.size(), caps.size()])
	return {"name": name, "collision": col, "parts": parts, "caps": caps, "corridors": cdata}

static func _centroid(flat: Array, xf: Transform3D) -> Vector3:
	var s := Vector3()
	var n := flat.size() / 3
	for i in n:
		s += _v(flat, i)
	return xf * (s / float(maxi(n, 1)))

static func _dropped(name: String, center: Vector3, conn: Array) -> bool:
	var low := name.to_lower()
	for p in DROP_ALWAYS:
		if low.begins_with(p):
			return true
	for p in DROP_NEAR:
		if low.begins_with(p):
			for c in conn:
				if (c as Vector3).distance_to(center) < 4.0:
					return true
	return false

static func _zeros(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(0)
	return a

static func _xf_arr(x: Transform3D) -> Array:
	return [x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z,
		x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z]

static func arr_xf(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])),
		Vector3(a[9], a[10], a[11]))

static func save(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(SAVE_DIR.path_join(String(data["name"]) + "_dom.json"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true

# ------------------------------------------------------------------ obraz

const DROP_ALWAYS := ["dark"]
const DROP_NEAR := ["door", "handle"]

static func build_house(world: String) -> Node3D:
	var data := load_data(world)
	var root := Node3D.new()
	root.name = "House"
	if data.is_empty():
		return root
	var mats := {}
	var pi := 0
	for part in data["parts"]:
		var xf := arr_xf(part["xform"])
		var conn: Array = []
		for c in part["connected"]:
			conn.append(Vector3(c[0], c[1], c[2]))
		var ps = load(_glb_path(String(part["world"])))
		if not (ps is PackedScene):
			continue
		var inst: Node = (ps as PackedScene).instantiate()
		var rooms: Array = part["rooms"]
		var meshes: Array = inst.find_children("*", "MeshInstance3D", true, false)
		for mi in meshes:
			var m: MeshInstance3D = mi
			var ex = m.get_meta("extras") if m.has_meta("extras") else {}
			if not (ex is Dictionary) or not (String(ex.get("room", "")) in rooms):
				continue
			var low := String(m.name).to_lower()
			var rel := _rel_xf(m, inst)
			var wx: Transform3D = xf * rel
			if _dropped(low, wx * m.get_aabb().get_center(), conn):
				continue
			var e2: Dictionary = (ex as Dictionary).duplicate()
			e2["room"] = part["new"][rooms.find(String(ex.get("room", "")))]
			var nm := MeshInstance3D.new()
			nm.mesh = m.mesh
			for s in m.get_surface_override_material_count():
				nm.set_surface_override_material(s, m.get_surface_override_material(s))
			nm.name = "p%d_%s" % [pi, m.name]
			nm.transform = wx
			if is_ext_world(String(part["world"])):
				_ext_water_fx(nm, low)
			nm.set_meta("extras", e2)
			root.add_child(nm, true)
			# materiały korytarzy i zaślepek z pokoju części: ściana, podłoga, sufit (pierwsza siatka o tej nazwie)
			for kind in ["wall", "floor", "ceiling"]:
				var mk := "%d:%s" % [pi, kind]
				if not mats.has(mk) and low.begins_with(kind) and m.mesh and m.mesh.get_surface_count() > 0:
					var mt = m.get_active_material(0)
					if mt is BaseMaterial3D:
						var md: BaseMaterial3D = mt.duplicate()
						md.cull_mode = BaseMaterial3D.CULL_DISABLED
						mats[mk] = md
		inst.free()
		pi += 1
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color(0.55, 0.5, 0.45)
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	for c in data["corridors"]:
		var w: Array = c["walls"]   # odcinki po 4 ściany po 2 trójkąty: podłoga, bok, sufit, bok (_build_data)
		var al: Array = c.get("along", [0, 0, 0])
		var along := Vector3(al[0], al[1], al[2])
		var wall: Material = mats.get("%d:wall" % int(c["part"]), fallback)
		var kinds := ["floor", "wall", "ceiling", "wall"]
		for kq in 4:
			var flat: Array = []
			for q in range(kq, w.size() / 18, 4):
				flat.append_array(w.slice(q * 18, q * 18 + 18))
			var mt2: Material = mats.get("%d:%s" % [int(c["part"]), kinds[kq]], wall)
			root.add_child(_mesh_node(flat, mt2, "%s_%d" % [c["name"], kq], String(c["name"]), along), true)
	var k := 0
	for c in data["caps"]:
		var room: String = data["parts"][int(c["part"])]["new"][0]
		root.add_child(_mesh_node(c["tris"], mats.get("%d:wall" % int(c["part"]), fallback), "zaslepka_%d" % k, room), true)
		k += 1
	return root

# Etap 310 [rozszerzenie]: woda basenów Rozszerzonego — shader falującej, przejrzystej wody zamiast płaskiej tekstury
# (wyglądała jak tafla lodu) i ruchome kaustyki (drugi przebieg) na kaflach niecki i brodzika pod lustrem wody.
# Rozpoznanie po nazwach siatek z tools/modele/basen*.py: *water — woda, basin_* / kids_* — niecka (lustro −0.6 / −0.3).
const WATER_SHADER := preload("res://shaders/ext_woda.gdshader")
const CAUSTIC_SHADER := preload("res://shaders/ext_kaustyki.gdshader")
static var _water_mat: ShaderMaterial = null

static func _ext_water_fx(nm: MeshInstance3D, low: String) -> void:
	if nm.mesh == null or OS.has_environment("OA_OLD_WATER"):
		return
	var base := low.get_slice(".", 0)
	if base.ends_with("water"):
		if _water_mat == null:
			_water_mat = ShaderMaterial.new()
			_water_mat.shader = WATER_SHADER
		for s in nm.mesh.get_surface_count():
			nm.set_surface_override_material(s, _water_mat)
		nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if not (base.begins_with("basin_") or base.begins_with("kids_")):
		return
	var wy := -0.3 if base.begins_with("kids_") else -0.6
	for s in nm.mesh.get_surface_count():
		var src := nm.get_active_material(s)
		if not (src is BaseMaterial3D):
			continue
		var md: BaseMaterial3D = src.duplicate()
		var cm := ShaderMaterial.new()
		cm.shader = CAUSTIC_SHADER
		cm.set_shader_parameter("water_y", wy)
		md.next_pass = cm
		nm.set_surface_override_material(s, md)

static func _rel_xf(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	if top is Node3D:
		t = (top as Node3D).transform * t
	return t

# siatka z trójkątów (płaskie UV co 4 j., kolor wierzchołków jak przeciętne malowanie ściany)
# along ≠ 0: ściana korytarza — u wzdłuż korytarza, v w pionie (pasy tapety pionowo); podłoga / sufit — u, v w poziomie
static func _mesh_node(flat: Array, mat: Material, nm: String, room: String, along := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in flat.size() / 9:
		var a := Vector3(flat[k * 9], flat[k * 9 + 1], flat[k * 9 + 2])
		var b := Vector3(flat[k * 9 + 3], flat[k * 9 + 4], flat[k * 9 + 5])
		var c := Vector3(flat[k * 9 + 6], flat[k * 9 + 7], flat[k * 9 + 8])
		var n := (b - a).cross(c - a).normalized()
		var ax := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP
		var t1 := n.cross(ax).normalized()
		var t2 := n.cross(t1)
		if along != Vector3.ZERO and absf(n.y) < 0.5:
			t1 = along
			t2 = Vector3.DOWN
		elif along != Vector3.ZERO:
			t1 = along
			t2 = Vector3(-along.z, 0, along.x)
		for v in [a, b, c]:
			st.set_normal(-n)
			st.set_color(Color(0.5, 0.5, 0.5))
			st.set_uv(Vector2(v.dot(t1), v.dot(t2)) / 4.0)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.set_surface_override_material(0, mat)
	mi.name = nm
	mi.set_meta("extras", {"room": room, "ccf_static": true})
	return mi
