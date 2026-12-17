# OpenAirfix — kamuflaże i naklejki samolotów (Etap 75).
#
# Kamuflaż (AfVehicleSkin) [kod]:
# - AfVehicleType::LoadSkins (AfEngine 0x1001a1c0): dla każdego podkatalogu Graphics\Models\<typ>\*.* (nazwa ≠ „.”)
#   konstruktor 0x10019f30 — grupa tekstur ze ścieżką Graphics\Models\<typ>\<kamuflaż>, wczytanie
#   Graphics\Models\<typ>\<typ>.ccf z tą grupą (modele thirdperson / damaged / destroyed, +0x24/+0x28/+0x2c);
#   lista +0xc8 (nowy na początek, następny +0x34).
# - GetSkinByName 0x1001a8d0: porównanie nazw (0x1007c508), NULL → pierwszy z listy.
# - AfVehicle::Initialize 0x1001afb0: SetSkin("textures") — domyślny kamuflaż to katalog Textures.
# - AfVehicle::SetSkin 0x1001b140 (vtable+0x9c, zdarzenie 0x37): brak kamuflażu albo ten sam — nic; inaczej nowe
#   instancje modeli (stare usuwane). Gracz lokalny przy objęciu pojazdu (NfPlayer 0x10059436…): zmienna
#   `playerskin` (≤ 63 znaki) → zdarzenie 0x37; `playersticker1..3` → zdarzenia 0x38 (naklejki).
# Prototyp: tekstury kamuflaży z gti2png w converted/aircraft/skins/<typ>/<kamuflaż>/<tekstura>.png (lokalnie;
# .gdignore — wczytywane jako obraz w czasie gry); model zostaje ten sam, podmieniane są tekstury materiałów
# o tej samej nazwie pliku [uproszczenie: oryginał tworzy nowe instancje CCF z inną grupą tekstur — wynik ten sam].
#
# Naklejki (AirCraft.type) [kod]:
# - SetSticker (vtable, 0x10002d00): miejsce 0 — stickertop_1/_2 (tryb 1), 1 — stickerbot_1/_2 (tryb 0),
#   2 — stickertail_1 (tryb 0) i stickertail_2 (tryb 2); rozmiar = właściwość 6 (+0xe8, góra/dół) albo 7 (+0xec,
#   ogon) typu; przy SetSkin naklejki są nakładane od nowa (0x100028d9…).
# - obiekt naklejki 0x10008630: grupa tekstur ze ścieżką User\Save\Stickers, tekstura o nazwie naklejki.
# - nałożenie 0x10008740: projektor (CcProjector) z położenia i osi węzła (GetWorldRelation); oś Z zawsze odwrócona,
#   tryb 0 — także X i Y, tryb 2 — Y; półwymiary +0xbc = +0xc0 = rozmiar·0.5, głębokość +0xc4 = 0.06; SetPartial
#   (mieszanie z alfą), PaintProjection na całym modelu.
# - CcProjector::PaintObject (Cc 0x10004a10): wierzchołek p względem projektora: u = p·X·0.5/sx + 0.5,
#   v = p·Y·0.5/sy + 0.5, w = p·Z/głębokość; trójkąt odpada, gdy wszystkie wierzchołki leżą po jednej stronie
#   u ∉ [0, 1], v ∉ [0, 1] albo w ∉ [−1, 1] (porównania z 0, 1, −1).
# Prototyp: nakładka — kopia trójkątów modelu objętych projektorem z UV (u, v) i w, rysowana jak warstwa
# (RenderLayerPolys 0x1001f8f0, Etap 93): wierzchołki w układzie kamery ·0.998, alfa (1 − w)·natężenie (1 —
# ResetMembers 0x10003b40), odcięcie części z alfą > 1 (strona w < 0), kolor warstwy biały bez oświetlenia
# [kod]; OaProjector.layer_material [projekt własny: osobna siatka zamiast CcTexLayerReference — R77; poza u, v ∈ [0, 1]
# odrzucenie w shaderze — brzeg naklejek ma alfę 0]. Do Etapu 92 port odsuwał nakładkę o 0.0004 wzdłuż normalnej
# i rysował ją z oświetleniem po obu stronach w.
extends RefCounted
class_name OaSkins

