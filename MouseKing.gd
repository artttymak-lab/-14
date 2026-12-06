extends CharacterBody2D
class_name MouseKing

signal defeated(boss: MouseKing)
signal hp_changed(current: int, maximum: int)
signal phase_changed(phase: int)

enum State { INTRO, IDLE, TELEGRAPH, SWEEP, RECOVER, PHASE_SWITCH, DYING }

@export var max_hp: int = 18
@export var score_reward: int = 500
@export var center_y_ratio: float = 0.34

@export_group("Animations")
@export var anim_idle: String = "idle"
@export var anim_hurt: String = "hurt"
@export var anim_phase_switch: String = "phase_switch"
@export var anim_hand_telegraph: String = "telegraph"
@export var anim_hand_sweep: String = "sweep"

@export_group("Timings & Hand Sweep")
@export var intro_time: float = 0.65
@export var idle_time: float = 1.15
@export var hand_appear_time: float = 0.35
@export var telegraph_time: float = 0.45
@export var sweep_time: float = 0.34
@export var return_time: float = 0.30
@export var hand_disappear_time: float = 0.35
@export var recover_time: float = 0.55
@export var phase_switch_time: float = 0.85
@export var hand_overshoot: float = 140.0

@export_group("Damage & Phases")
@export var contact_damage: int = 1
@export var hand_damage: int = 1
@export var hit_cooldown: float = 0.75
@export var phase2_at: float = 0.66
@export var phase3_at: float = 0.33

var hp: int = 18
var is_dead: bool = false
var target: Node2D = null
var arena: Rect2 = Rect2(0, 0, 1152, 648)
var has_arena: bool = false

var _state: State = State.INTRO
var _state_time: float = 0.0
var _phase: int = 1
var _active: bool = false
var _hit_cd: float = 0.0
var _flash_timer: float = 0.0
var _idle_phase: float = 0.0
var _next_left: bool = true
var _sweep_started: bool = false
var _playing_one_shot_body_anim: bool = false

@onready var _body_pivot: Node2D = _find_body_pivot()
@onready var _body_anim: AnimatedSprite2D = _find_body_anim()
@onready var _body_area: Area2D = _find_body_area()
@onready var _left_hand: Node2D = get_node_or_null("LeftHand") as Node2D
@onready var _right_hand: Node2D = get_node_or_null("RightHand") as Node2D

var _hand_tween: Tween
var _body_tween: Tween


func _find_body_pivot() -> Node2D:
	var p := get_node_or_null("BodyPivot") as Node2D
	if p != null:
		return p
	return self


func _find_body_anim() -> AnimatedSprite2D:
	if _body_pivot != null:
		for path in ["AnimatedSprite2D", "BossAnim"]:
			var n := _body_pivot.get_node_or_null(path)
			if n is AnimatedSprite2D:
				return n as AnimatedSprite2D
		for c in _body_pivot.get_children():
			if c is AnimatedSprite2D:
				return c as AnimatedSprite2D
	for path in ["AnimatedSprite2D", "BossAnim"]:
		var n := get_node_or_null(path)
		if n is AnimatedSprite2D:
			return n as AnimatedSprite2D
	return null


func _find_body_area() -> Area2D:
	if _body_pivot != null:
		var a := _body_pivot.get_node_or_null("BossBodyArea") as Area2D
		if a != null:
			return a
		for c in _body_pivot.get_children():
			if c is Area2D:
				return c as Area2D
	return get_node_or_null("BossBodyArea") as Area2D


func _ready() -> void:
	add_to_group("enemies")
	z_index = 40
	hp = max_hp
	velocity = Vector2.ZERO

	_connect_areas()
	if _body_anim != null and not _body_anim.animation_finished.is_connected(_on_body_anim_finished):
		_body_anim.animation_finished.connect(_on_body_anim_finished)

	_show_body_ready()
	_hide_hand(_left_hand)
	_hide_hand(_right_hand)


