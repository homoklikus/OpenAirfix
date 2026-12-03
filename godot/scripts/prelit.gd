class_name OaPrelit
# Etap 138: wypalone kolory narożników domu (COLOR_0 z ccf2gltf, materiał KHR_materials_unlit) muszą mnożyć teksturę.
# Importer glTF Godota włącza `vertex_color_use_as_albedo` tylko w części takich materiałów (allied_1: 49 z 140
# powierzchni z kolorem) — reszta rysowała się pełną jasnością tekstury. W grze (gtDirect3D) tekstura jest zawsze
# mnożona przez kolor wierzchołka: D3DTSS_COLOROP = D3DTOP_MODULATE (0x100042da), bez tekstury DISABLE → sam kolor
# wierzchołka (0x10003ba6…0x10003bb9) [kod]. Etap 139: korekcja gamma jednak istnieje — własna metoda ekranu
# gtDirect3D (0x10003d70, rampa ×g), nie pusta GtScreen::SetGamma z Cc.dll — patrz OaDisplay.apply_gamma.
# Funkcja włącza flagę we wszystkich materiałach bez cieniowania na powierzchniach z kolorem wierzchołka.

# zwraca liczbę poprawionych materiałów
static func fix(root: Node) -> int:
	if root == null:
		return 0
	var fixed := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var bm := m.get_active_material(i) as BaseMaterial3D
			if bm == null or bm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or bm.vertex_color_use_as_albedo:
				continue
			if m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR == 0:
				continue
			bm.vertex_color_use_as_albedo = true
			fixed[bm] = true
	return fixed.size()
