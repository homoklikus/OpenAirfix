class_name OaObjLight
extends RefCounted
# Etap 173: oświetlenie obiektów światłami pokoju wzorem Cc — wspólne dla misji (mission_game.gd, Etapy 132–165)
# i edytora domu (R30). Kod przeniesiony bez zmian działania z mission_game.gd (_ccf_children, _ccf_name, _ccf_light,
# _obj_light_convert_mesh, _obj_light_set_list, _obj_shader); misja woła te funkcje przez swoje dotychczasowe nazwy.
# Wzór: shaders/obj_vertex_light.gdshader — jasność clamp(1 − (1 − color1)(1 − color2·L)), L z CcLight::LitPoint
# (Cc 0x10007760); światła pokoi z chunków 0x4300 pliku CCF domu (wzorce z pokojem 0 i światła z teksturą mapy pominięte)
# [kod].

static var _shaders := {}

static func ccf_children(d: PackedByteArray, o: int, e: int) -> Array:
	var out: Array = []
	while o + 6 <= e:
		var s := d.decode_u32(o + 2)
		if s < 6 or o + s > e:
			break
		out.append([d.decode_u16(o), o + 6, o + s])
		o += s
	return out

# nazwa chunka 0xF010 (w nim 0xF020: u4 długość + napis) → [napis, rozmiar chunka]
static func ccf_name(d: PackedByteArray, o: int) -> Array:
	if o + 16 > d.size() or d.decode_u16(o) != 0xF010:
		return ["", 0]
	var s := d.decode_u32(o + 2)
	if d.decode_u16(o + 6) != 0xF020:
		return ["", s]
	var n := d.decode_u32(o + 12)
	return [d.slice(o + 16, o + 16 + n).get_string_from_ascii(), s]

# CcLight 0x4300: nazwa, u4, u4 pokój, u4, położenie (0xF040), liczba, obrót, chunki (0x4310 / 0x4311 …)
static func ccf_light(d: PackedByteArray, o: int, e: int, xf: Transform3D) -> Dictionary:
	var nm := ccf_name(d, o)
	if int(nm[1]) <= 0:
		return {}
	o += int(nm[1])
	var room_ptr := d.decode_u32(o + 4)
	o += 12
	if o + 18 > e or d.decode_u16(o) != 0xF040:
		return {}
	var pos := Vector3(d.decode_float(o + 6), d.decode_float(o + 10), -d.decode_float(o + 14))
	o += d.decode_u32(o + 2) + 4
	o += d.decode_u32(o + 2)
	for c in ccf_children(d, o, e):
		if c[0] == 0x4310 or c[0] == 0x4311:
			var q: int = c[1] + (1 if c[0] == 0x4311 else 0)
			var inten := d.decode_float(q)
			var col := Vector3(d.decode_float(q + 10), d.decode_float(q + 14), d.decode_float(q + 18))
			q += 4 + d.decode_u32(q + 6)
			return {"name": nm[0], "pos": xf * pos, "col": col, "inner": d.decode_float(q), "range": d.decode_float(q + 4),
				"inten": inten, "tex": q + 8 < int(c[2]), "room_ptr": room_ptr}
	return {}

