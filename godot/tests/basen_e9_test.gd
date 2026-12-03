# Etap 294 (E9 część 1) [rozszerzenie]: kryty basen — pokój własny (assets/rozszerzenie/swiaty/basen.glb + .json);
# Etap 295: także drugi basen (basen2 — tropikalny).
# Sprawdza: dane pokoju (drzwi jako portale, woda 15 z normalną w dół, światła, radar), szczelność kolizji samego
# basenu (promienie ze środka hali trafiają ściany, nie otwory), obraz (siatki z kolorami wierzchołków, materiały
# bez cieniowania z OaPrelit), wodę w śledzeniu odcinka (OaAircraft.trace_world: powierzchnia 15, trafienie od przodu
# przy locie w dół), dom z basenem (ziarna 1–4: basen połączony korytarzem, portale symetryczne), poziom i misję
# z generatora na basenie (żadne miejsce na wodzie ani pod nią, skrypt misji kompiluje się).
#   godot --headless --path . --script res://tests/basen_e9_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	_main.call_deferred()

static func _v(a: Array, i: int) -> Vector3:
	return Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])

# Etap 295: oba baseny — pool_hall (basen, Etap 294) i pool_hall2 (basen tropikalny wg grafiki użytkownika, bez lin
# torowych); dla każdego te same sprawdzenia, oczekiwane liczby w POOLS
const POOLS := [
	{"room": "pool_hall", "world": "basen", "water": 2, "lights": 6, "radar": 32, "meshes": 30,
		"origins": [Vector3(32, 8, 6), Vector3(4, 3.5, 22), Vector3(60, 3.5, 22), Vector3(32, 3.5, 4), Vector3(32, -2, 22)],
		"wet": [Vector3(30, 1.0, 22), Vector3(30, -2.0, 22), Vector3(30, -6.0, 22)], "mode": 1, "mode_house": 2},
	{"room": "pool_hall2", "world": "basen2", "water": 4, "lights": 18, "radar": 48, "meshes": 100,
		"origins": [Vector3(30, 9, 24), Vector3(5, 3, 10), Vector3(67, 3, 24), Vector3(30, 3, 44), Vector3(28, -2, 14),
			Vector3(7, -0.8, 38), Vector3(42, 17, 24)],
		"wet": [Vector3(56, 1.0, 24), Vector3(56, -2.0, 24), Vector3(56, -6.0, 24)], "mode": 3, "mode_house": 4},
]

func _main() -> void:
	await physics_frame
	for pc in POOLS:
		await _pool(pc)
	print("basen_e9: %d błędów" % fails)
	quit(1 if fails else 0)

