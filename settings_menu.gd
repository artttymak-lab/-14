extends Control
class_name SettingsMenu

signal closed

var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider

var _window_mode_option: OptionButton
var _resolution_option: OptionButton
var _vsync_check: CheckBox

var _key_buttons: Dictionary = {}
var _waiting_action: String = ""


func _ready() -> void:
	_build_ui()
	_sync_ui_from_manager()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.14, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 480)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 16)
	margin.add_child(root_vbox)

	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	root_vbox.add_child(title)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(tabs)

	tabs.add_child(_create_audio_tab())
	tabs.add_child(_create_display_tab())
	tabs.add_child(_create_controls_tab())

	var bottom_bar := HBoxContainer.new()
	bottom_bar.alignment = BoxContainer.ALIGNMENT_END
	bottom_bar.add_theme_constant_override("separation", 12)
	root_vbox.add_child(bottom_bar)

	var reset_btn := Button.new()
	reset_btn.text = "Сбросить"
	reset_btn.pressed.connect(_on_reset_pressed)
	bottom_bar.add_child(reset_btn)

	var save_btn := Button.new()
	save_btn.text = "Сохранить и закрыть"
	save_btn.pressed.connect(_on_save_and_close_pressed)
	bottom_bar.add_child(save_btn)


func _create_audio_tab() -> Control:
	var vbox := VBoxContainer.new()
	vbox.name = "Звук"
	vbox.add_theme_constant_override("separation", 14)

	_master_slider = _add_volume_row(vbox, "Общая громкость (Master)", SettingsManager.BUS_MASTER)
	_music_slider = _add_volume_row(vbox, "Музыка (Music)", SettingsManager.BUS_MUSIC)
	_sfx_slider = _add_volume_row(vbox, "Звуковые эффекты (SFX)", SettingsManager.BUS_SFX)

	return vbox


func _add_volume_row(parent: VBoxContainer, label_text: String, bus_name: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(240, 0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(val: float) -> void:
		SettingsManager.set_bus_volume_linear(bus_name, val)
	)
	row.add_child(slider)

	return slider


func _create_display_tab() -> Control:
	var vbox := VBoxContainer.new()
	vbox.name = "Экран"
	vbox.add_theme_constant_override("separation", 14)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	vbox.add_child(mode_row)

	var mode_lbl := Label.new()
	mode_lbl.text = "Режим экрана"
	mode_lbl.custom_minimum_size = Vector2(220, 0)
	mode_row.add_child(mode_lbl)

	_window_mode_option = OptionButton.new()
	_window_mode_option.add_item("Оконный", 0)
	_window_mode_option.add_item("Без рамки", 1)
	_window_mode_option.add_item("Полноэкранный", 2)
	_window_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_window_mode_option.item_selected.connect(_on_window_mode_selected)
	mode_row.add_child(_window_mode_option)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	vbox.add_child(res_row)

	var res_lbl := Label.new()
	res_lbl.text = "Разрешение / Пропорции"
	res_lbl.custom_minimum_size = Vector2(220, 0)
	res_row.add_child(res_lbl)

	_resolution_option = OptionButton.new()
	for i in range(SettingsManager.RESOLUTION_PRESETS.size()):
		_resolution_option.add_item(str(SettingsManager.RESOLUTION_PRESETS[i]["label"]), i)
	_resolution_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resolution_option.item_selected.connect(_on_resolution_selected)
	res_row.add_child(_resolution_option)

	_vsync_check = CheckBox.new()
	_vsync_check.text = "Вертикальная синхронизация (VSync)"
	_vsync_check.toggled.connect(func(toggled: bool) -> void:
		SettingsManager.vsync_enabled = toggled
		SettingsManager.apply_display_settings()
	)
	vbox.add_child(_vsync_check)

	return vbox


func _create_controls_tab() -> Control:
	var vbox := VBoxContainer.new()
	vbox.name = "Клавиши"
	vbox.add_theme_constant_override("separation", 10)

	var hint := Label.new()
	hint.text = "Нажми на кнопку клавиши, затем нажми новую клавишу на клавиатуре (Esc — отмена)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(hint)

	var action_titles := {
		"move_left": "Влево",
		"move_right": "Вправо",
		"move_up": "Вверх",
		"move_down": "Вниз"
	}

	for action_name in SettingsManager.REBINDABLE_ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = str(action_titles.get(action_name, action_name))
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 0)
		btn.pressed.connect(_on_rebind_button_pressed.bind(action_name))
		row.add_child(btn)
		_key_buttons[action_name] = btn

	return vbox


func _sync_ui_from_manager() -> void:
	_master_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_MASTER)
	_music_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_MUSIC)
	_sfx_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_SFX)

	_window_mode_option.selected = SettingsManager.window_mode
	_resolution_option.selected = SettingsManager.resolution_index
	_resolution_option.disabled = (SettingsManager.window_mode == 2)
	_vsync_check.button_pressed = SettingsManager.vsync_enabled

	_refresh_key_labels()


func _refresh_key_labels() -> void:
	for action_name in _key_buttons.keys():
		var btn: Button = _key_buttons[action_name]
		if _waiting_action == action_name:
			btn.text = "Нажмите клавишу..."
		else:
			btn.text = SettingsManager.get_action_key_label(action_name)


func _on_window_mode_selected(index: int) -> void:
	SettingsManager.window_mode = index
	_resolution_option.disabled = (index == 2)
	SettingsManager.apply_display_settings()


func _on_resolution_selected(index: int) -> void:
	SettingsManager.resolution_index = index
	SettingsManager.apply_display_settings()


func _on_rebind_button_pressed(action_name: String) -> void:
	_waiting_action = action_name
	_refresh_key_labels()


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_action.is_empty():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode != KEY_ESCAPE:
			var code := key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
			if code != KEY_NONE:
				SettingsManager.rebind_action_key(_waiting_action, code)
		_waiting_action = ""
		_refresh_key_labels()
		get_viewport().set_input_as_handled()


func _on_reset_pressed() -> void:
	_waiting_action = ""
	SettingsManager.reset_to_defaults()
	_sync_ui_from_manager()


func _on_save_and_close_pressed() -> void:
	_waiting_action = ""
	SettingsManager.save_settings()
	visible = false
	closed.emit()