func _connect_areas() -> void:
	if _body_area != null:
		_body_area.monitoring = true
		_body_area.monitorable = true
		if not _body_area.body_entered.is_connected(_on_hazard_body_entered):
			_body_area.body_entered.connect(_on_hazard_body_entered)
		if not _body_area.area_entered.is_connected(_on_hazard_area_entered):
			_body_area.area_entered.connect(_on_hazard_area_entered)

	for hand in [_left_hand, _right_hand]:
		if hand == null:
			continue
		var area := hand.get_node_or_null("HandArea") as Area2D
		if area == null:
			for c in hand.get_children():
				if c is Area2D:
					area = c as Area2D
					break
		if area != null:
			area.monitoring = true
			area.monitorable = true
			if not area.body_entered.is_connected(_on_hazard_body_entered):
				area.body_entered.connect(_on_hazard_body_entered)
			if not area.area_entered.is_connected(_on_hazard_area_entered):
				area.area_entered.connect(_on_hazard_area_entered)


func setup_arena(bounds: Rect2, spawn_pos: Vector2) -> void:
	arena = bounds
	has_arena = bounds.size != Vector2.ZERO
	if has_arena:
		global_position = Vector2(
			arena.position.x + arena.size.x * 0.5,
			arena.position.y + arena.size.y * clampf(center_y_ratio, 0.15, 0.75)
		)
	elif spawn_pos != Vector2.ZERO:
		global_position = spawn_pos


func start_fight(player: Node2D) -> void:
	if is_dead:
		return
	target = player
	_active = true
	visible = true
	z_index = 40
	set_process(true)
	set_physics_process(true)
	velocity = Vector2.ZERO
	_show_body_ready()
	hp_changed.emit(hp, max_hp)
	phase_changed.emit(_phase)
	_enter(State.INTRO)


func stop_fight() -> void:
	_active = false
	target = null
	velocity = Vector2.ZERO
	_sweep_started = false
	_playing_one_shot_body_anim = false
	if _hand_tween != null and _hand_tween.is_valid():
		_hand_tween.kill()
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
	_hide_hand(_left_hand)
	_hide_hand(_right_hand)
	_show_body_ready()
	set_process(false)
	set_physics_process(false)


func set_player_in_room(in_room: bool, player: Node2D = null) -> void:
	if in_room:
		start_fight(player)
	else:
		stop_fight()


func take_snowball_damage(damage: int = 1) -> void:
	if is_dead or not _active or _state == State.DYING or _state == State.PHASE_SWITCH:
		return

	hp = maxi(0, hp - maxi(1, damage))
	_flash_timer = 0.14
	hp_changed.emit(hp, max_hp)
	_play_body_one_shot(anim_hurt)

	if hp <= 0:
		_die()
		return

	var new_phase := _phase_for_hp()
	if new_phase > _phase:
		_phase = new_phase
		phase_changed.emit(_phase)
		_enter(State.PHASE_SWITCH)


func _phase_for_hp() -> int:
	var ratio := float(hp) / float(maxi(1, max_hp))
	if ratio <= phase3_at:
		return 3
	if ratio <= phase2_at:
		return 2
	return 1


func _phase_speed_mult() -> float:
	match _phase:
		2:
			return 1.2
		3:
			return 1.4
	return 1.0


func _play_body_anim_safe(anim_name: String) -> void:
	if _body_anim == null or _body_anim.sprite_frames == null:
		return
	if _body_anim.sprite_frames.has_animation(anim_name):
		if _body_anim.animation != anim_name or not _body_anim.is_playing():
			_body_anim.play(anim_name)
	elif _body_anim.sprite_frames.has_animation("default"):
		if _body_anim.animation != "default" or not _body_anim.is_playing():
			_body_anim.play("default")


func _play_body_one_shot(anim_name: String) -> void:
	if _body_anim == null or _body_anim.sprite_frames == null:
		return
	if _body_anim.sprite_frames.has_animation(anim_name):
		_playing_one_shot_body_anim = true
		_body_anim.play(anim_name)


