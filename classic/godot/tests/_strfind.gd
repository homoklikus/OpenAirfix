extends SceneTree
# diagnostyka Etapu 64: napisy w pliku gry (archiwum) — OA: plik, szukane po przecinku
func _init():
	var a := OS.get_cmdline_user_args()
	OaUi.game_dir = a[0]
	var d: PackedByteArray = OaUi.read(a[1])
	print("SIZE %d" % d.size())
	var txt := ""
	for b in d.slice(0, mini(d.size(), 400)):
		txt += char(b) if b >= 32 and b < 127 else "."
	print("HEAD " + txt)
	for w in a[2].split(","):
		var pat := w.to_ascii_buffer()
		var i := 0
		while true:
			i = _find(d, pat, i)
			if i < 0: break
			var s := ""
			for b in d.slice(maxi(0, i - 24), mini(d.size(), i + 40)):
				s += char(b) if b >= 32 and b < 127 else "."
			print("HIT %s @%x: %s" % [w, i, s])
			i += 1
	quit()
func _find(d: PackedByteArray, p: PackedByteArray, from: int) -> int:
	var i := d.find(p[0], from)
	while i >= 0 and i + p.size() <= d.size():
		if d.slice(i, i + p.size()) == p:
			return i
		i = d.find(p[0], i + 1)
	return -1
