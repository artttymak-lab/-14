extends CharacterBody2D

const SPEED: float = 220.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var last_dir: Vector2 = Vector2.DOWN


func _physics_process(_delta: float) -> void:
	var x_axis: float = 0.0
	var y_axis: float = 0.0

	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		x_axis -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		x_axis += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		y_axis -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		y_axis += 1.0

	var input_dir: Vector2 = Vector2(x_axis, y_axis)
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	velocity = input_dir * SPEED
	move_and_slide()

	if input_dir != Vector2.ZERO:
		last_dir = input_dir
		_play_dir_anim(input_dir, true)
	else:
		_play_dir_anim(last_dir, false)


func _play_dir_anim(dir: Vector2, moving: bool) -> void:
	if anim == null:
		return

	var anim_name: String = "walk_down"

	if abs(dir.x) > abs(dir.y):
		anim_name = "walk_left" if dir.x < 0.0 else "walk_right"
	else:
		anim_name = "walk_up" if dir.y < 0.0 else "walk_down"

	if anim.sprite_frames != null and anim.sprite_frames.has_animation(anim_name):
		anim.animation = anim_name
		anim.frame = 0
		if moving:
			anim.play(anim_name)
		else:
			anim.stop()
