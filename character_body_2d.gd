extends CharacterBody2D

const SPEED: float = 330.0
const HURT_DURATION: float = 1.5
const HURT_ANIM_NAME: String = "hurt"
const SnowballScene := preload("res://Snowball.tscn")

@export var snowball_cooldown: float = 0.25
@export var snowball_damage: int = 1
@export var starting_snowballs: int = 5
@export var max_snowballs: int = 99
@export var auto_aim_range: float = 1200.0
@export var step_interval: float = 0.35

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var snowballs_count: int = 5
var last_dir: Vector2 = Vector2.DOWN
var _invuln_timer: float = 0.0
var _is_hurting: bool = false
var _shoot_timer: float = 0.0
var _step_timer: float = 0.0
var _last_move_dir: Vector2 = Vector2.RIGHT
var _snow_hud_label: Label = null
var _touch: Node = null


func _ready() -> void:
	add_to_group("player")
	snowballs_count = clampi(starting_snowballs, 0, max_snowballs)
	_ensure_snow_hud()
	_update_snow_hud()
	if anim != null and not anim.animation_finished.is_connected(_on_anim_finished):
		anim.animation_finished.connect(_on_anim_finished)


func _get_touch() -> Node:
	if _touch == null or not is_instance_valid(_touch):
		_touch = get_tree().get_first_node_in_group("touch_controls")
	return _touch


func _touch_is_active() -> bool:
	var t := _get_touch()
	return t != null and bool(t.call("is_active"))


func _ensure_snow_hud() -> void:
	if _snow_hud_label != null and is_instance_valid(_snow_hud_label):
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	var layer := CanvasLayer.new()
	layer.name = "SnowballHudLayer"
	layer.layer = 20

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)

	var label := Label.new()
	label.name = "SnowballCounterLabel"
	label.add_theme_font_size_override("font_size", 22)
	panel.add_child(label)
	layer.add_child(panel)
	scene_root.call_deferred("add_child", layer)
	_snow_hud_label = label


func _update_snow_hud() -> void:
	if _snow_hud_label != null and is_instance_valid(_snow_hud_label):
		_snow_hud_label.text = "%s: %d" % [Loc.t("snowballs"), snowballs_count]


func add_snowballs(amount: int) -> void:
	if amount <= 0:
		return
	snowballs_count = mini(max_snowballs, snowballs_count + amount)
	_update_snow_hud()


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		if anim != null:
			anim.modulate.a = 0.45 if sin(Time.get_ticks_msec() * 0.035) < 0.0 else 1.0
		if _invuln_timer == 0.0 and anim != null:
			anim.modulate.a = 1.0

	if OS.is_debug_build() and Input.is_key_pressed(KEY_H) and _invuln_timer <= 0.0:
		take_freeze_damage(1)

	var x_axis: float = 0.0
	var y_axis: float = 0.0

	if _is_move_pressed("move_left", "ui_left", KEY_A):
		x_axis -= 1.0
	if _is_move_pressed("move_right", "ui_right", KEY_D):
		x_axis += 1.0
	if _is_move_pressed("move_up", "ui_up", KEY_W):
		y_axis -= 1.0
	if _is_move_pressed("move_down", "ui_down", KEY_S):
		y_axis += 1.0

	var input_dir: Vector2 = Vector2(x_axis, y_axis)
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	if input_dir == Vector2.ZERO and _touch_is_active():
		var t := _get_touch()
		if t != null and "move_vector" in t:
			input_dir = (t.move_vector as Vector2).limit_length(1.0)

	velocity = input_dir * SPEED
	move_and_slide()

	if not _is_hurting:
		if input_dir != Vector2.ZERO:
			last_dir = input_dir
			_play_walk(input_dir, true)
			_process_step_sound(delta)
		else:
			_step_timer = 0.0
			_play_walk(last_dir, false)
	else:
		_step_timer = 0.0

	_process_snowball_attack(delta)


func _process_step_sound(delta: float) -> void:
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = maxf(0.1, step_interval)
		if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
			SoundManager.play_sfx("player_step", -4.0, 0.96, 1.04)


func _is_move_pressed(custom_action: String, ui_action: String, fallback_key: Key) -> bool:
	if InputMap.has_action(custom_action) and Input.is_action_pressed(custom_action):
		return true
	if InputMap.has_action(ui_action) and Input.is_action_pressed(ui_action):
		return true
	return Input.is_key_pressed(fallback_key)


