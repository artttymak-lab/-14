extends CharacterBody2D
class_name EnemyMouse

signal defeated(enemy: EnemyMouse)

@export var speed: float = 120.0
@export var return_speed: float = 100.0
@export var max_hp: int = 2
@export var contact_damage: int = 1
@export var attack_cooldown: float = 0.75
@export var stop_distance: float = 18.0
@export var bounds_padding: float = 24.0
@export var hurt_anim_duration: float = 0.22
@export var mouse_scale: float = 0.3
@export var enemy_collision_layer: int = 2
@export var wall_collision_mask: int = 1

@export_group("Movement Variety")
@export var base_speed_spread: float = 16.0
@export var dynamic_speed_delta: float = 18.0
@export var speed_change_min_interval: float = 1.1
@export var speed_change_max_interval: float = 2.3
@export var separation_radius: float = 26.0
@export var separation_force: float = 110.0

var hp: int = 2
var is_dead: bool = false
var _is_dying: bool = false
var _hurt_timer: float = 0.0
var _attack_timer: float = 0.0
var home_position: Vector2 = Vector2.ZERO
var room_bounds: Rect2 = Rect2()
var has_room_bounds: bool = false
var is_player_in_room: bool = false
var target_player: Node2D = null

var _personal_base_speed: float = 120.0
var _current_speed_mod: float = 0.0
var _target_speed_mod: float = 0.0
var _speed_timer: float = 0.0
var _personal_offset: Vector2 = Vector2.ZERO
var _offset_timer: float = 0.0
var _punch_base_pos: Vector2 = Vector2.ZERO
var _punch_base_scale_x: float = 1.0

@onready var sprite_node: Node2D = get_node_or_null("Sprite2D")
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var punch_effect: AnimatedSprite2D = get_node_or_null("PunchEffect")
@onready var body_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_init_movement_variety()
	_apply_mouse_scale()
	_configure_pass_through_player()

	if punch_effect != null:
		_punch_base_pos = punch_effect.position
		_punch_base_scale_x = absf(punch_effect.scale.x) if punch_effect.scale.x != 0.0 else 1.0
		punch_effect.visible = false
		punch_effect.stop()
		if not punch_effect.animation_finished.is_connected(_on_punch_effect_finished):
			punch_effect.animation_finished.connect(_on_punch_effect_finished)

	if home_position == Vector2.ZERO:
		home_position = global_position

	if anim_sprite != null and not anim_sprite.animation_finished.is_connected(_on_anim_sprite_finished):
		anim_sprite.animation_finished.connect(_on_anim_sprite_finished)

	_play_idle_or_default()


func _init_movement_variety() -> void:
	_personal_base_speed = maxf(25.0, speed + randf_range(-base_speed_spread, base_speed_spread))
	_roll_new_speed_mod()
	_current_speed_mod = _target_speed_mod
	_roll_new_personal_offset()


func _roll_new_speed_mod() -> void:
	var spread := maxf(15.0, minf(20.0, dynamic_speed_delta))
	_target_speed_mod = randf_range(-spread, spread)
	_speed_timer = randf_range(speed_change_min_interval, speed_change_max_interval)


func _roll_new_personal_offset() -> void:
	var angle := randf() * TAU
	var radius := randf_range(12.0, 34.0)
	_personal_offset = Vector2(cos(angle), sin(angle)) * radius
	_offset_timer = randf_range(0.6, 1.4)


func _get_active_chase_speed() -> float:
	var mult := 1.0
	if has_node("/root/GameProgress"):
		mult = lerpf(1.0, GameProgress.get_difficulty_scale(), 0.5)
	return maxf(20.0, (_personal_base_speed + _current_speed_mod) * mult)


func _apply_mouse_scale() -> void:
	scale = Vector2(mouse_scale, mouse_scale)


func _configure_pass_through_player() -> void:
	if enemy_collision_layer > 0:
		collision_layer = 1 << (enemy_collision_layer - 1)
	if wall_collision_mask > 0:
		collision_mask = 1 << (wall_collision_mask - 1)

	for node in get_tree().get_nodes_in_group("player"):
		if node is CollisionObject2D and enemy_collision_layer > 0:
			var body := node as CollisionObject2D
			var enemy_bit := 1 << (enemy_collision_layer - 1)
			body.collision_mask = body.collision_mask & ~enemy_bit


func setup_room(bounds: Rect2, spawn_pos: Vector2) -> void:
	room_bounds = bounds
	has_room_bounds = bounds.size != Vector2.ZERO
	home_position = spawn_pos
	global_position = spawn_pos
	_apply_mouse_scale()


