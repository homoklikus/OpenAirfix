class_name OaLightMapLight
extends OmniLight3D
# CcLight z mapą światła (SetLightMap, Cc 0x10006b30 — materiał „LightMap” +0x138, tryb alfa 1 we wszystkich
# wywołaniach AfFX) — Etap 91. Oryginał nie oświetla geometrii światłem dynamicznym; dla każdego widocznego
# wielokąta w zasięgu dorysowuje warstwę z mapą światła (CcObject::AddVisiblePolygonsToRenderList 0x1001fdd0,
# CcCamera::RenderLayerPolys 0x1001eb20) [kod]:
#   d = |(v0 − L)·n̂| < R, r = √(R² − d²), u, v z osi T = (v1 − v0)/|v1 − v0|/r i B = T × n̂ (OaAircraft.world_light_polys),
#   kolor = kolor światła (+0x13c…) · kolor materiału wielokąta (+0x50…) · natężenie (+0x148), alfa = 1 − sin(d/R),
#   wierzchołki w układzie kamery ·0.998 (przybliżenie do kamery zamiast przesunięcia głębi).
# Warstwy rysowane tylko przy włączonej opcji `option_lightmaps` (AfEngine 0x10043f58: zmienna typu 3 z numerem 0
# → obsługa 0x1004a1c7 zapisuje kamerze +0x9ee, sprawdzane w 0x1002039d; domyślnie „sets option_lightmaps true”)
# [kod]. Kolor wierzchołka: Cc go nie obcina (warstwa 0x10020938…0x10020979), gtDirect3D pakuje D3DTLVERTEX.color
# (+0x10) jako ftol(255·c) złożone `or` bez obcięcia (0x10004120…0x10004157) — wartość > 1 przelewa bity do sąsiedniego
# kanału [kod, Etap 257]; port od Etapu 272 (R113) składa kolor tak samo w shaderze wierzchołków (wcześniej obcinał
# do [0, 1] — dawne uproszczenie). Mieszanie trybu 1 = s + d − s·d z kolorem·alfą
# (gtDirect3D 0x100033f5) — port: s·(1 − d) addytywnie, d z tekstury ekranu (R108, Etap 269).
# Port: węzeł dziedziczy OmniLight3D, żeby kod efektów ustawiał te same pola (light_color, light_energy,
# omni_range, położenie), ale samo światło Godota nie oświetla niczego (light_cull_mask = 0); co klatkę, gdy
# pola się zmieniły, siatka warstwy jest liczona na nowo z trójkątów pokoju (BSP oryginału).
# Etap 230 (R78) [kod]: AddAffectingLights (Cc 0x10021150) zbiera dla każdego obiektu światła jego pokoju (+0x30) i świata
# (CcRoom +0x2c → +0x30; 0x10020ebf / 0x10020ee8) — włączone (+0x155), natężenie > 0, kula obiektu (+0x148) przecina zasięg;
# światło z mapą (+0x138) trafia na listę +0x12c, pozostałe na +0x128; światło z flagą +0x154 pomija obiekty statyczne
# (+0x19a). Warstwa (0x1002039d…): tylko przy opcji (+0x9ee), materiale z trybem +0x3c ≠ 0 i niepustej liście +0x12c;
# siatka z flagą +0x112 wymaga +0x140 obiektu. Dotyczy więc wszystkich obiektów pokoju, także samolotów i pojazdów.
# Port: trójkąty siatek rysowanych pokoju światła (`provider.lightmap_meshes(pokój)` — statyczne z pamięcią, dynamiczne
# co klatkę), materiał z extras ccf2gltf (`ccf_paint_mode` = +0x3c), kolor materiału = color2 (baseColorFactor glTF
# z powrotem do gammy); bez dostawcy — trójkąty BSP pokoju z kolorem 1 [uproszczenie trybu bez dostawcy].
# Etap 231: kula obiektu z promienia siatki, flaga +0x154 (`skip_static`), portale, tylne ściany i widoczność co klatkę
# z kodu (opis przy _mesh_polys). Światła efektów mają +0x154 = 0: konstruktor CcLight zeruje pole (0x1000631e), a poza
# kopiami (0x100067a3, 0x10006e8d) zapisuje je tylko wczytanie poziomu (0x10027fde) [kod].

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 col = vec3(1.0);
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
varying vec3 pc;
void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
	// kolor wierzchołka jak gtDirect3D w trybie 1 (0x100040d6… / 0x10004120…, R113): ftol(255·a·c) na kanał, złożone
	// (R | 0xffffff00) << 16 | G << 8 | B — R zawija się, nadmiar G i B przechodzi do sąsiedniego kanału [kod]
	vec3 c = max(col * COLOR.rgb * (COLOR.a * 255.0), vec3(0.0));
	uint w = (((uint(c.r) | 0xFFFFFF00u) << 8u) | uint(c.g)) << 8u | uint(c.b);
	pc = vec3(float((w >> 16u) & 255u), float((w >> 8u) & 255u), float(w & 255u)) / 255.0;
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 s = t.rgb * pc;
	vec3 d = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = s * (vec3(1.0) - d);   // tryb 1: kolor·alfa, INVDESTCOLOR / ONE (R108, Etap 269)
	ALPHA = 1.0;
}
"""
# Etap 284 (E5) [rozszerzenie]: światła efektów w pikselach — ta sama siatka warstwy (wielokąty pokoju w zasięgu,
# tylne ściany odrzucone), ale zamiast mapy af_lightmap (tarcza w płaszczyźnie wielokąta, alfa 1 − sin(d/R) stała na
# wielokącie) wzór CcLight::LitPoint w każdym pikselu: k = (d·N)/|d| · (R − |d|)/R; normalna z pochodnych położenia
# zwrócona do kamery; kolor = kolor światła · kolor materiału · k, mieszanie trybu 1 (s + d − s·d) jak dotąd
const PIX_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform vec3 col = vec3(1.0);
uniform vec3 lpos = vec3(0.0);
uniform float lrange = 1.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
varying vec3 wp;
varying vec3 mc;
void vertex() {
	wp = VERTEX;
	mc = COLOR.rgb;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.998;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (dot(n, cam - wp) < 0.0) {
		n = -n;
	}
	vec3 d = lpos - wp;
	float dl = length(d);
	float dn = dot(d, n);
	float k = 0.0;
	if (dl < lrange && dn > 0.0) {
		k = dn / max(dl, 1e-6) * (lrange - dl) / lrange;
	}
	vec3 s = clamp(col * mc * k, 0.0, 1.0);
	vec3 dd = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = s * (vec3(1.0) - dd);
	ALPHA = 1.0;
}
"""
static var _pix := false
static var _shader: Shader = null    # siatki rysowane: cull_back
static var _shader2: Shader = null   # trójkąty BSP: obie strony

