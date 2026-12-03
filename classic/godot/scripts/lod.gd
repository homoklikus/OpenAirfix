class_name OaLod
extends RefCounted
# Etap 101: niższe poziomy szczegółowości (ccf2gltf --all-lods, węzeł „LODs”) są w Cc osobnymi obiektami CcObject
# z własną siatką i bryłą kolizji (CcObject::CreatePhysMesh 0x10022e90 bierze siatkę obiektu, GetMesh = +0x120) —
# w scenie istnieją obok najwyższego poziomu. Pomiar w oryginale: samolot stoi na pasie bazy na wysokości siatki
# strip_LOD2 (o 0.021 wyżej niż strip_LOD1), także przy detail_objects 100 [kod + dane + pomiar]. Port rysuje tylko
# najwyższy poziom, a niższe zostawia jako niewidoczne siatki kolizyjne (meta „lod_col”).

static func mark(root: Node) -> int:
	var n := 0
	if root == null:
		return 0
	for g in root.find_children("LODs", "Node3D", true, false):
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			mi.visible = false
			if not OS.has_environment("OA_NO_LOD_COL"):   # diagnostyka Etapu 107: bez kolizji niższych LOD-ów
				mi.set_meta("lod_col", true)
			n += 1
	return n

static func is_lod(n: Node) -> bool:
	return n != null and n.has_meta("lod_col")
