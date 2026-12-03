extends Node3D
func _ready() -> void:
	var ac := OaAircraft.new()
	ac.speed_pct = 100; ac.control_pct = 100; ac.mass = 100; ac.tick_rate = 1000.0/12.0
	ac.collisions = false; ac.simulate = false
	add_child(ac)
	ac.global_position = Vector3(0, 100, 0); ac.set_velocity(Vector3(0, 0, 4)); ac.throttle = 1.0; ac.start_engine()
	for i in 30: ac.step(1.0/60.0)
	ac.aileron = 1.0
	for k in 20:
		if k == 4: ac.elevator = 1.0
		for i in 6: ac.step(1.0/60.0)
		var b := ac.global_transform.basis
		print("t=%.1f bank(lewe.y)=%.2f nos=%s góra.y=%.2f" % [0.5 + (k+1)*0.1, b.x.y, b.z, b.y.y])
	OaDisplay.quit(get_tree())
