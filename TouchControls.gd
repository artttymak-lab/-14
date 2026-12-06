extends CanvasLayer
class_name TouchControls

@export var joystick_radius: float = 90.0
@export var knob_radius: float = 36.0
@export var fire_radius: float = 64.0
@export var button_radius: float = 44.0
@export var dead_zone: float = 0.18
@export var edge_margin: float = 36.0
@export_range(0.1, 1.0) var opacity: float = 0.6
@export_range(0.2, 0.7) var joystick_zone_width: float = 0.45
@export var show_fullscreen_button: bool = true

var move_vector: Vector2 = Vector2.ZERO
var fire_held: bool = false

var _enabled: bool = false
var _fingers: Dictionary = {}
var _joy_finger: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_pos: Vector2 = Vector2.ZERO
var _fire_finger: int = -1
var _use_finger: int = -1
var _fs_finger: int = -1
var _canvas: Control
var _viewport_size: Vector2 = Vector2(1152.0, 648.0)
var _fire_center: Vector2 = Vector2.ZERO
var _use_center: Vector2 = Vector2.ZERO
var _fs_center: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("touch_controls")
	_ensure_interact_action()

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)

	get_viewport().size_changed.connect(_update_layout)
	if has_node("/root/GameProgress") and not GameProgress.touch_mode_changed.is_connected(_on_mode_changed):
		GameProgress.touch_mode_changed.connect(_on_mode_changed)
	_apply_mode()


func is_active() -> bool:
	return _enabled


func any_finger_down() -> bool:
	return not _fingers.is_empty()


func _on_mode_changed(_mode: int) -> void:
	_apply_mode()


func _get_touch_mode() -> int:
	if has_node("/root/GameProgress"):
		return GameProgress.touch_mode
	return 0


func _apply_mode() -> void:
	var mode := _get_touch_mode()
	if mode == 1: # ON
		_set_enabled(true)
	elif mode == 2: # OFF
		_set_enabled(false)
	else: # AUTO
		_set_enabled(_looks_like_touch_device())


func _looks_like_touch_device() -> bool:
	return OS.has_feature("mobile") \
		or OS.has_feature("web_android") \
		or OS.has_feature("web_ios") \
		or DisplayServer.is_touchscreen_available()


func _set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		_release_all()
	_update_layout()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if OS.is_debug_build() and key.keycode == KEY_F8:
			_set_enabled(not _enabled)
		elif _enabled and _get_touch_mode() == 0 and _is_gameplay_key(key.keycode):
			_set_enabled(false)
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if get_tree().paused:
				return
			if not _enabled:
				if _get_touch_mode() != 0:
					return
				_set_enabled(true)
			_on_press(touch.index, touch.position)
		else:
			_fingers.erase(touch.index)
			_on_release(touch.index)
	elif event is InputEventScreenDrag and _enabled:
		var drag := event as InputEventScreenDrag
		_on_drag(drag.index, drag.position)


func _is_gameplay_key(code: Key) -> bool:
	return code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_E]


func _on_press(index: int, pos: Vector2) -> void:
	_fingers[index] = pos
	if _fire_finger == -1 and pos.distance_to(_fire_center) <= fire_radius + 18.0:
		_fire_finger = index
		fire_held = true
		get_viewport().set_input_as_handled()
	elif _use_finger == -1 and pos.distance_to(_use_center) <= button_radius + 14.0:
		_use_finger = index
		_send_interact(true)
		get_viewport().set_input_as_handled()
	elif show_fullscreen_button and _fs_finger == -1 and pos.distance_to(_fs_center) <= 36.0:
		_fs_finger = index
		get_viewport().set_input_as_handled()
	elif _joy_finger == -1 and pos.x <= _viewport_size.x * joystick_zone_width and pos.y > _viewport_size.y * 0.2:
		_joy_finger = index
		_joy_origin = pos
		_joy_pos = pos
		move_vector = Vector2.ZERO
		get_viewport().set_input_as_handled()
	_canvas.queue_redraw()


func _on_drag(index: int, pos: Vector2) -> void:
	if _fingers.has(index):
		_fingers[index] = pos
	if index != _joy_finger:
		return

	var d := pos - _joy_origin
	if d.length() > joystick_radius:
		_joy_origin = pos - d.normalized() * joystick_radius
		d = pos - _joy_origin
	_joy_pos = pos

	var strength := d.length() / joystick_radius
	if strength < dead_zone:
		move_vector = Vector2.ZERO
	else:
		move_vector = d.normalized() * ((strength - dead_zone) / (1.0 - dead_zone))
	_canvas.queue_redraw()


