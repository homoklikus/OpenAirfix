class_name OaExtAircraft
extends RefCounted
# Etap 289 (E8) [rozszerzenie]: maszyny Rozszerzonej — własne modele (assets/rozszerzenie/modele/<typ>.glb, budowane
# skryptami Blendera z tools/modele/) i parametry jak pola typeCreate samolotów gry (AirCraft.type):
#   params = [prędkość %, sterowność %, masa, wytrzymałość, skala], fuel = pole +0x6c, heli — tryb śmigłowca
#   OaAircraft.heli; stats — klocki pasków w oknie ustawień gracza (1…4, jak gui_bars z aircraft_types.json).
# Nazwa typu zaczyna się od „Ac”, więc create_actor traktuje maszynę jak samolot (OaAircraft, AirAI, broń, HUD).
# Boty pojedynku i gra sieciowa używają tylko samolotów gry (typy sieciowe z bazy typów oryginału — Etap 194).

const MODEL_DIR := "res://assets/rozszerzenie/modele"
# Etap 292: kamuflaże (katalogi jak Graphics\Models\<typ>\<kamuflaż> gry, tekstury bez przedrostka typu; .gdignore —
# czytane jako obrazy jak converted/aircraft/skins) i ikona wskaźnika kadłuba HUD (64×64 jak Graphics\Ingame\HUD\Ac<typ>)
const SKIN_DIR := "res://assets/rozszerzenie/kamuflaze"
const HUD_DIR := "res://assets/rozszerzenie/hud"
const TYPES := {
	"AcHoverfly": {"name": "Sikorsky R-4 Hoverfly", "heli": true, "params": [100, 100, 75, 75, 1], "fuel": 100,
		"stats": {"speed": 1, "control": 4, "fuel": 2, "armour": 1}, "sticker": [0.03, 0.022]},
	# Etap 291: śmigłowiec strony Osi — dwa przeplatające się wirniki, lżejszy i zwrotniejszy, mniej paliwa
	"AcKolibri": {"name": "Flettner Fl 282 Kolibri", "heli": true, "params": [100, 120, 70, 60, 1], "fuel": 80,
		"stats": {"speed": 1, "control": 4, "fuel": 1, "armour": 1}, "sticker": [0.02, 0.026]},
	# Etap 293: współczesny odrzutowiec — model lotu samolotu (bez trybu śmigłowca), prędkość jak odrzutowce gry
	# (AcMe262 / AcKomet: 165 %), sterowność i wytrzymałość jak myśliwce gry (115 %, 100), paliwo 100
	"AcF16": {"name": "General Dynamics F-16 Fighting Falcon", "heli": false, "params": [165, 115, 100, 100, 1],
		"fuel": 100, "stats": {"speed": 4, "control": 3, "fuel": 2, "armour": 2}, "sticker": [0.06, 0.045], "jet": true},
}

static func has(t: String) -> bool:
	return TYPES.has(t)

static func is_heli(t: String) -> bool:
	return bool(TYPES.get(t, {}).get("heli", false))

# Etap 311: odrzutowiec — płomień i smuga z dyszy (OaJetFlame)
static func is_jet(t: String) -> bool:
	return bool(TYPES.get(t, {}).get("jet", false))

static func display_name(t: String) -> String:
	return String(TYPES.get(t, {}).get("name", t))

static func model_path(t: String) -> String:
	var p := MODEL_DIR.path_join(t + ".glb")
	return p if TYPES.has(t) and ResourceLoader.exists(p) else ""

# rozmiary naklejek [góra / spód, ogon] — jak właściwości 6 i 7 typów gry (OaSkins.STICKER_SIZE)
static func sticker_size(t: String) -> Array:
	return TYPES.get(t, {}).get("sticker", [])

static var _icons := {}

static func hud_icon(t: String) -> Texture2D:
	if _icons.has(t):
		return _icons[t]
	var p := HUD_DIR.path_join(t + ".png")
	var tex: Texture2D = null
	if TYPES.has(t) and ResourceLoader.exists(p):
		# jak tekstury HUD gry (OaUi.tex): ImageTexture z obrazu
		var img := (load(p) as Texture2D).get_image()
		tex = ImageTexture.create_from_image(img) if img else null
	_icons[t] = tex
	return tex

static func types() -> Array:
	return TYPES.keys()

# Etap 311: bryła zderzeń (dynamiczny BSP pojazdu) i promień trafień z poprzednich, prostych modeli maszyn
# (kolizja/<typ>.glb, katalog z .gdignore — czytany GLTFDocument), żeby nowe, szczegółowe modele nie zmieniały
# rozgrywki ani kosztu zderzeń. Scena tworzona raz na typ, poza drzewem.
const COLLISION_DIR := "res://assets/rozszerzenie/modele/kolizja"
static var _proxies := {}

static func collision_proxy(t: String) -> Node3D:
	if _proxies.has(t):
		return _proxies[t]
	var p := ProjectSettings.globalize_path(COLLISION_DIR.path_join(t + ".glb"))
	var n: Node3D = null
	if TYPES.has(t) and FileAccess.file_exists(p):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(p, st) == OK:
			n = doc.generate_scene(st) as Node3D
	_proxies[t] = n
	return n

# przekształcenie węzła względem korzenia sceny (bez drzewa)
static func rel_xf(n: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c := n
	while c and c != top:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

static func free_proxies() -> void:
	for n in _proxies.values():
		if n:
			(n as Node).free()
	_proxies.clear()
