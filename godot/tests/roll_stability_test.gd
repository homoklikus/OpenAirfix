# Stateczność boczna OaAircraft: start w przechyle, stery neutralne, pełny gaz; co 0.5 s: przechył i wysokość.
#   godot --headless --path godot res://tests/roll_stability_test.tscn
extends Node3D

func _ready() -> void:
	for bank in [60.0, 120.0]:
		var ac := OaAircraft.new()
		ac.speed_pct = 100
		ac.control_pct = 100
		ac.mass = 100
		ac.collisions = false
		ac.simulate = false
		add_child(ac)
		ac.global_transform = Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(bank)), Vector3(0, 100, 0))
		ac.set_velocity(ac.global_transform.basis.z * 3.0)
		ac.throttle = 1.0
		ac.start_engine()
		var line := "przechył %3.0f°:" % bank
		for i in 13:
			if i > 0:
				for k in 30:
					ac.step(1.0 / 60.0)
			var upy := ac.global_transform.basis.y.y
			line += " %.0f°/%.1f" % [rad_to_deg(acos(clamp(upy, -1.0, 1.0))), ac.global_position.y - 100.0]
		print(line)
		ac.queue_free()
	OaDisplay.quit(get_tree())
