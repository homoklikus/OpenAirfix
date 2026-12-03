extends SceneTree
# diagnostyka Etapu 65: hierarchia CCF (ccf_tree) z węzłami INS3 — argumenty: katalog gry, ścieżka CCF
func _init():
	var a := OS.get_cmdline_user_args()
	OaUi.setup(a[0], "Polski")
	var path: String = a[1]
	var tree: Array = OaUi.mission.ccf_tree(path)
	var data: PackedByteArray = OaUi.read(path)
	var ins := {}
	var i := data.find(73)
	while i >= 0 and i + 0x44 < data.size():
		if data.slice(i, i + 4).get_string_from_ascii() == "INS3":
			ins[_owner(data, i)] = data.slice(i + 4, i + 0x44).get_string_from_ascii() + " [" + data.slice(i + 0x84, i + 0xa4).get_string_from_ascii().c_escape() + "]"
		i = data.find(73, i + 1)
	var kids := {}
	for n in tree:
		kids[n["parent"]] = kids.get(n["parent"], []) + [n]
	_dump(kids, "", 0, ins)
	OaUi.release()
	quit()
func _dump(kids, p, d, ins):
	for n in kids.get(p, []):
		if d > 0 and String(n["name"]).contains("LOD") and n["kind"] == "m":
			continue
		print("TREE " + "  ".repeat(d) + n["kind"] + ":" + n["name"] + (("  <INS3 " + ins[n["name"]] + ">") if ins.has(n["name"]) else ""))
		if d < 8:
			_dump(kids, n["name"], d + 1, ins)
func _owner(ccf: PackedByteArray, i: int) -> String:
	var j := i - 6
	while j >= maxi(0, i - 0x1000):
		if ccf[j] == 0x00 and ccf[j + 1] == 0x42 and j + 26 < ccf.size() and ccf[j + 6] == 0x10 and ccf[j + 7] == 0xf0 \
				and ccf[j + 12] == 0x20 and ccf[j + 13] == 0xf0 and j + 6 + ccf.decode_u32(j + 2) > i:
			var n := ccf.decode_u32(j + 18)
			if n > 0 and n < 0x40:
				return ccf.slice(j + 22, j + 22 + n).get_string_from_ascii()
		j -= 1
	return "?"