func _play_walk(dir: Vector2, moving: bool) -> void:
	if anim == null or anim.sprite_frames == null:
		return

	if not moving:
		anim.stop()
		return

	var anim_name := "walk_down"
	if abs(dir.x) > abs(dir.y):
		anim_name = "walk_left" if dir.x < 0.0 else "walk_right"
	else:
		anim_name = "walk_up" if dir.y < 0.0 else "walk_down"

	if anim.sprite_frames.has_animation(anim_name):
		if anim.animation != anim_name or not anim.is_playing():
			anim.play(anim_name)


func take_freeze_damage(steps: int = 1, cooldown: float = HURT_DURATION) -> void:
	if _invuln_timer > 0.0:
		return

	_invuln_timer = cooldown

	if anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(HURT_ANIM_NAME):
		anim.sprite_frames.set_animation_loop(HURT_ANIM_NAME, false)
		_is_hurting = true
		anim.play(HURT_ANIM_NAME)

	var hud := get_tree().get_first_node_in_group("hp_hud")
	if hud != null and hud.has_method("on_damage_triggered"):
		hud.on_damage_triggered(steps)


func warm_up(amount: int = 1) -> void:
	if amount <= 0:
		return

	var hud := get_tree().get_first_node_in_group("hp_hud")
	if hud != null and hud.has_method("thaw_step"):
		hud.thaw_step(amount)

	if anim != null and _invuln_timer <= 0.0:
		var tw := create_tween()
		tw.tween_property(anim, "modulate", Color(1.0, 0.88, 0.72, 1.0), 0.12)
		tw.tween_property(anim, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.22)


func _on_anim_finished() -> void:
	if anim != null and anim.animation == HURT_ANIM_NAME:
		_is_hurting = false


func _process_snowball_attack(delta: float) -> void:
	if _shoot_timer > 0.0:
		_shoot_timer -= delta

	if velocity.length_squared() > 1.0:
		_last_move_dir = velocity.normalized()

	var touch := _get_touch()
	var touch_on: bool = touch != null and bool(touch.call("is_active"))

	var mouse_shoot := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if touch_on and touch.has_method("any_finger_down") and bool(touch.call("any_finger_down")):
		mouse_shoot = false

	var action_shoot := InputMap.has_action("shoot") and Input.is_action_pressed("shoot")
	var wants_shoot := mouse_shoot or action_shoot or Input.is_key_pressed(KEY_SPACE)
	if touch_on and "fire_held" in touch and bool(touch.fire_held):
		wants_shoot = true

	if wants_shoot and _shoot_timer <= 0.0 and snowballs_count > 0 and SnowballScene != null:
		_shoot_snowball()
		_shoot_timer = snowball_cooldown


func _find_nearest_enemy() -> Node2D:
	var best_enemy: Node2D = null
	var best_dist: float = auto_aim_range

	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("enemies"))
	if candidates.is_empty() and get_tree().current_scene != null:
		_collect_damageable_nodes(get_tree().current_scene, candidates)

	for item in candidates:
		var enemy := item as Node2D
		if not is_instance_valid(enemy) or enemy == self:
			continue
		if not enemy.has_method("take_snowball_damage"):
			continue
		if "is_dead" in enemy and bool(enemy.is_dead):
			continue
		var dist := global_position.distance_to(enemy.global_position)
		if dist <= best_dist:
			best_dist = dist
			best_enemy = enemy

	return best_enemy


func _collect_damageable_nodes(node: Node, out: Array[Node]) -> void:
	if node != self and node.has_method("take_snowball_damage"):
		out.append(node)
	for child in node.get_children():
		_collect_damageable_nodes(child, out)


func _shoot_snowball() -> void:
	var instance := SnowballScene.instantiate()
	if instance == null:
		return

	var target_enemy := _find_nearest_enemy()
	var aim_dir: Vector2 = _last_move_dir if _last_move_dir.length_squared() > 0.001 else last_dir
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT
	aim_dir = aim_dir.normalized()

	if target_enemy != null:
		var to_enemy := target_enemy.global_position - global_position
		if to_enemy.length_squared() > 1.0:
			aim_dir = to_enemy.normalized()

	snowballs_count = maxi(0, snowballs_count - 1)
	_update_snow_hud()

	if "shooter" in instance:
		instance.shooter = self
	if "damage" in instance:
		instance.damage = snowball_damage
	if "direction" in instance:
		instance.direction = aim_dir
	if "homing_target" in instance:
		instance.homing_target = target_enemy

	var parent_node: Node = get_parent() if get_parent() != null else get_tree().current_scene
	parent_node.add_child(instance)

	if instance is Node2D:
		(instance as Node2D).global_position = global_position + aim_dir * 24.0
