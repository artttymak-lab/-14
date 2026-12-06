extends Control
class_name FreezeHpHud

signal all_hearts_frozen

@export var max_hearts: int = 3
@export var sprite_frames: SpriteFrames
@export var heart_scale: float = 3.2
@export var heart_spacing: float = 96.0
@export var margin_top: float = 32.0
@export var margin_right: float = 36.0
@export var idle_bob_amplitude: float = 2.0
@export var idle_bob_speed: float = 3.0

# 0 = idle (живое), 1 = half (полузамороженное), 2 = full (полностью замороженное)
var _heart_states: Array[int] = []
var _sprites: Array[AnimatedSprite2D] = []
var _is_playing_freeze: Array[bool] = []
var _time: float = 0.0
var _is_dead: bool = false

var _death_layer: CanvasLayer
var _death_panel: PanelContainer
var _restart_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	add_to_group("hp_hud")
	_rebuild_hearts()
	_layout_top_right()
	_build_death_ui()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_layout_top_right()
	_layout_death_ui()


func _rebuild_hearts() -> void:
	for s in _sprites:
		if is_instance_valid(s):
			s.queue_free()
	_sprites.clear()
	_heart_states.clear()
	_is_playing_freeze.clear()
	_is_dead = false

	if sprite_frames != null and sprite_frames.has_animation("freeze"):
		sprite_frames.set_animation_loop("freeze", false)

	for i in range(max_hearts):
		_heart_states.append(0)
		_is_playing_freeze.append(false)

		var spr := AnimatedSprite2D.new()
		spr.name = "Heart_%d" % i
		spr.centered = true
		spr.texture_filter = TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(heart_scale, heart_scale)
		if sprite_frames != null:
			spr.sprite_frames = sprite_frames
		spr.animation_finished.connect(_on_heart_animation_finished.bind(i))
		add_child(spr)
		_sprites.append(spr)
		_apply_visual_state(i)


func _layout_top_right() -> void:
	var vp_size := get_viewport_rect().size
	var total_w := float(maxi(0, max_hearts - 1)) * heart_spacing + 120.0
	var total_h := 120.0

	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = Vector2(total_w, total_h)
	position = Vector2(maxf(0.0, vp_size.x - total_w - margin_right), margin_top)

	for i in range(_sprites.size()):
		var x_pos := 60.0 + float(i) * heart_spacing
		_sprites[i].position = Vector2(x_pos, 60.0)