const SKIN_DIR := "res://converted/aircraft/skins"
# właściwości 6 i 7 typu (+0xe8, +0xec; work/research/aircraft_types.md) [kod]
const STICKER_SIZE := {"AcMustang": [0.0706, 0.0507], "AcHellcat": [0.0822, 0.0668], "AcDauntless": [0.0797, 0.0489],
	"AcZero": [0.0511, 0.0387], "AcStuka": [0.0724, 0.0378], "AcBf109": [0.0492, 0.0492], "AcFw190": [0.0631, 0.05],
	"AcMe262": [0.0566, 0.0421], "AcFiatG50": [0.0574, 0.0422], "AcSpitfire": [0.0722, 0.0474],
	"AcHurricane": [0.0692, 0.052], "AcTyphoon": [0.0727, 0.0508], "AcBlackWidow": [0.0821, 0.0453],
	"AcKomet": [0.069, 0.0241]}
# miejsce → [[węzeł, tryb], …], indeks rozmiaru (0x10002d00…0x10002ef4) [kod]
const SLOTS := [[[["stickertop_1", 1], ["stickertop_2", 1]], 0],
	[[["stickerbot_1", 0], ["stickerbot_2", 0]], 0],
	[[["stickertail_1", 0], ["stickertail_2", 2]], 1]]
const DEPTH := 0.06

static var _tex_cache := {}

# Etap 292 [rozszerzenie]: maszyny Rozszerzonej mają kamuflaże w assets/rozszerzenie/kamuflaze/<typ>
static func _skin_root(type: String) -> String:
	return OaExtAircraft.SKIN_DIR if OaExtAircraft.has(type) else SKIN_DIR

static func skins_for(type: String) -> Array:
	var out := ["Textures"]
	var d := DirAccess.open(ProjectSettings.globalize_path(_skin_root(type).path_join(type)))
	if d:
		for n in d.get_directories():
			out.append(n)
	return out

static func _find_skin(type: String, skin: String) -> String:
	for s in skins_for(type):
		if String(s).to_lower() == skin.to_lower():
			return s
	return ""

static func _image_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if img:
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t

# SetSkin: podmiana tekstur „<typ>_<nazwa>.png” na converted/aircraft/skins/<typ>/<kamuflaż>/<nazwa>.png.
# Zwraca nazwę zastosowanego kamuflażu ("" — brak, model bez zmian).
static func apply_skin(model: Node, type: String, skin: String) -> String:
	var s := _find_skin(type, skin)
	if s == "" or s == "Textures":
		return ""
	var base := ProjectSettings.globalize_path(_skin_root(type).path_join(type).path_join(s))
	var n := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var act := m.get_active_material(i)
			# Etap 132: materiał oświetlenia misji (ShaderMaterial) trzyma źródłowy BaseMaterial3D w meta „oa_src”
			if act is ShaderMaterial and act.has_meta("oa_src"):
				act = act.get_meta("oa_src")
			var mat := act as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var file := mat.albedo_texture.resource_path.get_file()
			var prefix := type + "_"
			if not file.begins_with(prefix):
				continue
			var tex := _image_tex(base.path_join(file.substr(prefix.length())))
			if tex == null:
				continue
			var m2 := mat.duplicate() as BaseMaterial3D
			m2.albedo_texture = tex
			m.set_surface_override_material(i, m2)
			n += 1
	if n == 0:
		n = _apply_color_skin(model, base)
	return s if n > 0 else ""

# Etap 311 [rozszerzenie]: kamuflaż modelu bez tekstur (kolory wierzchołków, np. F-16 Astry) — plik kolory.json
# w katalogu kamuflażu: {"nazwa materiału": [r, g, b]} — mnożnik koloru materiału (tak jak kolor wierzchołka × kolor).
static func _apply_color_skin(model: Node, base: String) -> int:
	var f := base.path_join("kolory.json")
	if not FileAccess.file_exists(f):
		return 0
	var d = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not (d is Dictionary):
		return 0
	var n := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var act := m.get_active_material(i)
			if act is ShaderMaterial and act.has_meta("oa_src"):
				act = act.get_meta("oa_src")
			var mat := act as BaseMaterial3D
			if mat == null or not (d as Dictionary).has(mat.resource_name):
				continue
			var c: Array = d[mat.resource_name]
			var m2 := mat.duplicate() as BaseMaterial3D
			m2.albedo_color = Color(float(c[0]), float(c[1]), float(c[2]), mat.albedo_color.a)
			m.set_surface_override_material(i, m2)
			n += 1
	return n