func _on_release(index: int) -> void:
	if index == _joy_finger:
		_joy_finger = -1
		move_vector = Vector2.ZERO
	if index == _fire_finger:
		_fire_finger = -1
		fire_held = false
	if index == _use_finger:
		_use_finger = -1
		_send_interact(false)
	if index == _fs_finger:
		_fs_finger = -1
		_toggle_fullscreen()
	_canvas.queue_redraw()


func _release_all() -> void:
	if _use_finger != -1:
		_send_interact(false)
	_fingers.clear()
	_joy_finger = -1
	_fire_finger = -1
	_use_finger = -1
	_fs_finger = -1
	move_vector = Vector2.ZERO
	fire_held = false
	if _canvas != null:
		_canvas.queue_redraw()


func _process(_delta: float) -> void:
	if get_tree().paused:
		if not _fingers.is_empty():
			_release_all()
		_canvas.visible = false
	else:
		_canvas.visible = _enabled


func _ensure_interact_action() -> void:
	if InputMap.has_action("interact"):
		return
	InputMap.add_action("interact")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	InputMap.action_add_event("interact", ev)


func _action_uses_key(action: StringName, code: Key) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			if k.keycode == code or k.physical_keycode == code:
				return true
	return false


func _send_interact(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = pressed
	Input.parse_input_event(key)
	if InputMap.has_action("interact") and not _action_uses_key("interact", KEY_E):
		if pressed:
			Input.action_press("interact")
		else:
			Input.action_release("interact")


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _update_layout() -> void:
	_viewport_size = get_viewport().get_visible_rect().size
	_fire_center = _viewport_size - Vector2(edge_margin + fire_radius, edge_margin + fire_radius)
	_use_center = _fire_center + Vector2(-(fire_radius + button_radius + 22.0), fire_radius * 0.15)
	_fs_center = Vector2(_viewport_size.x - 48.0, 48.0)
	if _canvas != null:
		_canvas.visible = _enabled
		_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	if not _enabled:
		return
	var a := opacity
	var font := ThemeDB.fallback_font

	var base_c: Vector2
	var knob_c: Vector2
	if _joy_finger != -1:
		base_c = _joy_origin
		knob_c = _joy_origin + (_joy_pos - _joy_origin).limit_length(joystick_radius)
	else:
		base_c = Vector2(
			edge_margin + joystick_radius + 20.0,
			_viewport_size.y - edge_margin - joystick_radius - 10.0
		)
		knob_c = base_c
	_canvas.draw_circle(base_c, joystick_radius, Color(0.08, 0.12, 0.22, a * 0.5))
	_canvas.draw_arc(base_c, joystick_radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, a), 3.0, true)
	_canvas.draw_circle(knob_c, knob_radius, Color(1.0, 1.0, 1.0, a * 0.85))

	var fire_alpha := 0.9 if _fire_finger != -1 else 0.55
	_canvas.draw_circle(_fire_center, fire_radius, Color(0.2, 0.45, 0.9, a * fire_alpha))
	_canvas.draw_arc(_fire_center, fire_radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, a), 3.0, true)
	for i in range(3):
		var dir := Vector2.from_angle(PI / 3.0 * float(i)) * fire_radius * 0.5
		_canvas.draw_line(_fire_center - dir, _fire_center + dir, Color(1.0, 1.0, 1.0, a + 0.2), 4.0, true)

	var use_alpha := 0.9 if _use_finger != -1 else 0.55
	_canvas.draw_circle(_use_center, button_radius, Color(0.9, 0.7, 0.2, a * use_alpha))
	_canvas.draw_arc(_use_center, button_radius, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, a), 3.0, true)
	_canvas.draw_string(
		font,
		Vector2(_use_center.x - button_radius, _use_center.y + 12.0),
		"E", HORIZONTAL_ALIGNMENT_CENTER, button_radius * 2.0, 34, Color(1.0, 1.0, 1.0, a + 0.3)
	)

	if show_fullscreen_button:
		_canvas.draw_circle(_fs_center, 30.0, Color(0.08, 0.12, 0.22, a * 0.5))
		var c := _fs_center
		var s := 11.0
		var l := 7.0
		var col := Color(1.0, 1.0, 1.0, a + 0.2)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := c + Vector2(s * sx, s * sy)
				_canvas.draw_line(corner, corner - Vector2(l * sx, 0.0), col, 3.0)
				_canvas.draw_line(corner, corner - Vector2(0.0, l * sy), col, 3.0)
