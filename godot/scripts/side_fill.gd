# OpenAirfix Rozszerzona — wypełnienie pasów bocznych ekranów 640×480 (Etap 279, blok E2) [rozszerzenie].
#
# Ekrany z pulpitem w kaflach 640×480 (pokój malowania, edytor domu, ekran ładowania) mają ramki wypalone w tle, więc
# czystego blatu jest tylko kilkanaście pikseli przy krawędzi. Na ekranach szerszych niż 4:3 (16:9, 21:9) pasy po bokach
# — i na wyższych niż 4:3 pasy u góry i u dołu — wypełnia przedłużenie krawędzi obrazu: pas `strip` pikseli 640×480
# przy krawędzi rozciągnięty na szerokość pasa (przy obrazie kolumna brzegowa — bez szwu), przyciemniony ku zewnętrznej
# krawędzi ekranu.
# Węzeł musi być rysowany PO zawartości ekranu (ostatnie dziecko) — shader czyta teksturę ekranu.
class_name OaSideFill
extends Control

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 area;          // obszar ekranu 640×480 w pikselach okna: x0, y0, x1, y1
uniform float strip = 12.0; // szerokość pasa krawędzi w pikselach okna
uniform float dim_in = 0.62;
uniform float dim_out = 0.30;
void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	bool inside = px.x >= area.x && px.x < area.z && px.y >= area.y && px.y < area.w;
	if (inside) {
		discard;
	}
	vec2 s = px;
	float t = 0.0;   // 0 przy obrazie, 1 przy krawędzi okna
	vec2 win = 1.0 / SCREEN_PIXEL_SIZE;
	if (px.x < area.x) {
		float k = (area.x - px.x) / max(area.x, 1.0);
		s.x = area.x + 1.5 + k * strip;
		t = max(t, k);
	} else if (px.x >= area.z) {
		float k = (px.x - area.z) / max(win.x - area.z, 1.0);
		s.x = area.z - 1.5 - k * strip;
		t = max(t, k);
	}
	if (px.y < area.y) {
		float k = (area.y - px.y) / max(area.y, 1.0);
		s.y = area.y + 1.5 + k * strip;
		t = max(t, k);
	} else if (px.y >= area.w) {
		float k = (px.y - area.w) / max(win.y - area.w, 1.0);
		s.y = area.w - 1.5 - k * strip;
		t = max(t, k);
	}
	vec3 c = texture(screen_tex, s * SCREEN_PIXEL_SIZE).rgb;
	COLOR = vec4(c * mix(dim_in, dim_out, smoothstep(0.0, 1.0, t)), 1.0);
}
"""

static var _shader: Shader

var enabled := true
var active_fn := Callable()   # opcjonalnie: czy wypełniać (np. tylko wybrany ekran frontendu)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m
	z_index = 100   # po zawartości ekranu i jego oknach
	_update()

func _process(_dt: float) -> void:
	_update()

func _update() -> void:
	var vs := get_viewport_rect().size
	var xf := OaDisplay.fit_xform(vs)
	var s: float = xf.get_scale().x
	var o: Vector2 = xf.get_origin()
	var r := Rect2(o, Vector2(640, 480) * s)
	var need: bool = enabled and (r.position.x > 0.5 or r.position.y > 0.5) and (not active_fn.is_valid() or bool(active_fn.call()))
	# rysowanie wprost przez RenderingServer — działa też w trakcie wczytywania misji (OaLoading, force_draw)
	var ci := get_canvas_item()
	RenderingServer.canvas_item_clear(ci)
	if need:
		var m := material as ShaderMaterial
		m.set_shader_parameter("area", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
		m.set_shader_parameter("strip", 12.0 * s)
		RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, vs), Color.WHITE)