# Nazwy naklejek (bez .tga): user://Stickers (pokój malowania) i User\Save\Stickers gry (katalog gry albo
# rozpakowane dane), bez powtórzeń, alfabetycznie [projekt własny: oryginał czyta jeden katalog gry].
static func sticker_names(game_dir := "") -> Array:
	var names := {}
	var root := ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource/User/Save/Stickers").simplify_path()
	for dir in ["user://Stickers", game_dir.path_join("User/Save/Stickers") if game_dir != "" else "", root]:
		if dir == "":
			continue
		var d := DirAccess.open(dir)
		if d:
			for f in d.get_files():
				if f.to_lower().ends_with(".tga") and not names.has(f.get_basename().to_lower()):
					names[f.get_basename().to_lower()] = f.get_basename()
	var out := names.values()
	out.sort_custom(func(x, y): return String(x).naturalnocasecmp_to(y) < 0)
	return out

static func sticker_texture(name: String) -> Texture2D:
	if name == "" or name == "0":
		return null
	var key := "sticker:" + name.to_lower()
	if _tex_cache.has(key):
		return _tex_cache[key]
	# naklejki gracza z pokoju malowania (user://Stickers, Etap 76), potem dane gry
	var data := PackedByteArray()
	var up := "user://Stickers/%s.tga" % name
	if FileAccess.file_exists(up):
		data = FileAccess.get_file_as_bytes(up)
	if data.is_empty():
		data = OaUi.read("User/Save/Stickers/%s.tga" % name)
	var t: Texture2D = null
	if not data.is_empty():
		var img := Image.new()
		if img.load_tga_from_buffer(data) == OK:
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t

static func _clear_sticker(model: Node, slot: int) -> void:
	for c in model.find_children("_oa_sticker_%d_*" % slot, "MeshInstance3D", true, false):
		c.get_parent().remove_child(c)
		c.free()

static func clear_cache() -> void:
	_tex_cache.clear()

static func forget_sticker(name: String) -> void:
	_tex_cache.erase("sticker:" + name.to_lower())