# Światła pokoi z pliku CCF domu: {"lights": nazwa pokoju → [światła wierzchołkowe], "all": nazwa → [wszystkie]}.
static func room_lights(d: PackedByteArray, xf: Transform3D) -> Dictionary:
	var out := {"lights": {}, "all": {}}
	if d.size() < 14 or d.decode_u16(8) != 0x0001:
		return out
	var rooms := {}     # wskaźnik pokoju → nazwa
	var raw: Array = []
	var root_end := 8 + d.decode_u32(10)
	for c in ccf_children(d, 14, mini(root_end, d.size())):
		if c[0] == 0x1000:
			for r in ccf_children(d, c[1], c[2]):
				if r[0] == 0x1100:
					var nm := ccf_name(d, r[1])
					if nm[0] != "":
						rooms[d.decode_u32(r[1] + int(nm[1]))] = nm[0]
		elif c[0] == 0x4000:
			for o in ccf_children(d, c[1], c[2]):
				if o[0] == 0x4300:
					var lt := ccf_light(d, o[1], o[2], xf)
					if not lt.is_empty() and int(lt["room_ptr"]) != 0:
						raw.append(lt)
	for lt in raw:
		var rn: String = rooms.get(int(lt["room_ptr"]), "")
		var la: Array = out["all"].get(rn, [])
		la.append(lt)
		out["all"][rn] = la
		if lt["tex"] or float(lt["inten"]) <= 0.0:
			continue   # z teksturą mapy — rzutowanie (PaintObject), nie wierzchołki [kod]
		var lst: Array = out["lights"].get(rn, [])
		lst.append(lt)
		out["lights"][rn] = lst
	return out

# Materiały cieniowane siatki → shader oświetlenia Cc (podstawa kolor1). house = obiekt domu (Etap 137): materiały
# z +0x3c = 0 (ccf_paint_mode 0) bez światła (render 0x10017e95) zostają; wypalone (bez cieniowania, z kolorem
# wierzchołka) → wariant OA_VCBASE (podstawa = farba z pliku). Zwraca liczbę zamienionych powierzchni.
static func convert_mesh(m: MeshInstance3D, house: bool) -> int:
	if String(m.name).begins_with("_oa_sticker") or m.mesh == null:
		return 0
	var count := 0
	for i in m.mesh.get_surface_count():
		var bm := m.get_active_material(i) as BaseMaterial3D
		if bm == null:
			continue
		var vcbase := false
		if house:
			var mex = bm.get_meta("extras") if bm.has_meta("extras") else {}
			if not (mex is Dictionary) or int(mex.get("ccf_paint_mode", 0)) == 0:
				continue
			if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				var arr := m.mesh.surface_get_arrays(i)
				if arr[Mesh.ARRAY_COLOR] == null:
					continue
				vcbase = true
		elif bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or bm.vertex_color_use_as_albedo:
			continue
		var nolight := false
		if not house:
			var mex2 = bm.get_meta("extras") if bm.has_meta("extras") else null
			# Etap 162 (R58): obiekty statyczne (0xF0B0) są w grze malowane przy wczytaniu światłami pokoju; port: światła
			# pokoju także dla nich (cienie malowania — maska zasłonięć mission_game._static_shadow_mask, Etapy 164–181,
			# R58 ✅; dawna uwaga „bez cieni BSP” nieaktualna); bez świateł tylko +0x3c = 0.
			nolight = mex2 is Dictionary and mex2.has("ccf_paint_mode") and int(mex2["ccf_paint_mode"]) == 0
		var variant := "OA_VCBASE" if vcbase else ""
		var tr := ""
		if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			tr = "OA_ALPHA"
		elif bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			tr = "OA_SCISSOR"
		if tr != "":
			variant = tr if variant == "" else variant + "\n#define " + tr
		var sm := ShaderMaterial.new()
		sm.shader = shader(variant, bm.cull_mode == BaseMaterial3D.CULL_DISABLED)
		sm.set_shader_parameter("tex", bm.albedo_texture)
		sm.set_shader_parameter("has_tex", bm.albedo_texture != null)
		var ac := bm.albedo_color
		sm.set_shader_parameter("base_color", Vector3(ac.r, ac.g, ac.b))
		sm.set_shader_parameter("c2", Vector3(ac.r, ac.g, ac.b))
		sm.set_shader_parameter("alpha_mul", ac.a)
		# bez chunka 0x2140: CcMaterial::ResetMembers (Cc 0x1000bf34…0x1000bf48) — color1 = color2 = 1, alfa 1 [kod];
		# w danych każdy materiał CCF ma ccf_color1 (16 908 / 16 908 materiałów glb, pomiar Etapu 257)
		var c1 := Vector3(1.0, 1.0, 1.0)
		var ex = bm.get_meta("extras", {})
		if ex is Dictionary and ex.get("ccf_color1", null) is Array and (ex["ccf_color1"] as Array).size() == 3:
			var ca: Array = ex["ccf_color1"]
			c1 = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		sm.set_shader_parameter("c1", c1)
		sm.set_meta("oa_src", bm)   # skins.gd: źródłowy materiał dla podmiany tekstury
		sm.set_meta("oa_variant", variant)
		sm.set_meta("oa_nocull", bm.cull_mode == BaseMaterial3D.CULL_DISABLED)
		if nolight:
			sm.set_meta("oa_nolight", true)
		m.set_surface_override_material(i, sm)
		count += 1
	return count

