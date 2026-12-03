class_name OaProps
extends RefCounted
# Śmigła samolotu w locie (AirCraft.type) — Etap 94 (audyt R19). Opis: docs/FLIGHT_MODEL.md, punkt 7.
#
# [kod] Initialize (0x10002a73…0x10002b53): węzeł „propeller” z dziećmi „prop1” (łopaty) i „prop2” (tarcza
# rozmycia) — rekord +0x570 {węzeł, A, B}; bez niego do 4 węzłów „propeller%d” (0…3) z dziećmi „prop%d”
# 2i + 1 i 2i + 2 (rekordy co 16 bajtów).
# [kod] Krok fizyki (0x100046ca…0x100047af), przy zdrowiu > 0: węzeł i obraca się o
# kąt = dt·rpm (+0x560)·120/(1 + 0.3·i) wokół osi z (obrót wierszy macierzy jak 0x10002390, M·Rz — oś z rodzica
# przez początek węzła).
# [kod] Wygląd (0x1000689b…0x100069a8): rpm ≤ 0.1 — A widoczne, B ukryte; inaczej f = min(1, (rpm − 0.1)·3):
# B — SetColor((0, 0, 0, f − 1)) i widoczne, A — SetColor((0, 0, 0, −f)) i widoczne, a przy f ≥ 1 ukryte.
# SetColor dodaje kolor do kolorów wierzchołków z obcięciem do [0, 1] (Cc 0x10019a25), więc krycie B = f,
# A = 1 − f (alfa wierzchołków = 1: gałąź z farbą ustawia 1.0, bez farby alfa materiału +0x40, a < 1 ma tylko 10
# z 10 382 materiałów — bariery i particleobj, nie śmigła [kod + pomiar Etapu 182, FILE_FORMATS]).
# Port: model jest spłaszczony (wszystkie węzły CCF to dzieci korzenia modelu), więc łopaty i tarcza są obracane
# wokół osi z modelu przez początek węzła „propeller…” [kod: hierarchia w CCF]; krycie przez kopię materiału
# powierzchni (albedo.a), odświeżaną, gdy kamuflaż podmieni materiał. Kierunek obrotu: kąt z gry θ → obrót Godota
# o −θ [kod + rachunek: obrót wierszowy z prawej (x' = c·x + s·y, 0x10002390) to w kolumnach Rz(−θ); odbicie z
# nie zmienia obrotu wokół z].

static func setup(model: Node3D) -> Array:
	var recs: Array = []
	if model == null:
		return recs
	var by := {}
	for n in model.find_children("*", "Node3D", true, false):
		by[String(n.name).to_lower()] = n
	var names: Array = []
	if by.has("propeller"):
		names.append(["propeller", "prop1", "prop2"])
	else:
		for i in 4:
			if by.has("propeller%d" % i):
				names.append(["propeller%d" % i, "prop%d" % (2 * i + 1), "prop%d" % (2 * i + 2)])
			else:
				break   # pętla Initialize kończy się na pierwszym brakującym węźle [kod 0x10002af2]
	# Etap 289 (E8) [rozszerzenie]: wirniki śmigłowca — „rotor” (rotor1 łopaty, rotor2 tarcza; oś pionowa modelu,
	# 40 rad/s przy pełnych obrotach) i „rotor_tail” (rotor_tail1 / rotor_tail2; oś x, 160 rad/s)
	var axes: Array = []
	for i in names.size():
		axes.append([Vector3.BACK, 120.0 / (1.0 + 0.3 * i)])
	# Etap 291: oś wirnika = oś y węzła (wirniki pochylone, np. przeplatające się Kolibri); „rotor_b” — drugi wirnik
	# nośny (rotor_b1 / rotor_b2) obracający się w przeciwną stronę
	if by.has("rotor"):
		names.append(["rotor", "rotor1", "rotor2"])
		axes.append([_rel(model, by["rotor"]).basis.y.normalized(), 40.0])
	if by.has("rotor_b"):
		names.append(["rotor_b", "rotor_b1", "rotor_b2"])
		axes.append([_rel(model, by["rotor_b"]).basis.y.normalized(), -40.0])
	if by.has("rotor_tail"):
		names.append(["rotor_tail", "rotor_tail1", "rotor_tail2"])
		axes.append([Vector3.RIGHT, 160.0])
	for i in names.size():
		var pn: Node3D = by[names[i][0]]
		var rec := {"i": i, "o": _rel(model, pn).origin, "ang": 0.0, "parts": [], "axis": axes[i][0], "k": axes[i][1]}
		for k in [1, 2]:
			var mn = by.get(names[i][k])
			if mn is Node3D:
				rec["parts"].append({"node": mn, "base": _rel(model, mn), "blur": k == 2,
					"pinv": _rel(model, (mn as Node3D).get_parent() as Node3D).affine_inverse() if (mn as Node3D).get_parent() != model else Transform3D.IDENTITY})
			else:
				rec["parts"].append(null)
		recs.append(rec)
	return recs