func _on_body_anim_finished() -> void:
	_playing_one_shot_body_anim = false
	if not is_dead:
		_play_body_anim_safe(anim_phase_switch if _state == State.PHASE_SWITCH else anim_idle)


func _show_body_ready() -> void:
	visible = true
	if _body_pivot != null and _body_pivot != self:
		_body_pivot.visible = true
		_body_pivot.position = Vector2.ZERO
		_body_pivot.modulate = Color.WHITE
	if _body_anim != null:
		_body_anim.visible = true
		_body_anim.modulate = Color.WHITE
		_play_body_anim_safe(anim_idle)


func _hide_hand(hand: Node2D) -> void:
	if hand == null:
		return
	hand.visible = false
	hand.modulate = Color(1, 1, 1, 0)
	hand.rotation = 0.0


func _play_body_appear() -> void:
	_show_body_ready()
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
	if _body_pivot != null and _body_pivot != self:
		_body_pivot.modulate = Color(1, 1, 1, 0.35)
		_body_tween = create_tween()
		_body_tween.tween_property(_body_pivot, "modulate:a", 1.0, maxf(0.15, intro_time * 0.5)).set_trans(Tween.TRANS_SINE)


func _enter(new_state: State) -> void:
	_state = new_state
	_state_time = 0.0
	_sweep_started = false
	velocity = Vector2.ZERO

	if new_state == State.INTRO:
		_play_body_appear()
	elif new_state == State.PHASE_SWITCH:
		_play_body_one_shot(anim_phase_switch)
	elif new_state == State.IDLE and not _playing_one_shot_body_anim:
		_play_body_anim_safe(anim_idle)
	elif new_state == State.TELEGRAPH:
		_start_hand_sweep_cycle()


func _physics_process(delta: float) -> void:
	velocity = Vector2.ZERO
	_show_body_ready()
	if _state == State.DYING or not _active:
		return

	_state_time += delta
	_idle_phase += delta
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)

	if _body_pivot != null and _body_pivot != self:
		_body_pivot.position.y = sin(_idle_phase * 2.5) * 4.0

	if not _playing_one_shot_body_anim:
		_play_body_anim_safe(anim_idle)

	match _state:
		State.INTRO:
			if _state_time >= intro_time:
				_enter(State.IDLE)
		State.IDLE:
			if _state_time >= idle_time / _phase_speed_mult():
				_enter(State.TELEGRAPH)
		State.TELEGRAPH:
			pass
		State.SWEEP:
			pass
		State.RECOVER:
			if _state_time >= recover_time / _phase_speed_mult():
				_enter(State.IDLE)
		State.PHASE_SWITCH:
			if _state_time >= phase_switch_time:
				_enter(State.IDLE)

	_update_tint()


