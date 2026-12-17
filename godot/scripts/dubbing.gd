# Lokalny pakiet głosowy OpenAirfix. Pliki poza importem Godota.
extends Node

signal changed
var language := ""
var subtitles := true
var current := ""
var _player := AudioStreamPlayer.new()
var _queue: Array[Dictionary] = []
var _duck_effects := {}
var _paused_by_menu := false
# Etap 314: zegar kolejki (stoi w pauzie) — kwestia czekająca dłużej niż MAX_WAIT s pokazuje sam napis bez głosu,
# żeby tekst nie spóźniał się względem zdarzeń; kwestie przerwane komunikatem systemowym też zostają jako napis
const MAX_WAIT := 4.0
var _clock := 0.0

func _process(dt: float) -> void:
	if not _paused_by_menu:
		_clock += dt

func _ready() -> void:
	var cfg := OS.get_config_dir().path_join("openairfix/launcher.json")
	if FileAccess.file_exists(cfg):
		var settings: Variant = JSON.parse_string(FileAccess.get_file_as_string(cfg))
		if settings is Dictionary:
			language = str(settings.get("voice_language", ""))
			subtitles = bool(settings.get("subtitles", true))
	if OS.has_environment("OA_VOICE"):
		language = OS.get_environment("OA_VOICE")
	if OS.has_environment("OA_SUBTITLES"):
		subtitles = OS.get_environment("OA_SUBTITLES") != "0"
	if language not in ["pl", "en", "de", "fr", "it"]:
		language = ""
	add_child(_player)
	_player.finished.connect(_next)

func _path(key: String) -> String:
	if language.is_empty() or not key.is_valid_identifier():
		return ""
	var base := "res://voice/%s/%s" % [language, key]
	for ext in [".ogg", ".wav"]:
		if FileAccess.file_exists(base + ext):
			return base + ext
	return ""

func available(key: String) -> bool:
	return _path(key) != ""

func _load_clip(key: String) -> AudioStream:
	var path := _path(key)
	if path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(path)
	if path.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(path)
	return null

func _radio_bus() -> String:
	var name_bus := "OA_Radio"
	if AudioServer.get_bus_index(name_bus) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name_bus)
		AudioServer.set_bus_send(i, "Master")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 300
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3400
		var distortion := AudioEffectDistortion.new()
		distortion.mode = AudioEffectDistortion.MODE_ATAN
		distortion.drive = 0.06
		AudioServer.add_bus_effect(i, hp)
		AudioServer.add_bus_effect(i, distortion)
		AudioServer.add_bus_effect(i, lp)
	return name_bus

func _duck(on: bool) -> void:
	for target in ["Music", "SFX"]:
		var i := AudioServer.get_bus_index(target)
		if i < 0:
			continue
		if on and not _duck_effects.has(target):
			var amp := AudioEffectAmplify.new()
			amp.volume_db = -8.0
			AudioServer.add_bus_effect(i, amp)
			_duck_effects[target] = amp
		elif not on and _duck_effects.has(target):
			for j in AudioServer.get_bus_effect_count(i):
				if AudioServer.get_bus_effect(i, j) == _duck_effects[target]:
					AudioServer.remove_bus_effect(i, j)
					break
	if not on:
		_duck_effects.clear()

func message(id: int, text: String, seconds: float, caption: Callable) -> void:
	var key := "msg_%d" % id
	if id >= 120 and id <= 127:
		if current == key:
			return
		for queued in _queue:
			if queued.key == key:
				return
	if (id >= 1000 and id <= 1007) or id in [120, 121, 152, 153]:
		_flush_captions()
		stop()
	var clip: AudioStream
	var prepared := false
	if language == "pl" and not OS.has_environment("OA_LIVE_RADIO"):
		var path := "res://voice/pl/radio/%s.ogg" % key
		if FileAccess.file_exists(path):
			clip = AudioStreamOggVorbis.load_from_file(path)
			prepared = clip != null and clip.get_length() > 0.0
	if not prepared:
		clip = _load_clip(key)
	if clip == null or clip.get_length() <= 0.0:
		caption.call(text, seconds)
		return
	_queue.append({"key": key, "clip": clip, "text": text, "seconds": seconds, "caption": caption, "prepared": prepared, "at": _clock})
	if current.is_empty():
		_next()

func brief(key: String) -> void:
	stop()
	var clip := _load_clip(key)
	if clip != null and clip.get_length() > 0.0:
		_queue.append({"key": key, "clip": clip})
		_next()

func _next() -> void:
	current = ""
	while not _queue.is_empty() and not _paused_by_menu:
		var item: Dictionary = _queue.pop_front()
		var radio := item.has("caption")
		if radio and _clock - float(item.get("at", _clock)) > MAX_WAIT:
			_caption_only(item)
			continue
		_player.bus = _radio_bus() if radio and not item.get("prepared", false) else "Master"
		_player.stream = item.clip
		_player.play()
		if radio and (subtitles or not _player.playing):
			var caption: Callable = item.caption
			if caption.is_valid():
				caption.call(item.text, maxf(item.seconds, _player.stream.get_length() + 0.5))
		if _player.playing:
			current = item.key
			_duck(true)
			if OS.has_environment("OA_VOICE_LOG"):
				print("OA_VOICE ", current)
			changed.emit()
			return
	_duck(false)
	_player.stream = null
	changed.emit()

func _caption_only(item: Dictionary) -> void:
	var caption: Callable = item.get("caption", Callable())
	if caption.is_valid():
		caption.call(item.text, item.seconds)
	if OS.has_environment("OA_VOICE_LOG"):
		print("OA_VOICE napis bez głosu ", item.key)

func _flush_captions() -> void:
	for item in _queue:
		if item.has("caption"):
			_caption_only(item)

func pause_voice(on: bool) -> void:
	_paused_by_menu = on
	if not current.is_empty():
		_player.stream_paused = on
		_duck(not on)
	elif not on and not _queue.is_empty():
		_next()

func stop() -> void:
	_queue.clear()
	_player.stop()
	_player.stream = null
	current = ""
	_duck(false)
	changed.emit()

func _exit_tree() -> void:
	_duck(false)