# SetSticker(miejsce, nazwa): projekcja na wszystkie siatki modelu; zwraca liczbę trójkątów nakładki.
# powierzchnia z mieszaniem (tryb materiału CCF +0x4 ≠ 0 → ccf2gltf BLEND / materiał OA_ALPHA) — wtedy w Cc na liście
# sortowanej (AddVisiblePolygonsToRenderList 0x100209c9) [kod]
static func _surface_blended(mi: MeshInstance3D, si: int) -> bool:
	var m = mi.get_surface_override_material(si)
	if m == null:
		m = mi.mesh.surface_get_material(si)
	if m is ShaderMaterial:
		return (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("#define OA_ALPHA")
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
			or (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	return false

static func apply_sticker(model: Node3D, type: String, slot: int, name: String) -> int:
	return apply_sticker_tex(model, type, slot, sticker_texture(name))

static func apply_sticker_tex(model: Node3D, type: String, slot: int, tex: Texture2D) -> int:
	_clear_sticker(model, slot)
	if tex == null or slot < 0 or slot > 2:
		return 0
	var sz: Array = OaExtAircraft.sticker_size(type) if OaExtAircraft.has(type) else STICKER_SIZE.get(type, [0.06, 0.05])
	var size: float = sz[SLOTS[slot][1]]
	var h := size * 0.5
	# Etap 232 (R77): naklejka = CcTexLayer wielokątów modelu (PaintProjection), rysowana w RenderLayerPolys po wielokątach
	# bez mieszania, a na wielokątach z mieszaniem — w drugim RenderLayerPolys, po liście sortowanej [kod, OaProjector.PRI_*]
	var mats := [OaProjector.layer_material(tex, "cull_back"), OaProjector.layer_material(tex, "cull_back")]
	mats[0].render_priority = OaProjector.PRI_TEX_LAYER
	mats[1].render_priority = OaProjector.PRI_TEX_LAYER_ALPHA
	var total := 0
	var k := 0
	for pair in SLOTS[slot][0]:
		var node := model.find_child(pair[0], true, false) as Node3D
		if node == null:
			continue
		var b := node.global_transform.basis.orthonormalized()
		var X := b.x
		var Y := b.y
		# oś Z projektora zawsze odwrócona (0x100087cb) [kod]. Oś z gry w układzie Godota to −b.z (odbicie z:
		# B = M·R·M), więc odwrócona to +b.z; X, Y — b.x, b.y. Do Etapu 92 port brał −b.z (bez znaczenia przy
		# teście dwustronnym, ważne od Etapu 93 — warstwa widoczna tylko po stronie w ≥ 0).
		var Z := b.z
		if pair[1] == 0:
			X = -X
			Y = -Y
		elif pair[1] == 2:
			Y = -Y
		var o := node.global_position
		var sts := [SurfaceTool.new(), SurfaceTool.new()]   # wielokąty bez mieszania / z mieszaniem
		sts[0].begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[1].begin(Mesh.PRIMITIVE_TRIANGLES)
		var nts := [0, 0]
		var nt := 0
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("_oa_sticker") or not mi.is_visible_in_tree() or mi.mesh == null:
				continue
			var xf: Transform3D = mi.global_transform
			for si in mi.mesh.get_surface_count():
				var tl := 1 if _surface_blended(mi, si) else 0
				var st: SurfaceTool = sts[tl]
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms = arr[Mesh.ARRAY_NORMAL]
				var idx = arr[Mesh.ARRAY_INDEX]
				var count: int = idx.size() if idx != null and idx.size() > 0 else verts.size()
				for t in range(0, count - 2, 3):
					var ids := [idx[t], idx[t + 1], idx[t + 2]] if idx != null and idx.size() > 0 else [t, t + 1, t + 2]
					var uvw := []
					var ps := []
					for vi in ids:
						var p: Vector3 = xf * verts[vi]
						var r := p - o
						uvw.append(Vector3(r.dot(X) * 0.5 / h + 0.5, r.dot(Y) * 0.5 / h + 0.5, r.dot(Z) / DEPTH))
						ps.append(p)
					var out := false
					for ax in 3:
						var lo: float = 0.0 if ax < 2 else -1.0
						if uvw[0][ax] < lo and uvw[1][ax] < lo and uvw[2][ax] < lo: out = true
						if uvw[0][ax] > 1.0 and uvw[1][ax] > 1.0 and uvw[2][ax] > 1.0: out = true
					if out:
						continue
					# Etap 250 [kod]: PaintProjection(…, true) — naklejki wołają z argumentem true (AirCraft.type 0x10008919,
					# AfEngine 0x10079f4b, Dogfighter.exe 0x419e22), a wtedy wielokąt z normalną płaszczyzny n·Z > 0 (Z — trzeci
					# wiersz macierzy rzutnika +0x98) jest pomijany (Cc 0x10004558…0x1000458d); iloczyn skalarny nie zależy od
					# odbicia osi z gry. Ślady i zmarszczki wołają z false (obie strony).
					var fnz: Vector3 = (ps[1] - ps[0]).cross(ps[2] - ps[0])
					if fnz.dot(Z) > 0.0:
						continue
					# te same wierzchołki co model; głębia warstwy — ·0.998 w LAYER_SHADER, w w UV2.x [kod, Etap 93]
					var fn: Vector3 = (ps[1] - ps[0]).cross(ps[2] - ps[0]).normalized()
					for j in 3:
						var nn := fn
						if norms != null and (norms as PackedVector3Array).size() > ids[j]:
							nn = (xf.basis * norms[ids[j]]).normalized()
						st.set_normal(nn)
						st.set_uv(Vector2(uvw[j].x, uvw[j].y))
						st.set_uv2(Vector2(uvw[j].z, 0.0))
						st.add_vertex(ps[j])
					nt += 1
					nts[tl] += 1
		if nt == 0:
			continue
		for tl in 2:
			if nts[tl] == 0:
				continue
			var ov := MeshInstance3D.new()
			ov.name = "_oa_sticker_%d_%d%s" % [slot, k, "a" if tl == 1 else ""]
			ov.mesh = (sts[tl] as SurfaceTool).commit()
			ov.material_override = mats[tl]
			ov.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			model.add_child(ov)
			ov.global_transform = Transform3D.IDENTITY
		total += nt
		k += 1
	return total
