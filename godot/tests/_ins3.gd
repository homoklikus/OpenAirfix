extends SceneTree
# diagnostyka Etapu 60: rekordy INS3 świata (klasa, węzeł, parametr)
func _init():
	var a := OS.get_cmdline_user_args()
	OaUi.game_dir = a[0]
	var wd: PackedByteArray = OaUi.read(a[1])
	var off := 8
	while off + 8 <= wd.size():
		var id := wd.slice(off, off + 4).get_string_from_ascii()
		var n := wd.decode_u32(off + 4)
		if id == "CCFF":
			var path := wd.slice(off + 8, off + 8 + n).get_string_from_ascii()
			var ccf: PackedByteArray = OaUi.read(path)
			var i := ccf.find(73)
			while i >= 0 and i + 0xa4 < ccf.size():
				if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
					print("INS3 %s | %s | %s | %s" % [ccf.slice(i + 4, i + 0x44).get_string_from_ascii(), ccf.slice(i + 0x44, i + 0x84).get_string_from_ascii(), ccf.slice(i + 0x84, i + 0xa4).get_string_from_ascii(), ccf.slice(i + 0xa4, i + 0xc4).get_string_from_ascii()])
				i = ccf.find(73, i + 1)
			pass
		off += 8 + n
	quit()