static func set_list(meshes: Array, lights: Array) -> void:
	var pos := PackedVector3Array()
	var col := PackedVector3Array()
	var par: Array = []
	for lt in lights:
		if pos.size() >= 8:
			break
		pos.append(lt["pos"])
		col.append(lt["col"])
		var inner: float = lt["inner"]
		var rng: float = lt["range"]
		par.append(Vector4(inner, rng, 1.0 / (rng - inner) if absf(rng - inner) > 1e-6 else 0.0, float(lt["inten"])))
	while pos.size() < 8:
		pos.append(Vector3())
		col.append(Vector3())
		par.append(Vector4())
	for mi in meshes:
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var sm := m.get_surface_override_material(i) as ShaderMaterial
			if sm == null or not sm.has_meta("oa_src"):
				continue
			sm.set_shader_parameter("light_count", 0 if sm.has_meta("oa_nolight") else mini(lights.size(), 8))
			sm.set_shader_parameter("light_pos", pos)
			sm.set_shader_parameter("light_col", col)
			sm.set_shader_parameter("light_par", par)

# stencil = true (Etap 174): wariant dla pokoi za portalem w edytorze — rysowany tylko tam, gdzie maska portalu zapisała
# szablon 1 (jak materiały bazowe w house_editor._stencil_materials); wymaga przebiegu przezroczystego (OA_ALPHA).
# Etap 185: stencil = numer szablonu (1 — pierwszy poziom portali, 2 — drugi); true = 1, false / 0 = bez szablonu.
static func shader(variant: String, no_cull: bool, stencil = 0) -> Shader:
	var sref := int(stencil)
	var key := variant + ("/nocull" if no_cull else "") + ("/stencil%d" % sref if sref > 0 else "") + ("/noaniso" if OaDisplay.aniso <= 0 else "") + ("/pix" if OaDisplay.pixel_light else "")
	if _shaders.has(key):
		return _shaders[key]
	var code := FileAccess.get_file_as_string("res://shaders/obj_vertex_light.gdshader")
	if OaDisplay.aniso <= 0:   # Etap 280 (E3): anizotropia wyłączona w Opcjach → zwykły filtr z mipmapami [rozszerzenie]
		code = code.replace("filter_linear_mipmap_anisotropic", "filter_linear_mipmap")
	if variant != "":
		code = code.replace("shader_type spatial;", "shader_type spatial;\n#define %s" % variant)
	if OaDisplay.pixel_light:   # Etap 282 (E5): oświetlenie w pikselach [rozszerzenie]
		code = code.replace("shader_type spatial;", "shader_type spatial;\n#define OA_PIXEL")
	if sref > 0:
		code = code.replace("shader_type spatial;", "shader_type spatial;\nstencil_mode read, compare_equal, %d;" % sref)
	# Etap 151: obiekty z mieszaniem alfy zapisują głębię jak w grze (gtDirect3D tryby 2 / 1, 0x10003bf0) [kod]
	if variant.contains("OA_ALPHA"):
		code = code.replace("render_mode unshaded,", "render_mode unshaded, depth_draw_always,")
	if no_cull:
		code = code.replace("cull_back", "cull_disabled")
	var sh := Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh
