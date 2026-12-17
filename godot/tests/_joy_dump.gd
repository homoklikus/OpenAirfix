# Diagnostyka (Etap 312): urządzenia wejścia i położenia osi w spoczynku (zapis do work/pomiary/etap312/joy.txt)
extends Node
var t := 0.0
var lines := []
func _process(dt: float) -> void:
	t += dt
	if t < 1.0:
		return
	for d in Input.get_connected_joypads():
		var ax := []
		for a in 10:
			ax.append("%d:%+.3f" % [a, Input.get_joy_axis(d, a)])
		lines.append("urządzenie %d „%s” znane=%s guid=%s osie %s" % [d, Input.get_joy_name(d), Input.is_joy_known(d), Input.get_joy_guid(d), " ".join(ax)])
		lines.append("  info %s" % [Input.get_joy_info(d)])
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../work/pomiary/etap312/joy.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	get_tree().quit()