func respawn_at_home() -> void:
	hp = max_hp
	is_dead = false
	_is_dying = false
	_hurt_timer = 0.0
	_attack_timer = 0.0
	velocity = Vector2.ZERO
	global_position = home_position
	is_player_in_room = false
	target_player = null
	_init_movement_variety()
	_apply_mouse_scale()

	if punch_effect != null:
		punch_effect.visible = false
		punch_effect.stop()

	if body_shape != null:
		body_shape.set_deferred("disabled", false)

	if anim_sprite != null:
		anim_sprite.rotation_degrees = 0.0
		anim_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if sprite_node != null:
		sprite_node.rotation_degrees = 0.0
		sprite_node.modulate = Color(1.0, 1.0, 1.0, 1.0)

	_play_idle_or_default()


func set_player_in_room(in_room: bool, player: Node2D = null) -> void:
	is_player_in_room = in_room
	target_player = player if in_room else null
	if in_room and target_player is CollisionObject2D and enemy_collision_layer > 0:
		var body := target_player as CollisionObject2D
		var enemy_bit := 1 << (enemy_collision_layer - 1)
		body.collision_mask = body.collision_mask & ~enemy_bit
	if (not in_room or is_dead or _is_dying) and not is_dead:
		_play_idle_or_default()


func _physics_process(delta: float) -> void:
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)

	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		if _hurt_timer == 0.0 and not is_dead and not _is_dying:
			_reset_visual_tint()

	if is_dead or _is_dying:
		velocity = Vector2.ZERO
		return

	_speed_timer -= delta
	if _speed_timer <= 0.0:
		_roll_new_speed_mod()
	_current_speed_mod = lerpf(_current_speed_mod, _target_speed_mod, clampf(4.5 * delta, 0.0, 1.0))

	_offset_timer -= delta
	if _offset_timer <= 0.0:
		_roll_new_personal_offset()

	if is_player_in_room and is_instance_valid(target_player):
		_chase_player()
	else:
		_return_home()

	move_and_slide()

	if has_room_bounds:
		global_position.x = clampf(
			global_position.x,
			room_bounds.position.x + bounds_padding,
			room_bounds.end.x - bounds_padding
		)
		global_position.y = clampf(
			global_position.y,
			room_bounds.position.y + bounds_padding,
			room_bounds.end.y - bounds_padding
		)


func _compute_separation_push() -> Vector2:
	var push := Vector2.ZERO
	for item in get_tree().get_nodes_in_group("enemies"):
		var other := item as EnemyMouse
		if other == null or other == self or not is_instance_valid(other):
			continue
		if other.is_dead or other._is_dying:
			continue
		var diff := global_position - other.global_position
		var d := diff.length()
		if d > 0.001 and d < separation_radius:
			push += (diff / d) * ((separation_radius - d) / separation_radius)
	return push * separation_force


func _chase_player() -> void:
	var target_pos := target_player.global_position + _personal_offset
	if has_room_bounds:
		target_pos.x = clampf(target_pos.x, room_bounds.position.x + bounds_padding, room_bounds.end.x - bounds_padding)
		target_pos.y = clampf(target_pos.y, room_bounds.position.y + bounds_padding, room_bounds.end.y - bounds_padding)

	var to_target := target_pos - global_position
	var dist := to_target.length()
	var dist_to_player := global_position.distance_to(target_player.global_position)
	var sep := _compute_separation_push()

	if dist > stop_distance:
		var dir := to_target / dist
		velocity = dir * _get_active_chase_speed() + sep
		if _hurt_timer <= 0.0:
			_update_visual_direction(velocity if velocity.length_squared() > 1.0 else dir)
	else:
		velocity = sep * 0.5
		if _hurt_timer <= 0.0:
			if velocity.length_squared() > 4.0:
				_update_visual_direction(velocity)
			else:
				_play_idle_or_default()

	if dist_to_player <= stop_distance + 28.0 and _attack_timer <= 0.0:
		_perform_attack()


func _perform_attack() -> void:
	_attack_timer = attack_cooldown
	_play_punch_effect()
	if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
		SoundManager.play_sfx("mouse_attack", -2.0, 0.96, 1.04)
	if is_instance_valid(target_player) and target_player.has_method("take_freeze_damage"):
		target_player.take_freeze_damage(contact_damage)


func _play_punch_effect() -> void:
	if punch_effect == null or punch_effect.sprite_frames == null:
		return

	var anim_name := "punch"
	if not punch_effect.sprite_frames.has_animation(anim_name):
		var names := punch_effect.sprite_frames.get_animation_names()
		if names.is_empty():
			return
		anim_name = String(names[0])

	punch_effect.sprite_frames.set_animation_loop(anim_name, false)

	var attack_right := false
	if is_instance_valid(target_player):
		var dx := target_player.global_position.x - global_position.x
		if absf(dx) > 1.0:
			attack_right = dx > 0.0
	elif absf(velocity.x) > 1.0:
		attack_right = velocity.x > 0.0

	var offset_x := absf(_punch_base_pos.x)
	if attack_right:
		punch_effect.position = Vector2(offset_x, _punch_base_pos.y)
		punch_effect.scale.x = -_punch_base_scale_x
	else:
		punch_effect.position = Vector2(-offset_x, _punch_base_pos.y)
		punch_effect.scale.x = _punch_base_scale_x

	punch_effect.visible = true
	punch_effect.stop()
	punch_effect.frame = 0
	punch_effect.play(anim_name)


