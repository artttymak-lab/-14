extends Node2D

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		print("KEY: ", OS.get_keycode_string(event.keycode), " physical: ", OS.get_keycode_string(event.physical_keycode))