var room := -1                 # pokój światła (indeks świata); −1 — z room_of przy pierwszym malowaniu
var room_of: Callable          # pokój z położenia (mission_game.point_room → indeks)
var tex: Texture2D = null
static var provider: Object = null   # mission_game: lightmap_meshes(pokój) → [statyczne siatki, [[środek, promień, siatki]]]
static var _infos := {}              # id siatki → _info (powierzchnie lokalnie, promień, statyczna, portal)
var skip_static := false             # CcLight +0x154: konstruktor 0x1000631e zeruje, ustawia tylko wczytanie 0xF0B0 [kod]
var _mi: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _key := []
var _cand := []                    # kandydaci statyczni: [siatka, v, uv, kolor]
var _mask := PackedByteArray()      # ich widoczność w ostatnim złożeniu
var _sv := PackedVector3Array()   # część statyczna warstwy (pamięć)
var _suv := PackedVector2Array()
var _sc := PackedColorArray()
var _had_dyn := false
var _dirty := true

func _ready() -> void:
	light_cull_mask = 0
	shadow_enabled = false
	if _shader == null or _pix != OaDisplay.pixel_fx_lights:
		_pix = OaDisplay.pixel_fx_lights
		var code := PIX_SHADER if _pix else SHADER
		_shader = Shader.new()
		_shader.code = code
		_shader2 = Shader.new()
		_shader2.code = code.replace("cull_back", "cull_disabled")
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("tex", tex)
	_mat.render_priority = OaProjector.PRI_LIGHTMAP   # Etap 232 (R77): RenderLayerPolys, lista +0x20 [kod]
	_mi = MeshInstance3D.new()
	_mi.top_level = true
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.material_override = _mat
	add_child(_mi)
	_mi.global_transform = Transform3D.IDENTITY
	repaint()

func _process(_dt: float) -> void:
	repaint()

