extends Node
# diagnostyka Etapu 64: obiekty interaktywne (OA_IA = "czas:typ:część;…" — strzały w części obiektów danego typu)
var g
var t := 0.0
var plan := []
var next_log := 0.0
func _ready():
	g = get_parent()
	for s in OS.get_environment("OA_IA").split(";", false):
		var f := s.split(":")
		plan.append([f[0].to_float(), f[1], f[2] if f.size() > 2 else ""])
	await get_tree().process_frame
	var ia = g.interactives
	for uid in ia.rigs:
		var r: Dictionary = ia.rigs[uid]
		var ms := []
		for key in r["order"]:
			var m: Dictionary = r["nodes"][key]
			ms.append("%s<%s>%s" % [key, m["parent"], ("D" if m["dyn"] else "S") if m.has("obj") else ""])
		print("IA %s %s ins3=%s nodes=%s" % [g.actors[uid]["type"], g.actors[uid]["name"],
			JSON.stringify(String(g.actors[uid].get("ins3", ""))), ms])
func _physics_process(dt):
	t += dt
	var ia = g.interactives
	for p in plan.duplicate():
		if t >= p[0]:
			plan.erase(p)
			if p[1] == "BASE":
				for u in g.actors.keys():
					if g.actors[u]["type"] in ["GuAllyBase", "GuAxisBase"] and g.actors[u]["alive"]:
						print("IABASE %.2f %s" % [t, g.actors[u]["node"].global_position])
						g.damage(u, 9999.0, 0)
						break
				continue
			for uid in ia.state:
				if g.actors[uid]["type"] == p[1]:
					var m: Dictionary = ia._mesh_entry(uid, p[2]) if p[2] != "" else ia.rigs[uid]["nodes"][ia.rigs[uid]["objs"][0]]
					var mi: MeshInstance3D = m["node"]
					var c: Vector3 = (mi.global_transform * mi.get_aabb()).get_center()
					print("IASHOT %.2f %s %s @%s" % [t, g.actors[uid]["name"], m["name"], c])
					g.interactive_hit(c, g.player_uid, "", 30.0, Vector3(0, 0, -10))
	if t >= next_log:
		next_log = t + 0.5
		for uid in ia.state:
			var st: Dictionary = ia.state[uid]
			var s := ""
			for k in st:
				var v = st[k]
				if v is bool:
					if v: s += k + " "
				elif v is float:
					s += "%s=%.3f " % [k, v]
			if OS.has_environment("OA_IA_POS"):
				for key in ia.rigs[uid]["objs"]:
					var m: Dictionary = ia.rigs[uid]["nodes"][key]
					s += "%s%s " % [m["name"], (m["node"] as Node3D).global_position]
			print("IAST %.1f %s %s" % [t, g.actors[uid]["name"], s])
