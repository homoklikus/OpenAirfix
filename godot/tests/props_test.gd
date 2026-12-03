extends SceneTree
# Etap 94 (audyt R19): śmigła — rekordy z Initialize (AirCraft.type 0x10002a73…), obrót (0x100046ca…) i przenikanie
# łopaty / tarcza (0x1000689b…). Uruchomienie: --headless --script tests/props_test.gd
func _mesh(nm: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.material = StandardMaterial3D.new()
	mi.mesh = bm
	mi.position = pos
	return mi

func _initialize() -> void:
	var fails := [0]
	var ok := func(n: String, c: bool) -> void:
		print(("OK   " if c else "FAIL ") + n)
		if not c:
			fails[0] += 1
	var root := Node3D.new()
	get_root().add_child(root)
	var m := Node3D.new()
	root.add_child(m)
	var pn := Node3D.new()
	pn.name = "propeller"
	pn.position = Vector3(0, 0, 1)
	m.add_child(pn)
	var p1 := _mesh("prop1", Vector3(0.2, 0, 1))
	var p2 := _mesh("prop2", Vector3(0, 0, 1))
	m.add_child(p1)
	m.add_child(p2)
	var recs := OaProps.setup(m)
	ok.call("jedno śmigło: węzeł propeller, prop1 + prop2", recs.size() == 1 and recs[0]["parts"][0]["node"] == p1 and recs[0]["parts"][1]["node"] == p2)
	OaProps.step(m, recs, 0.05, 0.0, true)
	ok.call("rpm ≤ 0.1: łopaty widoczne, tarcza ukryta", p1.visible and not p2.visible)
	OaProps.step(m, recs, 0.2, 0.0, true)
	var a2 := (p2.get_surface_override_material(0) as BaseMaterial3D).albedo_color.a
	var a1 := (p1.get_surface_override_material(0) as BaseMaterial3D).albedo_color.a
	ok.call("rpm 0.2: f = 0.3 — tarcza krycie 0.3, łopaty 0.7", p1.visible and p2.visible and absf(a2 - 0.3) < 1e-5 and absf(a1 - 0.7) < 1e-5)
	OaProps.step(m, recs, 0.5, 0.0, true)
	ok.call("rpm 0.5: f = 1 — łopaty ukryte, tarcza pełna", not p1.visible and p2.visible and p2.get_surface_override_material(0) == null)
	OaProps.step(m, recs, 0.05, 0.0, true)
	OaProps.step(m, recs, 0.5, 0.1, true)
	# kąt = 0.1·0.5·120 = 6 rad wokół osi z przez początek węzła propeller (0, 0, 1); łopata z (0.2, 0, 1)
	var exp := Vector3(0.2 * cos(-6.0), 0.2 * sin(-6.0), 1.0)
	ok.call("obrót dt·rpm·120 wokół osi z przez węzeł propeller", p1.position.distance_to(exp) < 1e-4)
	var before := p1.position
	OaProps.step(m, recs, 0.5, 0.1, false)
	ok.call("zestrzelony (zdrowie 0): bez obrotu", p1.position.distance_to(before) < 1e-6)
	# dwa silniki: propeller0 / propeller1, prop1…prop4; obrót drugiego wolniejszy (1 + 0.3)
	var m2 := Node3D.new()
	root.add_child(m2)
	for i in 2:
		var q := Node3D.new()
		q.name = "propeller%d" % i
		q.position = Vector3(i * 2.0 - 1.0, 0, 1)
		m2.add_child(q)
		m2.add_child(_mesh("prop%d" % (2 * i + 1), Vector3(i * 2.0 - 1.0 + 0.2, 0, 1)))
		m2.add_child(_mesh("prop%d" % (2 * i + 2), Vector3(i * 2.0 - 1.0, 0, 1)))
	var r2 := OaProps.setup(m2)
	ok.call("dwa silniki: propeller0/1 z prop1/2 i prop3/4", r2.size() == 2 and String(r2[1]["parts"][0]["node"].name) == "prop3" and String(r2[1]["parts"][1]["node"].name) == "prop4")
	OaProps.step(m2, r2, 0.05, 0.1, true)
	ok.call("drugi silnik obraca się wolniej (1 + 0.3·i)", absf(float(r2[1]["ang"]) - 0.1 * 0.05 * 120.0 / 1.3) < 1e-6 and absf(float(r2[0]["ang"]) - 0.6) < 1e-6)
	print("props_test: %d błędów" % fails[0])
	quit(fails[0])