func repaint() -> void:
	if _mi == null:
		return
	var p := global_position
	var on := Controls.get_var("option_lightmaps", "true") != "false"
	if room < 0 and room_of.is_valid():
		room = int(room_of.call(p))
	var c := Vector3(light_color.r, light_color.g, light_color.b) * light_energy
	_mat.set_shader_parameter("col", c)
	if _pix:
		_mat.set_shader_parameter("lpos", p)
		_mat.set_shader_parameter("lrange", omni_range)
	# światło wyłączone (+0x155) albo natężenie ≤ 0 — brak warstwy (AddAffectingLights: +0x148 > 0) [kod]
	if not on or not is_visible_in_tree() or light_energy <= 0.0 or omni_range <= 0.0 or room < 0:
		_key = []
		_mi.mesh = null
		return
	# OA_LM_BSP=1 — porównanie z dawną ścieżką (trójkąty BSP, kolor 1)
	var groups: Array = provider.call("lightmap_meshes", room) if is_instance_valid(provider) and provider.has_method("lightmap_meshes") and not OS.has_environment("OA_LM_BSP") else []
	var dyn: Array = groups[1] if groups.size() > 1 else []
	# siatki rysowane: tylne ściany odrzucane jak wielokąt bazowy (0x10020058…: n·v0 > 0 → pominięcie wielokąta
	# razem z warstwami) [kod]; trójkąty BSP mają dowolny obieg — obie strony [uproszczenie trybu bez dostawcy]
	var sh: Shader = _shader if not groups.is_empty() else _shader2
	if _mat.shader != sh:
		_mat.shader = sh
	var key := [p, omni_range, room, groups.is_empty(), skip_static]
	if key != _key:
		# kandydaci statyczni — tylko po zmianie położenia, zasięgu lub pokoju
		_key = key
		_cand = []
		_mask = PackedByteArray()
		if groups.is_empty():
			var d: Dictionary = OaAircraft.world_light_polys(room, p, omni_range)
			var al: PackedFloat32Array = d["a"]
			var cc := PackedColorArray()
			cc.resize(al.size())
			for i in al.size():
				cc[i] = Color(1, 1, 1, al[i])
			_cand.append([null, d["v"], d["uv"], cc])
		else:
			for mi in groups[0]:
				if is_instance_valid(mi):
					var d := _mesh_polys(mi, false, p, omni_range)
					if not d.is_empty():
						_cand.append([mi, d[0], d[1], d[2]])
		_dirty = true
	# widoczność kandydatów (warianty LOD, części obiektów) sprawdzana co klatkę
	var mask := PackedByteArray()
	mask.resize(_cand.size())
	for k in _cand.size():
		var cm = _cand[k][0]
		mask[k] = 1 if cm == null or (is_instance_valid(cm) and (cm as MeshInstance3D).is_visible_in_tree()) else 0
	if mask != _mask:
		_mask = mask
		_sv = PackedVector3Array()
		_suv = PackedVector2Array()
		_sc = PackedColorArray()
		for k in _cand.size():
			if mask[k]:
				_sv.append_array(_cand[k][1])
				_suv.append_array(_cand[k][2])
				_sc.append_array(_cand[k][3])
		_dirty = true
	# część dynamiczna: aktorzy pokoju (kula obejmująca kule siatek aktora z dostawcy), potem ich siatki
	var dv := PackedVector3Array()
	var duv := PackedVector2Array()
	var dc := PackedColorArray()
	for grp in dyn:
		var ra: float = float(grp[1]) + omni_range
		if (grp[0] as Vector3).distance_squared_to(p) >= ra * ra:
			continue
		for mi in grp[2]:
			if is_instance_valid(mi) and (mi as MeshInstance3D).is_visible_in_tree():
				var d := _mesh_polys(mi, true, p, omni_range)
				if not d.is_empty():
					dv.append_array(d[0])
					duv.append_array(d[1])
					dc.append_array(d[2])
	if dv.is_empty() and not _had_dyn and not _dirty:
		return
	_dirty = false
	_had_dyn = not dv.is_empty()
	var vs := _sv
	var uvs := _suv
	var cs := _sc
	if _had_dyn:
		vs = _sv.duplicate()
		uvs = _suv.duplicate()
		cs = _sc.duplicate()
		vs.append_array(dv)
		uvs.append_array(duv)
		cs.append_array(dc)
	if vs.is_empty():
		_mi.mesh = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mi.mesh = m

# Dane siatki (pamięć wg id węzła): [powierzchnie [[trójkąty lokalne, color2]], promień lokalny, statyczna, portal].
# Promień = największa odległość wierzchołka od początku siatki (CcMesh::AddVertex 0x10012d92…0x10012dc7: max |v|²,
# na końcu √) — ze wszystkich powierzchni; powierzchnie warstwy tylko z trybem materiału +0x3c ≠ 0 [kod].
static func _info(mi: MeshInstance3D) -> Array:
	var id := mi.get_instance_id()
	if _infos.has(id):
		return _infos[id]
	var surfs := []
	var r2 := 0.0
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for q in v:
			r2 = maxf(r2, q.length_squared())
		var mat := mi.mesh.surface_get_material(si)
		var ex = mat.get_meta("extras") if mat != null and mat.has_meta("extras") else null
		if not (ex is Dictionary) or int(ex.get("ccf_paint_mode", 0)) == 0:
			continue
		var col := Color.WHITE
		if mat is BaseMaterial3D:
			col = (mat as BaseMaterial3D).albedo_color.linear_to_srgb()
		var idx = arr[Mesh.ARRAY_INDEX]
		var tris := PackedVector3Array()
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			for k in (idx as PackedInt32Array).size():
				tris.append(v[idx[k]])
		else:
			tris = v
		surfs.append([tris, col])
	var nx = mi.get_meta("extras") if mi.has_meta("extras") else null
	var st := nx is Dictionary and bool(nx.get("ccf_static", false))
	var portal := nx is Dictionary and bool(nx.get("portal", false))
	var info := [surfs, sqrt(r2), st, portal]
	_infos[id] = info
	return info

