extends Node
func _ready():
	await get_tree().create_timer(1.0).timeout
	var g = get_tree().current_scene
	print("DOORANG ", g._door_angles())
