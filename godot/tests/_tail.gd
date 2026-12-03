extends Node
# Diagnostyka Etapu 61 (OA_TAIL=ułamek zdrowia): po 1 s zdrowie gracza = ułamek·maks. — ogony dymu i ognia
var t := 0.0
var done := false
func _process(dt: float) -> void:
	t += dt
	var g = get_parent()
	if done or t < 1.0 or not g.player_uid:
		return
	done = true
	var a: Dictionary = g.actors[g.player_uid]
	a["health"] = float(a["max_health"]) * OS.get_environment("OA_TAIL").to_float()
	var n := 0
	for e in g.effects.effects:
		if e["kind"] == "tail":
			n += 1
	print("OA_TAIL zdrowie ", a["health"], "/", a["max_health"], " ogonów ", n)