func _pool(pc: Dictionary) -> void:
	var room: String = pc["room"]
	var nm: String = pc["world"]
	# 1. dane pokoju
	var ed := OaCompositeWorld.ext_data("Ext\\" + nm)
	var cw := OaCompositeWorld.new()
	var un := cw._unit(room)
	var st: Dictionary = ed.get("static", [{}])[0]
	var nwat := 0
	var wdown := true
	var waters: Array = []
	for k in st.get("surface", []).size():
		if int(st["surface"][k]) == 15:
			nwat += 1
			var t: Array = st["tris"]
			var n := (_v(t, k * 3 + 1) - _v(t, k * 3)).cross(_v(t, k * 3 + 2) - _v(t, k * 3))
			wdown = wdown and n.normalized().y < -0.99
			waters.append([_v(t, k * 3), _v(t, k * 3 + 1), _v(t, k * 3 + 2)])
	ok(not ed.is_empty() and ed["rooms"] == [room, "na_zewnatrz"] and un.get("ports", []).size() == 3
		and un.get("windows", []).size() == 0 and nwat == int(pc["water"]) and wdown and ed["lights"][room].size() == int(pc["lights"])
		and ed["radar"][room].size() == int(pc["radar"]),
		"%s — dane: drzwi %d, okna-portale %d, woda %d (normalna w dół %s), światła %d, radar %d" % [nm,
		un.get("ports", []).size(), un.get("windows", []).size(), nwat, wdown, ed.get("lights", {}).get(room, []).size(),
		ed.get("radar", {}).get(room, []).size()])
	# 2. sam basen: zamknięte drzwi, szczelność
	var d := cw.compose_single(room, "Basen_test_" + nm)
	var col: Dictionary = d.get("collision", {})
	var open := 0
	for p in col.get("static", [{}])[0].get("portal", []):
		if int(p) >= 0:
			open += 1
	var space := PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space, true)
	var faces := PackedVector3Array()
	var t0: Array = col["static"][0]["tris"]
	var surf: Array = col["static"][0]["surface"]
	for k in t0.size() / 9:
		if int(surf[k]) != 15:
			faces.append_array([_v(t0, k * 3), _v(t0, k * 3 + 1), _v(t0, k * 3 + 2)])
	var sh := PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(sh, {"faces": faces, "backface_collision": true})
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, sh)
	PhysicsServer3D.body_set_space(body, space)
	await physics_frame
	var ss := PhysicsServer3D.space_get_direct_state(space)
	var miss := 0
	var rays := 0
	for org in pc["origins"]:
		for i in 64:
			var phi := acos(1.0 - 2.0 * (i + 0.5) / 64.0)
			var th := PI * (1.0 + sqrt(5.0)) * i
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var q := PhysicsRayQueryParameters3D.create(org, org + dir * 200.0)
			q.hit_back_faces = true
			rays += 1
			if ss.intersect_ray(q).is_empty():
				miss += 1
	PhysicsServer3D.free_rid(body)
	PhysicsServer3D.free_rid(sh)
	PhysicsServer3D.free_rid(space)
	ok(not d.is_empty() and col["rooms"] == ["r0_" + room] and open == 0 and d["caps"].size() == 3 and miss == 0,
		"%s — sam basen: pokoje %s, otwarte portale %d, zaślepki %d, promienie bez trafienia %d / %d" % [nm,
		col.get("rooms", []), open, d.get("caps", []).size(), miss, rays])
	# 3. obraz
	OaCompositeWorld.save(d)
	var house := OaCompositeWorld.build_house(OaCompositeWorld.world_path("Basen_test_" + nm))
	OaPrelit.fix(house)
	var nmesh := 0
	var ncol := 0
	var nunl := 0
	var nalpha := 0
	var rooms := {}
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		nmesh += 1
		rooms[String(m.get_meta("extras", {}).get("room", ""))] = true
		var arr := m.mesh.surface_get_arrays(0)
		if arr[Mesh.ARRAY_COLOR] != null and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0:
			ncol += 1
		var mt = m.get_active_material(0)
		if mt is BaseMaterial3D and (mt as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
				and (mt as BaseMaterial3D).vertex_color_use_as_albedo:
			nunl += 1
			if (mt as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				nalpha += 1
	house.free()
	# zaślepki drzwi (build_house) mają kolor wierzchołków, ale materiał kopiowany ze ściany
	ok(nmesh >= int(pc["meshes"]) and ncol == nmesh and nunl >= nmesh - 3 and nalpha >= 1 and rooms.keys() == ["r0_" + room],
		"%s — obraz: siatki %d, z kolorami wierzchołków %d, bez cieniowania + kolor wierzchołków %d (przezroczyste %d), pokoje %s" % [
		nm, nmesh, ncol, nunl, nalpha, rooms.keys()])
	# 4. woda w śledzeniu odcinka (świat kolizji jak w misji)
	OaAircraft.clear_collision_bodies()
	OaAircraft.world_add_room("r0_" + room, PackedVector3Array(_pts(t0)), PackedInt32Array(surf),
		PackedInt32Array(col["static"][0]["portal"]))
	var w: Array = pc["wet"]
	var h: Dictionary = OaAircraft.trace_world(w[0], w[1], 0, true, false)
	var front: bool = h["hit"] and (w[1] - w[0]).dot(h["normal"] as Vector3) > 0.0
	var h2: Dictionary = OaAircraft.trace_world(w[1], w[0], 0, true, false)
	var back: bool = h2["hit"] and (w[0] - w[1]).dot(h2["normal"] as Vector3) > 0.0
	var h3: Dictionary = OaAircraft.trace_world(w[1], w[2], 0, true, false)
	OaAircraft.clear_collision_bodies()
	ok(h["hit"] and int(h["surface"]) == 15 and front and h2["hit"] and int(h2["surface"]) == 15 and not back
		and h3["hit"] and int(h3["surface"]) == 3,
		"%s — woda: w dół — powierzchnia %d, od przodu %s (w wodzie); w górę — od przodu %s (wyjście); dno — powierzchnia %d" % [
		nm, int(h["surface"]), front, back, int(h3["surface"])])
	# 5. dom z basenem
	for sd in range(1, 5):
		var cw2 := OaCompositeWorld.new()
		var d2 := cw2.compose(sd, 3, "DomBasen_test_%d" % sd, [room])
		if d2.is_empty():
			ok(false, "%s — dom z basenem %d: %s" % [nm, sd, cw2.log_lines])
			continue
		var c2: Dictionary = d2["collision"]
		var links := {}
		var bad := 0
		for i in c2["rooms"].size():
			for p in c2["static"][i]["portal"]:
				if int(p) >= c2["rooms"].size() or int(p) == i:
					bad += 1
				elif int(p) >= 0:
					links["%d>%d" % [i, int(p)]] = true
		var asym := 0
		for key in links:
			var ab: PackedStringArray = String(key).split(">")
			if not links.has("%s>%s" % [ab[1], ab[0]]):
				asym += 1
		var pi: int = c2["rooms"].find("r0_" + room)
		var pool_links := 0
		for key in links:
			if String(key).begins_with("%d>" % pi):
				pool_links += 1
		var same := JSON.stringify(OaCompositeWorld.new().compose(sd, 3, "DomBasen_test_%d" % sd, [room])) == JSON.stringify(d2)
		var plain := JSON.stringify(OaCompositeWorld.new().compose(sd, 3, "DomBasen_test_%d" % sd)).find("pool_hall") < 0
		ok(pi == 0 and pool_links >= 1 and bad == 0 and asym == 0 and same and plain,
			"%s — dom z basenem %d: pokoje %s, połączenia basenu %d, złe %d, niesymetryczne %d, powtarzalny %s, bez basenu w zwykłym %s" % [
			nm, sd, c2["rooms"], pool_links, bad, asym, same, plain])
	# 6. poziom i misja z generatora: żaden obiekt na wodzie ani pod nią; dom z basenem z generatora
	var res := ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource/Game/Missions").simplify_path()
	for sd in [21, 22, 23, 48531]:
		var lg := OaLevelGen.new()
		var wd := lg.compose_world(sd, 2, "Basen_gen_%s_%d" % [nm, sd], int(pc["mode"]))
		var g := OaLevelGen.new().generate(wd, sd, 2, "Gen_Basen_test_%s_%d" % [nm, sd])
		var wet := 0
		var nobj := 0
		var high := 0   # Etap 295: nic na kratownicach (wierzch ≥ 11.7 j.) i lampach (13.5 j.) — najwyższa podłoga: wieża 7.4 j.
		                # + znajdźki do 2.5 j. nad podłogą = 9.9 j.
		for o in g.get("lv", {}).get("objects", []):
			var p: Vector3 = o["pos"]
			var gp := Vector3(p.x, p.y, -p.z)
			nobj += 1
			if gp.y > 10.5:
				high += 1
			for tri in waters:
				if gp.y < (tri[0] as Vector3).y + 0.2 and _in_tri_xz(gp, tri):
					wet += 1
		var lvl := OaHouseLevel.save(String(g.get("name", "")), g.get("lv", {})) if not g.is_empty() else false
		var mg := OaLevelGen.new()
		var mis := mg.generate_mission_and_save(wd, sd, 2, "Misja_Basen_test_%s_%d" % [nm, sd])
		var m := OaMission.new()
		var comp := mis != "" and m.load_script(ProjectSettings.globalize_path(OaLevelGen.mission_path(mis)),
			PackedStringArray([ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR), res]), {})
		var diag := m.get_diagnostics()
		m.free()
		ok(wd != "" and nobj >= 8 and wet == 0 and high == 0 and lvl and comp and diag.is_empty(),
			"%s %d: świat %s, obiekty %d, na wodzie / pod wodą %d, wyżej niż 10.5 j. %d, misja %s, kompilacja %s %s" % [nm, sd, wd, nobj, wet, high, mis, comp, diag])
	var wh := OaLevelGen.new().compose_world(5, 1, "DomBasen_gen_" + nm, int(pc["mode_house"]))
	var dh: Dictionary = OaCompositeWorld.load_data(wh).get("collision", {})
	ok(wh != "" and dh.get("rooms", []).has("r0_" + room) and dh.get("rooms", []).size() >= 3,
		"%s — generator, dom z basenem: %s %s" % [nm, wh, dh.get("rooms", [])])

static func _in_tri_xz(p: Vector3, t: Array) -> bool:
	var q := Vector2(p.x, p.z)
	var a := Vector2(t[0].x, t[0].z)
	var b := Vector2(t[1].x, t[1].z)
	var c := Vector2(t[2].x, t[2].z)
	var d1 := (b - a).cross(q - a)
	var d2 := (c - b).cross(q - b)
	var d3 := (a - c).cross(q - c)
	return (d1 >= 0 and d2 >= 0 and d3 >= 0) or (d1 <= 0 and d2 <= 0 and d3 <= 0)

static func _pts(f: Array) -> Array:
	var out: Array = []
	for i in f.size() / 3:
		out.append(Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]))
	return out