# Wielokąty warstwy jednej siatki: [v, uv, kolor] albo [] (AddAffectingLights 0x10021150 + 0x1002039d…) [kod]:
# — światło z +0x154 pomija obiekty statyczne (+0x19a = ccf_static);
# — kula obiektu: środek = położenie obiektu (+0x4c), promień +0x148 = promień siatki (+0x11c) · skala (+0x7c)
#   (CcObject::GetCurrentRadius 0x10021270); warunek (r + R)² > |obiekt − światło|² (0x100211b6…0x100211f7);
# — siatka portalu (+0x112, CcMesh::SetPortal 0x10012a10) wymaga +0x140 obiektu (typ portalu ≠ 0 — lustro;
#   w danych wszystkie portale mają typ 0, Etap 177) → portale bez warstwy.
func _mesh_polys(mi: MeshInstance3D, dynamic: bool, center: Vector3, radius: float) -> Array:
	if mi.mesh == null:
		return []
	var info := _info(mi)
	if (info[0] as Array).is_empty() or info[3] or (skip_static and info[2]):
		return []
	var xf := mi.global_transform
	var sc := xf.basis.get_scale()
	var rr: float = float(info[1]) * maxf(absf(sc.x), maxf(absf(sc.y), absf(sc.z))) + radius
	if xf.origin.distance_squared_to(center) >= rr * rr:
		return []
	var vs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cs := PackedColorArray()
	# siatki statyczne poziomu się nie ruszają — trójkąty w świecie z pamięci
	var wl: Array = info[4] if not dynamic and info.size() > 4 else []
	if not dynamic and wl.is_empty():
		for sd in info[0]:
			wl.append(xf * (sd[0] as PackedVector3Array))
		info.append(wl)
	for k in (info[0] as Array).size():
		var sd: Array = info[0][k]
		var wt: PackedVector3Array = wl[k] if not dynamic else xf * (sd[0] as PackedVector3Array)
		# rdzeń w C++ (OaAircraft.light_polys_tris — te same wzory co _poly i world_light_polys)
		var d: Dictionary = OaAircraft.light_polys_tris(wt, sd[1], center, radius)
		vs.append_array(d["v"])
		uvs.append_array(d["uv"])
		cs.append_array(d["c"])
	if vs.is_empty():
		return []
	return [vs, uvs, cs]

# wielokąt warstwy (0x100204b4…): d = |(v0 − L)·n̂| < R, r = √(R² − d²), osie T = (v1 − v0)/|v1 − v0|/r, B = T × n̂,
# u, v = ((p·T) + 1)/2, ((p·B) + 1)/2; alfa = 1 − sin(d/R) [kod, Etap 91]
static func _poly(a: Vector3, b: Vector3, c: Vector3, L: Vector3, R: float, mc: Color, vs: PackedVector3Array,
		uvs: PackedVector2Array, cs: PackedColorArray) -> void:
	var e1 := b - a
	var e2 := c - a
	var n := e1.cross(e2)
	var nl := n.length()
	var el := e1.length()
	if nl < 1e-12 or el < 1e-12:
		return
	n /= nl
	var p0 := a - L
	var dist := absf(p0.dot(n))
	if dist >= R:
		return
	var rr := sqrt(R * R - dist * dist)
	if rr < 1e-9:
		return
	var T := e1 / (el * rr)
	var B := T.cross(n)
	var pts := [p0, p0 + e1, p0 + e2]
	var u := [0.0, 0.0, 0.0]
	var v := [0.0, 0.0, 0.0]
	for k in 3:
		u[k] = ((pts[k] as Vector3).dot(T) + 1.0) * 0.5
		v[k] = ((pts[k] as Vector3).dot(B) + 1.0) * 0.5
	if (u[0] < 0 and u[1] < 0 and u[2] < 0) or (u[0] > 1 and u[1] > 1 and u[2] > 1):
		return
	if (v[0] < 0 and v[1] < 0 and v[2] < 0) or (v[0] > 1 and v[1] > 1 and v[2] > 1):
		return
	var al := 1.0 - sin(dist / R)
	for k in 3:
		vs.append((pts[k] as Vector3) + L)
		uvs.append(Vector2(u[k], v[k]))
		cs.append(Color(mc.r, mc.g, mc.b, al))