func _build_death_ui() -> void:
	if _death_layer != null and is_instance_valid(_death_layer):
		_death_layer.queue_free()

	_death_layer = CanvasLayer.new()
	_death_layer.name = "DeathScreenLayer"
	_death_layer.layer = 100
	_death_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_death_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.04, 0.08, 0.16, 0.78)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_death_layer.add_child(backdrop)

	_death_panel = PanelContainer.new()
	_death_panel.name = "DeathPanel"
	_death_panel.custom_minimum_size = Vector2(420, 220)
	_death_layer.add_child(_death_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	_death_panel.add_child(vbox)

	var title := Label.new()
	title.text = "ТЫ УМЕР"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	vbox.add_child(title)

	_restart_button = Button.new()
	_restart_button.text = "Начать заново"
	_restart_button.custom_minimum_size = Vector2(240, 54)
	_restart_button.add_theme_font_size_override("font_size", 22)
	_restart_button.pressed.connect(restart_game)
	vbox.add_child(_restart_button)

	_death_layer.visible = false
	_layout_death_ui()


func _layout_death_ui() -> void:
	if _death_panel == null or not is_instance_valid(_death_panel):
		return
	var vp_size := get_viewport_rect().size
	var panel_size := _death_panel.get_combined_minimum_size()
	_death_panel.size = panel_size
	_death_panel.position = Vector2(
		maxf(0.0, (vp_size.x - panel_size.x) * 0.5),
		maxf(0.0, (vp_size.y - panel_size.y) * 0.5)
	)


func _process(delta: float) -> void:
	_time += delta
	for i in range(_sprites.size()):
		var spr := _sprites[i]
		if not is_instance_valid(spr):
			continue
		var base_y := 60.0
		var bob := sin(_time * idle_bob_speed + float(i) * 0.85) * idle_bob_amplitude
		var breathe := 1.0 + sin(_time * idle_bob_speed + float(i) * 0.85) * 0.04
		spr.position.y = base_y + bob
		if not _is_playing_freeze[i]:
			spr.scale = Vector2(heart_scale * breathe, heart_scale * breathe)


func on_damage_triggered(hits: int = 1) -> void:
	if _is_dead:
		return
	for _h in range(maxi(1, hits)):
		if not _step_next_heart():
			break
	if _are_all_full():
		_trigger_death()


func thaw_step(steps: int = 1) -> void:
	if _is_dead:
		return
	for _s in range(maxi(1, steps)):
		if not _step_prev_heart():
			break


func _step_prev_heart() -> bool:
	for i in range(_heart_states.size() - 1, -1, -1):
		if _heart_states[i] > 0:
			_heart_states[i] -= 1
			_is_playing_freeze[i] = false
			_trigger_thaw_visual(i)
			return true
	return false


func _trigger_thaw_visual(index: int) -> void:
	var spr := _sprites[index]
	if not is_instance_valid(spr):
		return
	_apply_visual_state(index)
	var tw := create_tween()
	tw.tween_property(spr, "modulate", Color(1.0, 0.85, 0.65, 1.0), 0.1)
	tw.tween_property(spr, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.2)


func _trigger_death() -> void:
	if _is_dead:
		return
	_is_dead = true
	all_hearts_frozen.emit()
	_layout_death_ui()
	if _death_layer != null and is_instance_valid(_death_layer):
		_death_layer.visible = true
	get_tree().paused = true


func restart_game() -> void:
	get_tree().paused = false
	_is_dead = false
	if _death_layer != null and is_instance_valid(_death_layer):
		_death_layer.visible = false
	get_tree().reload_current_scene()


func heal_all() -> void:
	_is_dead = false
	if _death_layer != null and is_instance_valid(_death_layer):
		_death_layer.visible = false
	for i in range(max_hearts):
		_heart_states[i] = 0
		_is_playing_freeze[i] = false
		_apply_visual_state(i)


func _step_next_heart() -> bool:
	for i in range(max_hearts):
		if _heart_states[i] < 2:
			_heart_states[i] += 1
			_trigger_step_visual(i)
			return true
	return false


func _are_all_full() -> bool:
	for state in _heart_states:
		if state < 2:
			return false
	return _heart_states.size() > 0


func _trigger_step_visual(index: int) -> void:
	var spr := _sprites[index]
	if spr.sprite_frames == null:
		return

	var tw := create_tween()
	tw.tween_property(spr, "scale", Vector2(heart_scale * 1.18, heart_scale * 1.18), 0.07)
	tw.tween_property(spr, "scale", Vector2(heart_scale, heart_scale), 0.12)

	if spr.sprite_frames.has_animation("freeze") and spr.sprite_frames.get_frame_count("freeze") > 0:
		spr.sprite_frames.set_animation_loop("freeze", false)
		_is_playing_freeze[index] = true
		spr.play("freeze")
	else:
		_is_playing_freeze[index] = false
		_apply_visual_state(index)


func _on_heart_animation_finished(index: int) -> void:
	if index < 0 or index >= _sprites.size():
		return
	if _is_playing_freeze[index]:
		_is_playing_freeze[index] = false
		_apply_visual_state(index)


func _apply_visual_state(index: int) -> void:
	var spr := _sprites[index]
	if spr.sprite_frames == null:
		return

	var target_anim := "idle"
	match _heart_states[index]:
		0:
			target_anim = "idle"
		1:
			target_anim = "half"
		2:
			target_anim = "full"

	if not spr.sprite_frames.has_animation(target_anim):
		target_anim = "idle"

	if spr.sprite_frames.has_animation(target_anim):
		spr.sprite_frames.set_animation_loop(target_anim, true)
		spr.animation = target_anim
		spr.frame = 0
		spr.play(target_anim)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			var player := get_tree().get_first_node_in_group("player")
			if player != null and player.has_method("take_freeze_damage"):
				player.take_freeze_damage(1)
			else:
				on_damage_triggered(1)
		elif event.keycode == KEY_J:
			heal_all()