func _on_punch_effect_finished() -> void:
	if punch_effect != null:
		punch_effect.stop()
		punch_effect.visible = false


func _return_home() -> void:
	var to_home := home_position - global_position
	var dist := to_home.length()

	if dist > 4.0:
		var dir := to_home / dist
		velocity = dir * return_speed
		if _hurt_timer <= 0.0:
			_update_visual_direction(dir)
	else:
		global_position = home_position
		velocity = Vector2.ZERO
		if _hurt_timer <= 0.0:
			_play_idle_or_default()


func take_snowball_damage(damage: int = 1) -> void:
	if is_dead or _is_dying:
		return

	if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
		SoundManager.play_sfx("snowball_hit", 0.0, 0.96, 1.04)

	hp = maxi(0, hp - maxi(1, damage))

	if hp <= 0:
		if has_node("/root/GameProgress"):
			GameProgress.mice_defeated += 1
			GameProgress.add_points(10)
		_start_death_sequence()
		return

	_play_hurt_reaction()


func _play_hurt_reaction() -> void:
	_hurt_timer = hurt_anim_duration
	var visual: CanvasItem = anim_sprite if anim_sprite != null else sprite_node
	if visual != null:
		visual.modulate = Color(1.0, 0.35, 0.35, 1.0)

	if anim_sprite != null and anim_sprite.sprite_frames != null:
		var hurt_anim := _find_existing_anim(["hurt", "hit"])
		if not hurt_anim.is_empty():
			anim_sprite.sprite_frames.set_animation_loop(hurt_anim, false)
			anim_sprite.play(hurt_anim)


func _reset_visual_tint() -> void:
	var visual: CanvasItem = anim_sprite if anim_sprite != null else sprite_node
	if visual != null:
		visual.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _start_death_sequence() -> void:
	_is_dying = true
	_hurt_timer = 0.0
	velocity = Vector2.ZERO

	if punch_effect != null:
		punch_effect.stop()
		punch_effect.visible = false

	if body_shape != null:
		body_shape.set_deferred("disabled", true)

	_reset_visual_tint()

	if anim_sprite != null and anim_sprite.sprite_frames != null:
		var death_anim := _find_existing_anim(["death", "die", "fall", "dead"])
		if not death_anim.is_empty():
			anim_sprite.sprite_frames.set_animation_loop(death_anim, false)
			anim_sprite.play(death_anim)
			return

	is_dead = true
	_is_dying = false
	if sprite_node != null:
		var tween := create_tween()
		tween.tween_property(sprite_node, "rotation_degrees", 90.0, 0.15)
		tween.parallel().tween_property(sprite_node, "modulate", Color(0.65, 0.65, 0.65, 0.75), 0.15)
	elif anim_sprite != null:
		anim_sprite.rotation_degrees = 90.0
		anim_sprite.modulate = Color(0.65, 0.65, 0.65, 0.75)

	defeated.emit(self)


func _on_anim_sprite_finished() -> void:
	if anim_sprite == null:
		return

	var current_anim := String(anim_sprite.animation)
	if _is_dying and current_anim in ["death", "die", "fall", "dead"]:
		_is_dying = false
		is_dead = true
		anim_sprite.stop()
		if anim_sprite.sprite_frames != null:
			var frame_count := anim_sprite.sprite_frames.get_frame_count(current_anim)
			if frame_count > 0:
				anim_sprite.frame = frame_count - 1
		defeated.emit(self)
		return

	if current_anim in ["hurt", "hit"] and not is_dead and not _is_dying:
		_reset_visual_tint()
		if is_player_in_room and is_instance_valid(target_player):
			var dir := (target_player.global_position - global_position).normalized()
			if dir.length_squared() > 0.001:
				_update_visual_direction(dir)
		else:
			_play_idle_or_default()


func _find_existing_anim(candidates: Array[String]) -> String:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return ""
	for anim_name in candidates:
		if anim_sprite.sprite_frames.has_animation(anim_name):
			return anim_name
	return ""


func _update_visual_direction(dir: Vector2) -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return

	var anim_name := "down"
	if absf(dir.x) > absf(dir.y):
		anim_name = "left" if dir.x < 0.0 else "right"
	else:
		anim_name = "up" if dir.y < 0.0 else "down"

	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)
	elif sprite_node != null and sprite_node is Sprite2D:
		var s := sprite_node as Sprite2D
		if absf(dir.x) > 0.05:
			s.flip_h = dir.x < 0.0


func _play_idle_or_default() -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	if anim_sprite.sprite_frames.has_animation("default"):
		if anim_sprite.animation != "default":
			anim_sprite.play("default")
	else:
		anim_sprite.stop()