func _start_hand_sweep_cycle() -> void:
	if _sweep_started or is_dead or not _active:
		return
	_sweep_started = true

	var hand := _left_hand if _next_left else _right_hand
	_next_left = not _next_left
	if hand == null:
		_enter(State.RECOVER)
		return

	var base_rect := arena if has_arena else Rect2(global_position - Vector2(576, 180), Vector2(1152, 520))
	var portal_x := base_rect.position.x + (135.0 if hand == _left_hand else base_rect.size.x - 135.0)
	var portal_y := global_position.y + 70.0
	var origin_pos := Vector2(portal_x, portal_y)

	var p_pos := target.global_position if is_instance_valid(target) else (base_rect.position + base_rect.size * 0.5)
	var dir := p_pos - origin_pos
	if dir.length() < 1.0:
		dir = Vector2(1.0 if hand == _left_hand else -1.0, 0.35)
	dir = dir.normalized()

	var end_pos := p_pos + dir * hand_overshoot
	end_pos.x = clampf(end_pos.x, base_rect.position.x + 60.0, base_rect.end.x - 60.0)
	end_pos.y = clampf(end_pos.y, base_rect.position.y + 70.0, base_rect.end.y - 60.0)

	var hand_anim := hand.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if hand_anim == null:
		for c in hand.get_children():
			if c is AnimatedSprite2D:
				hand_anim = c as AnimatedSprite2D
				break
	if hand_anim != null and hand_anim.sprite_frames != null and hand_anim.sprite_frames.has_animation(anim_hand_telegraph):
		hand_anim.play(anim_hand_telegraph)

	hand.global_position = origin_pos
	hand.rotation = 0.0
	hand.modulate = Color(1.0, 1.0, 1.0, 0.0)
	hand.visible = true

	if _hand_tween != null and _hand_tween.is_valid():
		_hand_tween.kill()

	var mult := _phase_speed_mult()
	_hand_tween = create_tween()

	_hand_tween.tween_property(hand, "modulate:a", 1.0, hand_appear_time / mult).set_trans(Tween.TRANS_SINE)
	_hand_tween.tween_interval(telegraph_time / mult)
	_hand_tween.tween_callback(func() -> void:
		if not is_dead and _active:
			_state = State.SWEEP
			if hand_anim != null and hand_anim.sprite_frames != null and hand_anim.sprite_frames.has_animation(anim_hand_sweep):
				hand_anim.play(anim_hand_sweep)
	)
	_hand_tween.tween_property(hand, "rotation", dir.angle() * 0.25, 0.07)
	_hand_tween.tween_property(hand, "global_position", end_pos, sweep_time / mult).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_hand_tween.tween_property(hand, "global_position", origin_pos, return_time / mult).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hand_tween.tween_property(hand, "modulate:a", 0.0, hand_disappear_time / mult).set_trans(Tween.TRANS_SINE)

	_hand_tween.tween_callback(func() -> void:
		_hide_hand(hand)
		if not is_dead and _active:
			_enter(State.RECOVER)
	)


func _die() -> void:
	is_dead = true
	_state = State.DYING
	_active = false
	velocity = Vector2.ZERO

	if _hand_tween != null and _hand_tween.is_valid():
		_hand_tween.kill()
	_hide_hand(_left_hand)
	_hide_hand(_right_hand)

	if _body_area != null:
		_body_area.set_deferred("monitoring", false)

	if has_node("/root/GameProgress"):
		GameProgress.add_points(score_reward)
		GameProgress.commit_run()
	defeated.emit(self)

	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
	_body_tween = create_tween()
	var fade_node: Node = _body_pivot if (_body_pivot != null and _body_pivot != self) else _body_anim
	if fade_node != null:
		_body_tween.tween_property(fade_node, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	_body_tween.tween_callback(queue_free)


func _on_hazard_body_entered(body: Node) -> void:
	if is_dead or not _active or _hit_cd > 0.0 or body == null:
		return
	if body.is_in_group("player"):
		_hit_cd = hit_cooldown
		if body.has_method("take_freeze_damage"):
			body.call("take_freeze_damage", hand_damage if _state == State.SWEEP else contact_damage)
		elif body.has_method("take_damage"):
			body.call("take_damage", hand_damage if _state == State.SWEEP else contact_damage)


func _on_hazard_area_entered(area: Area2D) -> void:
	if is_dead or not _active or area == null:
		return
	if area.is_in_group("player_snowball") or area.is_in_group("snowballs") or area.name.to_lower().contains("snow"):
		take_snowball_damage(1)
		area.queue_free()


func _update_tint() -> void:
	if _body_anim == null:
		return
	if _flash_timer > 0.0:
		_body_anim.modulate = Color(2.2, 1.2, 1.2, 1.0)
	elif _state == State.PHASE_SWITCH:
		_body_anim.modulate = Color(1.3, 0.85, 1.6, 1.0)
	else:
		_body_anim.modulate = Color.WHITE
