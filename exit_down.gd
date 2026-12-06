extends Area2D

@export var room_offset: Vector2i = Vector2i(0, 1) # (0, 1) — вниз, (1, 0) — вправо

func _on_body_entered(body: Node2D) -> void:
	if body.name != "Player":
		return
	print("EXIT TRIGGERED: ", body.name)
	var level := get_tree().current_scene
	if level and level.has_method("move_to_room_offset"):
		level.move_to_room_offset(room_offset)
