extends SceneTree
# Etap 90 (audyt R15): OaProjector — osie CcAxisRot::FromDirection (Cc 0x1002bb10, 0x1002bb50) i test trójkątów
# PaintProjection / PaintObject (Cc 0x10004190, 0x10004a10). Uruchomienie: --headless --script tests/projector_test.gd
func _initialize() -> void:
	var fails := [0]
	var ok := func(n: String, c: bool) -> void:
		print(("OK   " if c else "FAIL ") + n)
		if not c:
			fails[0] += 1
	var near := func(a: Vector3, b: Vector3) -> bool:
		return a.distance_to(b) < 1e-5
	# kierunek dowolny: osie ortonormalne, Z = d̂, X poziome
	var d := Vector3(0.3, -0.5, 0.8).normalized()
	var ax: Array = OaProjector.axes_from_direction(d)
	var X: Vector3 = ax[0]
	var Y: Vector3 = ax[1]
	var Z: Vector3 = ax[2]
	ok.call("Z = d̂", near.call(Z, d))
	ok.call("X poziome, ortonormalne", absf(X.y) < 1e-6 and absf(X.length() - 1.0) < 1e-6 and absf(Y.length() - 1.0) < 1e-6
		and absf(X.dot(Y)) < 1e-6 and absf(X.dot(Z)) < 1e-6 and absf(Y.dot(Z)) < 1e-6)
	# w dół (woda): kąt x = −π/2, kąt y = atan2(0, 0) = 0 → w grze X = (1, 0, 0), Y = (0, 0, 1) → Godot Y = (0, 0, −1)
	var dn: Array = OaProjector.axes_from_direction(Vector3.DOWN)
	ok.call("w dół: X = (1,0,0), Y = (0,0,−1), Z = (0,−1,0)", near.call(dn[0], Vector3(1, 0, 0)) and near.call(dn[1], Vector3(0, 0, -1)) and near.call(dn[2], Vector3(0, -1, 0)))
	# kierunek zerowy: kąty 0 → macierz jednostkowa w grze; Z gry = −Z Godota
	var z0: Array = OaProjector.axes_from_direction(Vector3.ZERO)
	ok.call("kierunek 0: osie jednostkowe gry", near.call(z0[0], Vector3(1, 0, 0)) and near.call(z0[1], Vector3(0, 1, 0)) and near.call(z0[2], Vector3(0, 0, -1)))
	# podłoga 4×4 z dwóch trójkątów (materiał 1) i trójkąt wody (15) obok; rzutnik w dół z 0.1 nad podłogą
	var t := PackedVector3Array([Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2),
		Vector3(10, 0, 10), Vector3(11, 0, 10), Vector3(10, 0, 11),
		Vector3(-2, 3, -2), Vector3(2, 3, -2), Vector3(2, 3, 2)])
	var s := PackedInt32Array([1, 1, 15, 1])
	var pt := PackedInt32Array([-1, -1, -1, -1])
	var r: Dictionary = OaProjector.paint(t, s, pt, Vector3(0, 0.1, 0), dn, 0.5, 0.5, 0.8, {15: "", 5: "szklo"}, "slad")
	ok.call("ślad: tylko 2 trójkąty podłogi (woda — NULL, sufit za głęboko, daleki poza u, v)", r.size() == 1 and r.has("slad") and (r["slad"][0] as PackedVector3Array).size() == 6)
	if r.has("slad"):
		var uv: PackedVector2Array = r["slad"][1]
		var vs: PackedVector3Array = r["slad"][0]
		# wierzchołek (2, 0, −2): u = 2·0.5/0.5 + 0.5 = 2.5; v = (−2)·(−1)·(0.5/0.5) + 0.5 = 2.5
		ok.call("uv = p·X·(0.5/sx) + 0.5", absf(uv[1].x - 2.5) < 1e-5 and absf(uv[1].y - 2.5) < 1e-5)
		var ww: PackedFloat32Array = r["slad"][3]
		ok.call("nakładka na wierzchołkach wielokąta, w = p·Z/głębokość (0.1/0.8)", vs[0].y == 0.0 and absf(ww[0] - 0.125) < 1e-6)
	var r2: Dictionary = OaProjector.paint(t, s, pt, Vector3(10.3, 0.1, 10.3), dn, 1.0, 1.0, 0.8, {15: "fala"}, "")
	ok.call("zmarszczki: tylko wielokąt wody (AddMaterial 15, bez SetTexture)", r2.size() == 1 and r2.has("fala") and (r2["fala"][0] as PackedVector3Array).size() == 3)
	var pt2 := PackedInt32Array([0, 0, -1, -1])
	var r3: Dictionary = OaProjector.paint(t, s, pt2, Vector3(0, 0.1, 0), dn, 0.5, 0.5, 0.8, {}, "slad")
	ok.call("portale pomijane", r3.is_empty())
	# Etap 250: portal w zasięgu bryły rzutu dopisuje pokój docelowy (PhOBB +0x6c, TraceBspNode 0x1003a15c); daleki nie
	var pt3 := PackedInt32Array([3, 3, 7, -1])
	var pr: Array = OaProjector.portal_rooms(t, pt3, Vector3(0, 0.1, 0), dn, 0.5, 0.5, 0.8)
	ok.call("portal_rooms: pokój 3 (portal pod rzutnikiem), bez 7 (poza u, v)", pr == [3])
	# Etap 91: warstwa światła z mapą (Cc 0x1001fdd0) — podłoga 4×4 w pokoju testowym, światło 1 j. nad (0, 0, 0)
	if OaAircraft.world_room_count() == 0:
		var fl := PackedVector3Array([Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2),
			Vector3(20, 0, 20), Vector3(21, 0, 20), Vector3(20, 0, 21)])
		var ri := OaAircraft.world_add_room("test", fl, PackedInt32Array([1, 1, 1]), PackedInt32Array([-1, -1, -1]))
		var lp: Dictionary = OaAircraft.world_light_polys(ri, Vector3(0, 1, 0), 2.0)
		var lv: PackedVector3Array = lp["v"]
		var la: PackedFloat32Array = lp["a"]
		var lu: PackedVector2Array = lp["uv"]
		ok.call("światło: 2 trójkąty podłogi (daleki poza u, v)", lv.size() == 6)
		ok.call("alfa = 1 − sin(d/R)", la.size() == 6 and absf(la[0] - (1.0 - sin(0.5))) < 1e-5)
		# wierzchołek (−2, 0, −2): T = (1, 0, 0)/√3 → u = (−2/√3 + 1)/2
		ok.call("u = ((v − L)·T + 1)/2, T = (v1 − v0)/|v1 − v0|/√(R² − d²)", lu.size() == 6 and absf(lu[0].x - (-2.0 / sqrt(3.0) + 1.0) * 0.5) < 1e-5)
		ok.call("poza zasięgiem (d ≥ R) — brak", (OaAircraft.world_light_polys(ri, Vector3(0, 2.5, 0), 2.0)["v"] as PackedVector3Array).is_empty())
		# Etap 230 (R78): ta sama warstwa z trójkątów siatki (OaLightMapLight._poly) — zgodna z BSP, kolor materiału w COLOR
		var gv := PackedVector3Array()
		var gu := PackedVector2Array()
		var gc := PackedColorArray()
		var ti := 0
		while ti + 2 < fl.size():
			OaLightMapLight._poly(fl[ti], fl[ti + 1], fl[ti + 2], Vector3(0, 1, 0), 2.0, Color(0.5, 0.25, 1.0), gv, gu, gc)
			ti += 3
		var same := gv.size() == lv.size()
		for k in mini(gv.size(), lv.size()):
			same = same and gv[k].is_equal_approx(lv[k]) and gu[k].is_equal_approx(lu[k]) and absf(gc[k].a - la[k]) < 1e-5
		ok.call("siatka: te same wielokąty, u, v i alfa co BSP", same)
		ok.call("siatka: kolor materiału (color2) w kolorze wierzchołka", gc.size() > 0 and gc[0].is_equal_approx(Color(0.5, 0.25, 1.0, gc[0].a)))
	print("projector_test: %d błędów" % fails[0])
	quit(fails[0])
