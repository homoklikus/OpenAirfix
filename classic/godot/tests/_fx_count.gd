extends Node
var t := 0.0
func _process(dt):
	t += dt
	if t > 2.0 and not has_meta("d"):
		set_meta("d", true)
		var c := {}
		for e in get_parent().effects.effects:
			c[e["kind"]] = int(c.get(e["kind"], 0)) + 1
		print("OA_CNT ", c)
