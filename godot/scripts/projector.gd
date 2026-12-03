class_name OaProjector
extends RefCounted
# CcProjector (Cc.dll) — rzut tekstury na wielokąty pokoju. Opis: docs/EFFECTS.md, sekcja „CcProjector” (Etap 90).
#
# [kod] PaintProjection (0x10004190): +0x10 = 1/sx, +0xc = 1/sy, +0x14 = 1/głębokość (sx, sy — półwymiary +0xbc,
# +0xc0; głębokość +0xc4); macierz z CcAxisRot +0xac; wierzchołek p względem początku +0x74:
#   u = p·X·(0.5/sx) + 0.5,  v = p·Y·(0.5/sy) + 0.5,  w = p·Z/głębokość;
# trójkąt odrzucany, gdy trzy wierzchołki leżą po jednej stronie u ∉ [0, 1], v ∉ [0, 1] albo w ∉ [−1, 1]
# (ta sama pętla co PaintObject 0x10004a10, testy `test ah,0x41 / 0x1` 0x1000458a…0x10004859). SetRoom wybiera
# pokój; AddMaterial(materiał, tekstura) przypisuje teksturę materiałowi wielokąta, tekstura NULL — wielokąt
# pomijany; SetTexture — tekstura dla pozostałych materiałów.
# [kod] CcAxisRot::FromDirection (0x1002bb10): kąt x = atan2(d.y, √(d.x² + d.z²)), kąt y = atan2(d.x, d.z), z = 0;
# macierz (0x1002bb50, flaga +0xc = 0): obroty wierszowe z, x (0x10002290: y' = c·y + s·z, z' = c·z − s·y),
# y (0x10002310: x' = c·x + s·z, z' = c·z − s·x). Wiersze: X = (cy, 0, −sy), Y = (−sx·sy, cx, −sx·cy),
# Z = (cx·sy, sx, cx·cy) = d̂ — liczone w układzie gry, potem odbicie z do Godota.
#
# [kod, Etap 93] Rysowanie warstw (CcCamera::RenderLayerPolys 0x1001eb20 → 0x1001f8f0, lista warstw materiału):
# wierzchołki w układzie kamery ·0.998 (zamiast przesunięcia głębi), uv = (s + 1)/2 z zapisanych s ∈ [−1, 1]
# (to samo co wzór PaintObject), kolor = kolor warstwy (+0x44 materiału, bez oświetlenia), alfa wierzchołka
# = (1 − w)·natężenie (+0x50 ← +0xc8 rzutnika); część trójkąta z alfą > 1 jest odcinana (przycięcie krawędzi
# 0x1001f660), więc widać tylko stronę w ≥ 1 − 1/natężenie (przy natężeniu 1: w ≥ 0), z zanikiem do w = 1.
# Port: LAYER_SHADER — to samo w shaderze (w w UV2.x, odcięcie przez discard; interpolacja liniowa w przestrzeni
# jak przycięcie wzdłuż krawędzi).