# przekształcenie węzła względem modelu (bez global_transform — działa też poza drzewem sceny)
static func _rel(model: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p: Node = n
	while p != null and p != model:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

static func step(model: Node3D, recs: Array, rpm: float, dt: float, alive: bool) -> void:
	if model == null or recs.is_empty():
		return
	var f := -1.0
	if rpm > 0.1:
		f = minf(1.0, (rpm - 0.1) * 3.0)
	for rec in recs:
		if alive:
			rec["ang"] = fmod(float(rec["ang"]) + dt * rpm * float(rec.get("k", 120.0 / (1.0 + 0.3 * float(rec["i"])))), TAU)
		var o: Vector3 = rec["o"]
		var rot := Transform3D(Basis(rec.get("axis", Vector3.BACK), -float(rec["ang"])), Vector3.ZERO)
		var piv := Transform3D(Basis(), o) * rot * Transform3D(Basis(), -o)
		for p in rec["parts"]:
			if p == null or not is_instance_valid(p["node"]):
				continue
			var n: Node3D = p["node"]
			# węzły modelu są zwykle dziećmi korzenia (spłaszczone CCF); inaczej przeliczenie do układu rodzica
			n.transform = (p["pinv"] as Transform3D) * piv * (p["base"] as Transform3D)
			if f < 0.0:
				n.visible = not p["blur"]
				_alpha(n, 1.0)
			elif p["blur"]:
				n.visible = true
				_alpha(n, f)
			else:
				n.visible = f < 1.0
				_alpha(n, 1.0 - f)

# krycie powierzchni: kopia bieżącego materiału (także nadpisanego przez kamuflaż — set_surface_override_material
# w OaSkins.apply_skin) z przezroczystością; przy kryciu 1 wraca materiał źródłowy
static func _alpha(n: Node3D, a: float) -> void:
	if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
		return
	var mi := n as MeshInstance3D
	for si in mi.mesh.get_surface_count():
		var cur := mi.get_surface_override_material(si) as BaseMaterial3D
		var mine := cur != null and cur.has_meta("oa_prop_src")
		var base: BaseMaterial3D = cur.get_meta("oa_prop_src") if mine else (cur if cur != null else mi.mesh.surface_get_material(si) as BaseMaterial3D)
		if base == null:
			continue
		if a >= 1.0:
			if mine:
				mi.set_surface_override_material(si, null if base == mi.mesh.surface_get_material(si) else base)
			continue
		if not mine:
			cur = base.duplicate() as BaseMaterial3D
			cur.set_meta("oa_prop_src", base)
			cur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mi.set_surface_override_material(si, cur)
		var c := base.albedo_color
		c.a = base.albedo_color.a * clampf(a, 0.0, 1.0)
		cur.albedo_color = c
