extends CanvasLayer
class_name DebugCheatMenu

@export var cheat_code: String = "1999"
@export var snowball_grant_amount: int = 99

var _level: Node = null
var _unlocked: bool = false
var _panel: PanelContainer
var _code_input: LineEdit
var _status_label: Label
var _actions_box: VBoxContainer


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level = get_parent()
	_build_ui()
	_set_menu_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F2 or event.keycode == KEY_QUOTELEFT:
			_set_menu_open(not _panel.visible)
			get_viewport().set_input_as_handled()


func _set_menu_open(open: bool) -> void:
	if _panel == null:
		return
	_panel.visible = open
	if open:
		_actions_box.visible = _unlocked
		_code_input.visible = not _unlocked
		if not _unlocked:
			_code_input.text = ""
			_code_input.grab_focus()
			_status_label.text = "Введите код доступа"
		else:
			_status_label.text = "Доступ открыт"


func _on_code_submitted(text: String) -> void:
	if text.strip_edges() == cheat_code:
		_unlocked = true
		_code_input.visible = false
		_actions_box.visible = true
		_status_label.text = "Код принят! Выберите действие:"
	else:
		_status_label.text = "Неверный код"


func _on_give_keys_pressed() -> void:
	if _level == null:
		return
	var req := 7
	if "total_keys_required" in _level:
		req = int(_level.get("total_keys_required"))
	if "_collected_keys" in _level:
		_level.set("_collected_keys", req)
	if has_node("/root/GameProgress"):
		var gp := get_node("/root/GameProgress")
		if "keys_collected" in gp:
			gp.set("keys_collected", req)
	if _level.has_signal("all_keys_collected"):
		_level.emit_signal("all_keys_collected")
	if _level.has_method("_refresh_resource_counters"):
		_level.call("_refresh_resource_counters")
	_status_label.text = "Все ключи выданы (%d)!" % req


func _on_give_snowballs_pressed() -> void:
	var applied := false
	if _level != null:
		var player := _level.get("player") as Node
		if player != null:
			if "snowballs_count" in player:
				player.set("snowballs_count", snowball_grant_amount)
				if player.has_method("_update_snow_hud"):
					player.call("_update_snow_hud")
				applied = true
			elif player.has_method("add_snowballs"):
				player.call("add_snowballs", snowball_grant_amount)
				applied = true
		if _level.has_method("_refresh_resource_counters"):
			_level.call("_refresh_resource_counters")
	_status_label.text = "Выдано %d снежков!" % snowball_grant_amount if applied else "Игрок не найден"


func _on_tp_to_boss_pressed() -> void:
	_set_menu_open(false)
	if _level == null:
		return
	if _level.has_method("_enter_boss_house_room"):
		_level.call("_enter_boss_house_room")
	_status_label.text = "Телепорт к боссу!"


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -180.0
	_panel.offset_right = 180.0
	_panel.offset_top = -140.0
	_panel.offset_bottom = 140.0
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "DEBUG MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_label)

	_code_input = LineEdit.new()
	_code_input.placeholder_text = "Код..."
	_code_input.secret = true
	_code_input.text_submitted.connect(_on_code_submitted)
	vbox.add_child(_code_input)

	_actions_box = VBoxContainer.new()
	_actions_box.visible = false
	_actions_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_actions_box)

	var btn_keys := Button.new()
	btn_keys.text = "Все ключи"
	btn_keys.pressed.connect(_on_give_keys_pressed)
	_actions_box.add_child(btn_keys)

	var btn_snow := Button.new()
	btn_snow.text = "99 снежков"
	btn_snow.pressed.connect(_on_give_snowballs_pressed)
	_actions_box.add_child(btn_snow)

	var btn_boss := Button.new()
	btn_boss.text = "К боссу"
	btn_boss.pressed.connect(_on_tp_to_boss_pressed)
	_actions_box.add_child(btn_boss)

	var btn_close := Button.new()
	btn_close.text = "Закрыть (F2)"
	btn_close.pressed.connect(func() -> void: _set_menu_open(false))
	vbox.add_child(btn_close)
