extends Node
# diagnostyka Etapu 155: prostowanie pojazdu naziemnego (GroundUnit 0x10001a40).
# OA_GU_TIP="<nazwa>,<t>[,oś]" — w chwili t kładzie pojazd na bok (obrót 90° wokół przodu, oś "z")
# (\"-z\" — na drugi bok) albo na przód / tył (oś \"x\" / \"-x\"); potem co 0.25 s wypisuje góra.y, na ziemi, |L| i siłę k.
var name_pat := ""
var t_tip := 3.0
var axis := "z"
var t := 0.0
var done := false
var next := 0.0
func _ready():
	var p := OS.get_environment("OA_GU_TIP").split(",")
	name_pat = p[0]
	if p.size() > 1:
		t_tip = float(p[1])
	if p.size() > 2:
		axis = p[2]
func _process(delta):
	t += delta
	var g = get_parent()
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if not a.has("gai") or a["gai"] == null or a["gai"].body == null or not String(a["name"]).match(name_pat):
			continue
		var b = a["gai"].body
		var n: Node3D = a["node"]
		if not done and t >= t_tip:
			done = true
			var xf := n.global_transform
			var ax: Vector3 = (-xf.basis.z if axis.ends_with("z") else xf.basis.x).normalized()
			xf.basis = Basis(ax, -PI * 0.5 if axis.begins_with("-") else PI * 0.5) * xf.basis
			xf.origin += Vector3(0, 0.05, 0)
			n.global_transform = xf
			b.p = Vector3()
			b.L = Vector3()
			b.idle = 0.0
			print("TIP %s t=%.2f oś=%s" % [a["name"], t, axis])
		if done and t >= next:
			next = t + 0.25
			print("TIPLOG t=%.2f up.y=%.3f ziemia=%s |L|=%.3f k=%.1f poz=%s" % [t, n.global_transform.basis.y.y, b.on_ground, b.L.length(), b.right_k, str(n.global_position)])
		return