const LAYER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, skip_vertex_transform, CULL;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 tint = vec4(1.0);
instance uniform float uvs = 1.0;
varying float w;
void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	w = UV2.x;
}
void fragment() {
	float a = (1.0 - w) * tint.a;
	if (a > 1.0) {
		discard;
	}
	vec2 uv = (UV - 0.5) * uvs + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	vec4 t = texture(tex, uv);
	ALBEDO = t.rgb * tint.rgb;
	ALPHA = t.a * a;
}
"""
static var _shaders := {}

# materiał warstwy z teksturą; cull — „cull_back” (model o spójnym nawinięciu) albo „cull_disabled”
# lighten — tryb 1 (SetLighten, +0x54 = 1: INVDESTCOLOR / ONE = s + d − s·d, alfa bez udziału w mieszaniu)
# [kod, Etap 146]; port: kolor tła z tekstury ekranu (hint_screen_texture) i ten sam wzór w shaderze; odcięcie
# w < 1 − 1/natężenie zostaje (przycięcie geometrii 0x1001f660), zanik z w nie działa w tym trybie (alfa nie miesza)
# [kod: INVDESTCOLOR / ONE nie czyta alfy źródła — gtDirect3D 0x10004520 / 0x10004550]
# Etap 232 (R77) — kolejność warstw jak CcCamera::Render (Cc 0x1001e284…0x1001e4c6) [kod]:
#   1) wielokąty bez mieszania (tryb materiału +0x4 = 0; AddVisiblePolygonsToRenderList 0x100209c9…) — przebieg głębi 1;
#   2) RenderLayerPolys (0x1001eb20) z testem bez zapisu głębi (tryb 3): lista +0x20 listy rysowania — warstwy tekstury
#      CcTexLayer narysowanych wielokątów (naklejki, ślady PaintProjection; dopisywane przy rysowaniu wielokąta
#      0x10016ee2…0x10016fd4, na początek listy) i warstwy map światła (dopisane wcześniej, 0x1002097c) — potem rzutniki
#      pokoju kamery i świata (AddToRoom, cienie pojazdów; 0x1001ed3f…0x1001ede2);
#   3) lista sortowana CcLinkSort (Sort / PostSort 0x10019fa0 / 0x1001a0b0): wielokąty z mieszaniem (+0x4 ≠ 0) i sprite'y,
#      od najdalszego;
#   4) RenderLayerPolys ponownie — warstwy tekstury wielokątów z mieszaniem narysowanych w kroku 3.
# Port: przebieg przezroczysty Godota sortuje najpierw po render_priority (mniejszy wcześniej), potem po odległości —
# warstwy z krokiem 2 mają priorytety ujemne (przed wszystkimi materiałami przezroczystymi i sprite'ami, priorytet 0),
# warstwy z kroku 4 dodatni.
const PRI_TEX_LAYER := -3      # warstwy tekstury na wielokątach bez mieszania (naklejki, ślady, zmarszczki)
const PRI_LIGHTMAP := -2       # warstwy map światła
const PRI_ROOM_PROJ := -1      # rzutniki pokoju (cienie pojazdów)
const PRI_TEX_LAYER_ALPHA := 1 # warstwy tekstury na wielokątach z mieszaniem

# flip_v — tekstura z obrazu kamery (v w górę; Etap 282, cień z sylwetki) [rozszerzenie]
static func layer_material(tex: Texture2D, cull := "cull_disabled", lighten := false, flip_v := false) -> ShaderMaterial:
	var key := cull + ("/lighten" if lighten else "") + ("/flipv" if flip_v else "")
	if not _shaders.has(key):
		var sh := Shader.new()
		var code := LAYER_SHADER.replace("CULL", cull)
		if flip_v:
			code = code.replace("vec2 uv = (UV - 0.5) * uvs + 0.5;", "vec2 uv = (UV - 0.5) * uvs + 0.5;\n\tuv.y = 1.0 - uv.y;")
		if lighten:
			code = code.replace("uniform sampler2D tex", "uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;\nuniform sampler2D tex") \
				.replace("ALBEDO = t.rgb * tint.rgb;\n\tALPHA = t.a * a;",
					"vec3 s = t.rgb * tint.rgb;\n\tvec3 d = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;\n\tALBEDO = s + d - s * d;\n\tALPHA = 1.0;")
		sh.code = code
		_shaders[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[key]
	m.set_shader_parameter("tex", tex)
	return m

# osie rzutnika (X, Y, Z) w układzie Godota dla kierunku d w układzie Godota
static func axes_from_direction(dg: Vector3) -> Array:
	# Godot → gra (odbicie z); 0.0 − z, żeby kierunek (0, −1, 0) nie dostał z = −0.0 (atan2(0, −0) = π)
	var d := Vector3(dg.x, dg.y, 0.0 - dg.z)
	var h := sqrt(d.x * d.x + d.z * d.z)
	var ax := atan2(d.y, h)
	var ay := atan2(d.x, d.z)
	var cx := cos(ax)
	var sx := sin(ax)
	var cy := cos(ay)
	var sy := sin(ay)
	var X := Vector3(cy, 0.0, -sy)
	var Y := Vector3(-sx * sy, cx, -sx * cy)
	var Z := Vector3(cx * sy, sx, cx * cy)
	return [Vector3(X.x, X.y, 0.0 - X.z), Vector3(Y.x, Y.y, 0.0 - Y.z), Vector3(Z.x, Z.y, 0.0 - Z.z)]

# Malowanie: tris — trójkąty pokoju (Godot), surface — materiał trójkąta, portal — indeks portalu (≥ 0: portal,
# nie jest rysowany), mats — {materiał: nazwa tekstury albo ""} (AddMaterial), default_tex — SetTexture ("" — brak).
# Wynik: {nazwa tekstury: [wierzchołki, uv, normalne, w (PackedFloat32Array)]} — nakładka na tych samych
# wierzchołkach co wielokąt (bez przesunięcia; głębia jak w oryginale — ·0.998 w LAYER_SHADER) [projekt własny:
# osobna siatka zamiast warstwy tekstury CcTexLayerReference — sposób przechowywania, wygląd ten sam (R77, Etap 232)].
static func paint(tris: PackedVector3Array, surface: PackedInt32Array, portal: PackedInt32Array, origin: Vector3,
		axes: Array, sx: float, sy: float, depth: float, mats: Dictionary, default_tex: String, lift := 0.0) -> Dictionary:
	var out := {}
	if sx <= 0.0 or sy <= 0.0 or depth <= 0.0:
		return out
	var X: Vector3 = axes[0] * (0.5 / sx)
	var Y: Vector3 = axes[1] * (0.5 / sy)
	var Z: Vector3 = axes[2] / depth
	# wstępne odrzucenie prostopadłościanem otaczającym bryłę rzutu (u, v ∈ [0, 1], w ∈ [−1, 1])
	var ext: Vector3 = (axes[0] as Vector3).abs() * sx + (axes[1] as Vector3).abs() * sy + (axes[2] as Vector3).abs() * depth
	var bb := AABB(origin - ext, 2.0 * ext)
	var nt := tris.size() / 3
	for i in nt:
		if i < portal.size() and portal[i] >= 0:
			continue
		var m := surface[i] if i < surface.size() else 0
		var tex: String = mats.get(m, default_tex)
		if tex == "":
			continue
		var a := tris[i * 3]
		var b := tris[i * 3 + 1]
		var c := tris[i * 3 + 2]
		var tb := AABB(a, Vector3.ZERO).expand(b).expand(c)
		if not tb.grow(1e-4).intersects(bb):
			continue
		var pa := a - origin
		var pb := b - origin
		var pc := c - origin
		var ua := pa.dot(X) + 0.5
		var ub := pb.dot(X) + 0.5
		var uc := pc.dot(X) + 0.5
		if (ua < 0.0 and ub < 0.0 and uc < 0.0) or (ua > 1.0 and ub > 1.0 and uc > 1.0):
			continue
		var va := pa.dot(Y) + 0.5
		var vb := pb.dot(Y) + 0.5
		var vc := pc.dot(Y) + 0.5
		if (va < 0.0 and vb < 0.0 and vc < 0.0) or (va > 1.0 and vb > 1.0 and vc > 1.0):
			continue
		var wa := pa.dot(Z)
		var wb := pb.dot(Z)
		var wc := pc.dot(Z)
		if (wa < -1.0 and wb < -1.0 and wc < -1.0) or (wa > 1.0 and wb > 1.0 and wc > 1.0):
			continue
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-14:
			continue
		n = n.normalized()
		if n.dot(origin - a) < 0.0:
			n = -n
		if not out.has(tex):
			out[tex] = [[], [], [], []]
		var g: Array = out[tex]
		for q in [[a, ua, va, wa], [b, ub, vb, wb], [c, uc, vc, wc]]:
			(g[0] as Array).append((q[0] as Vector3) + n * lift)
			(g[1] as Array).append(Vector2(q[1], q[2]))
			(g[2] as Array).append(n)
			(g[3] as Array).append(q[3])
	for tex in out:
		var g: Array = out[tex]
		out[tex] = [PackedVector3Array(g[0]), PackedVector2Array(g[1]), PackedVector3Array(g[2]), PackedFloat32Array(g[3])]
	return out

# Etap 250 [kod]: PaintProjection zbiera wielokąty bryłą PhOBB (Cc 0x100399e0, pola z PaintProjection 0x1000438a…0x100043b3:
# pokój +0x68 = pokój rzutnika, +0x6c = 1 — przechodzenie przez portale, +0x6f = 0 — portal nie jest malowany).
# TraceBspNode (0x1003a12e…0x1003a16e): wielokąt portalu (typ 0, widoczny) dopisuje pokój docelowy do kolejki
# PhCollidedRoom, gdy bryła go dotyka. Port: pokoje docelowe trójkątów portalu, które przechodzą ten sam test
# odrzucenia co malowane wielokąty i pełny test rozdzielający bryły z trójkątem (Etap 272, R114) [uproszczenie: bez stanu
# drzwi (GetObjectVisible)].
static func portal_rooms(tris: PackedVector3Array, portal: PackedInt32Array, origin: Vector3, axes: Array, sx: float,
		sy: float, depth: float) -> Array:
	var out: Array = []
	if sx <= 0.0 or sy <= 0.0 or depth <= 0.0:
		return out
	var X: Vector3 = axes[0] * (0.5 / sx)
	var Y: Vector3 = axes[1] * (0.5 / sy)
	var Z: Vector3 = axes[2] / depth
	for i in mini(portal.size(), tris.size() / 3):
		var r := portal[i]
		if r < 0 or r in out:
			continue
		var ok := true
		for ax in 3:
			var d: Vector3 = [X, Y, Z][ax]
			var off := 0.5 if ax < 2 else 0.0
			var lo := 0.0 if ax < 2 else -1.0
			var k0 := (tris[i * 3] - origin).dot(d) + off
			var k1 := (tris[i * 3 + 1] - origin).dot(d) + off
			var k2 := (tris[i * 3 + 2] - origin).dot(d) + off
			if (k0 < lo and k1 < lo and k2 < lo) or (k0 > 1.0 and k1 > 1.0 and k2 > 1.0):
				ok = false
				break
		if ok and not _tri_box_sat(tris[i * 3], tris[i * 3 + 1], tris[i * 3 + 2], origin, axes, sx, sy, depth):
			ok = false
		if ok:
			out.append(r)
	return out

# Etap 272 (R114): reszta testu rozdzielającego bryły (prostopadłościan: środek origin, osie axes, półwymiary sx, sy,
# depth — ten sam co wyżej) i trójkąta — normalna trójkąta i 9 iloczynów krawędzi z osiami (zderzenie bryły z wielokątem
# jak PhOBB::GetCollision, a nie tylko płaszczyzny bryły)
static func _tri_box_sat(a: Vector3, b: Vector3, c: Vector3, o: Vector3, axes: Array, sx: float, sy: float,
		depth: float) -> bool:
	var h := [sx, sy, depth]
	var p := [a - o, b - o, c - o]
	var edges := [b - a, c - b, a - c]
	var cand: Array = [(b - a).cross(c - a)]
	for e in edges:
		for ax in axes:
			cand.append((ax as Vector3).cross(e))
	for L in cand:
		var l: Vector3 = L
		if l.length_squared() < 1e-12:
			continue
		var r := 0.0
		for k in 3:
			r += h[k] * absf((axes[k] as Vector3).dot(l))
		var d0: float = (p[0] as Vector3).dot(l)
		var d1: float = (p[1] as Vector3).dot(l)
		var d2: float = (p[2] as Vector3).dot(l)
		if minf(d0, minf(d1, d2)) > r or maxf(d0, maxf(d1, d2)) < -r:
			return false
	return true

# siatka z wyniku paint dla jednej tekstury
static func mesh(group: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = group[0]
	arr[Mesh.ARRAY_TEX_UV] = group[1]
	arr[Mesh.ARRAY_NORMAL] = group[2]
	if group.size() > 3:
		var w2 := PackedVector2Array()
		w2.resize((group[3] as PackedFloat32Array).size())
		for i in w2.size():
			w2[i] = Vector2(group[3][i], 0.0)
		arr[Mesh.ARRAY_TEX_UV2] = w2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
