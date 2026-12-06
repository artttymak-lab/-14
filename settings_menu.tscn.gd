extends Control

signal closed

var current_lang: String = "ru"

var master_slider: HSlider
var music_slider: HSlider
var sfx_slider: HSlider

var window_mode_opt: OptionButton
var resolution_opt: OptionButton
var vsync_check: CheckBox

var key_buttons: Dictionary = {}
var waiting_action: String = ""

var title_lbl: Label
var tabs: TabContainer
var audio_tab: VBoxContainer
var display_tab: VBoxContainer
var controls_tab: VBoxContainer

var master_lbl: Label
var music_lbl: Label
var sfx_lbl: Label
var mode_lbl: Label
var res_lbl: Label
var keys_hint_lbl: Label
var key_labels: Dictionary = {}

var reset_btn: Button
var save_btn: Button

var texts: Dictionary = {
	"ru": {
		"title": "НАСТРОЙКИ",
		"tab_audio": "Звук",
		"tab_display": "Экран",
		"tab_controls": "Клавиши",
		"master": "Общая громкость (Master)",
		"music": "Музыка (Music)",
		"sfx": "Звуковые эффекты (SFX)",
		"mode": "Режим экрана",
		"mode_0": "Оконный",
		"mode_1": "Без рамки",
		"mode_2": "Полноэкранный",
		"res": "Разрешение / Пропорции",
		"vsync": "Вертикальная синхронизация (VSync)",
		"keys_hint": "Нажми на кнопку клавиши, затем нажми новую клавишу (Esc — отмена).",
		"move_left": "Влево",
		"move_right": "Вправо",
		"move_up": "Вверх",
		"move_down": "Вниз",
		"press_key": "Нажмите клавишу...",
		"reset": "Сбросить",
		"save": "Сохранить и закрыть"
	},
	"en": {
		"title": "SETTINGS",
		"tab_audio": "Audio",
		"tab_display": "Display",
		"tab_controls": "Controls",
		"master": "Master Volume",
		"music": "Music",
		"sfx": "Sound Effects (SFX)",
		"mode": "Window Mode",
		"mode_0": "Windowed",
		"mode_1": "Borderless",
		"mode_2": "Fullscreen",
		"res": "Resolution / Aspect",
		"vsync": "Vertical Sync (VSync)",
		"keys_hint": "Click a key button, then press a new key (Esc to cancel).",
		"move_left": "Move Left",
		"move_right": "Move Right",
		"move_up": "Move Up",
		"move_down": "Move Down",
		"press_key": "Press a key...",
		"reset": "Reset",
		"save": "Save & Close"
	},
	"kk": {
		"title": "БАПТАУЛАР",
		"tab_audio": "Дыбыс",
		"tab_display": "Экран",
		"tab_controls": "Пернелер",
		"master": "Жалпы дыбыс (Master)",
		"music": "Музыка (Music)",
		"sfx": "Дыбыс әсерлері (SFX)",
		"mode": "Экран режимі",
		"mode_0": "Терезелік",
		"mode_1": "Жиексіз",
		"mode_2": "Толық экран",
		"res": "Ажыратымдылық / Пропорция",
		"vsync": "Тік синхрондау (VSync)",
		"keys_hint": "Перне батырмасын басып, жаңа пернені басыңыз (Esc — бас тарту).",
		"move_left": "Солға",
		"move_right": "Оңға",
		"move_up": "Жоғары",
		"move_down": "Төмен",
		"press_key": "Пернені басыңыз...",
		"reset": "Қалпына келтіру",
		"save": "Сақтау және жабу"
	}
}


func _ready() -> void:
	visible = false
	_build_ui()
	_sync_from_manager()
	set_language(TranslationServer.get_locale().left(2))


func set_language(code: String) -> void:
	if texts.has(code):
		current_lang = code
	else:
		current_lang = "ru"

	var t: Dictionary = texts[current_lang]

	if title_lbl != null:
		title_lbl.text = str(t["title"])

	if tabs != null:
		if audio_tab != null:
			tabs.set_tab_title(0, str(t["tab_audio"]))
		if display_tab != null:
			tabs.set_tab_title(1, str(t["tab_display"]))
		if controls_tab != null:
			tabs.set_tab_title(2, str(t["tab_controls"]))

	if master_lbl != null:
		master_lbl.text = str(t["master"])
	if music_lbl != null:
		music_lbl.text = str(t["music"])
	if sfx_lbl != null:
		sfx_lbl.text = str(t["sfx"])

	if mode_lbl != null:
		mode_lbl.text = str(t["mode"])
	if window_mode_opt != null and window_mode_opt.item_count >= 3:
		window_mode_opt.set_item_text(0, str(t["mode_0"]))
		window_mode_opt.set_item_text(1, str(t["mode_1"]))
		window_mode_opt.set_item_text(2, str(t["mode_2"]))
	if res_lbl != null:
		res_lbl.text = str(t["res"])
	if vsync_check != null:
		vsync_check.text = str(t["vsync"])

	if keys_hint_lbl != null:
		keys_hint_lbl.text = str(t["keys_hint"])

	for action_name in key_labels.keys():
		var lbl: Label = key_labels[action_name]
		lbl.text = str(t.get(action_name, action_name))

	_refresh_key_buttons()

	if reset_btn != null:
		reset_btn.text = str(t["reset"])
	if save_btn != null:
		save_btn.text = str(t["save"])


func _build_ui() -> void:
	position = Vector2.ZERO
	scale = Vector2.ONE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.14, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = 0.0
	bg.offset_top = 0.0
	bg.offset_right = 0.0
	bg.offset_bottom = 0.0
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 0.0
	center.offset_top = 0.0
	center.offset_right = 0.0
	center.offset_bottom = 0.0
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 460)
	center.add_child(panel)


	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	pad.add_child(box)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 28)
	box.add_child(title_lbl)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)

	audio_tab = _make_audio_tab()
	display_tab = _make_display_tab()
	controls_tab = _make_controls_tab()

	tabs.add_child(audio_tab)
	tabs.add_child(display_tab)
	tabs.add_child(controls_tab)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 12)
	box.add_child(bottom)

	reset_btn = Button.new()
	reset_btn.pressed.connect(_on_reset_pressed)
	bottom.add_child(reset_btn)

	save_btn = Button.new()
	save_btn.pressed.connect(_on_save_and_close_pressed)
	bottom.add_child(save_btn)


func _make_audio_tab() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Audio"
	v.add_theme_constant_override("separation", 14)

	master_lbl = Label.new()
	master_slider = _add_slider_row(v, master_lbl, SettingsManager.BUS_MASTER)

	music_lbl = Label.new()
	music_slider = _add_slider_row(v, music_lbl, SettingsManager.BUS_MUSIC)

	sfx_lbl = Label.new()
	sfx_slider = _add_slider_row(v, sfx_lbl, SettingsManager.BUS_SFX)

	return v


func _add_slider_row(parent: VBoxContainer, lbl: Label, bus: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	lbl.custom_minimum_size = Vector2(240, 0)
	row.add_child(lbl)

	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(val: float) -> void:
		SettingsManager.set_bus_volume_linear(bus, val)
	)
	row.add_child(s)
	return s


func _make_display_tab() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Display"
	v.add_theme_constant_override("separation", 14)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	v.add_child(row1)

	mode_lbl = Label.new()
	mode_lbl.custom_minimum_size = Vector2(220, 0)
	row1.add_child(mode_lbl)

	window_mode_opt = OptionButton.new()
	window_mode_opt.add_item("0", 0)
	window_mode_opt.add_item("1", 1)
	window_mode_opt.add_item("2", 2)
	window_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_mode_opt.item_selected.connect(_on_window_mode_selected)
	row1.add_child(window_mode_opt)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	v.add_child(row2)

	res_lbl = Label.new()
	res_lbl.custom_minimum_size = Vector2(220, 0)
	row2.add_child(res_lbl)

	resolution_opt = OptionButton.new()
	for i in range(SettingsManager.RESOLUTION_PRESETS.size()):
		resolution_opt.add_item(str(SettingsManager.RESOLUTION_PRESETS[i]["label"]), i)
	resolution_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resolution_opt.item_selected.connect(_on_resolution_selected)
	row2.add_child(resolution_opt)

	vsync_check = CheckBox.new()
	vsync_check.toggled.connect(func(on: bool) -> void:
		SettingsManager.vsync_enabled = on
		SettingsManager.apply_display_settings()
	)
	v.add_child(vsync_check)

	return v


func _make_controls_tab() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = "Controls"
	v.add_theme_constant_override("separation", 10)

	keys_hint_lbl = Label.new()
	keys_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(keys_hint_lbl)

	for action_name in SettingsManager.REBINDABLE_ACTIONS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)
		key_labels[action_name] = lbl

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 0)
		btn.pressed.connect(_on_rebind_pressed.bind(action_name))
		row.add_child(btn)
		key_buttons[action_name] = btn

	return v


func _sync_from_manager() -> void:
	master_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_MASTER)
	music_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_MUSIC)
	sfx_slider.value = SettingsManager.get_bus_volume_linear(SettingsManager.BUS_SFX)

	window_mode_opt.selected = SettingsManager.window_mode
	resolution_opt.selected = SettingsManager.resolution_index
	resolution_opt.disabled = (SettingsManager.window_mode == 2)
	vsync_check.button_pressed = SettingsManager.vsync_enabled

	_refresh_key_buttons()


func _refresh_key_buttons() -> void:
	var press_text: String = str(texts.get(current_lang, texts["ru"])["press_key"])
	for action_name in key_buttons.keys():
		var btn: Button = key_buttons[action_name]
		if waiting_action == action_name:
			btn.text = press_text
		else:
			btn.text = SettingsManager.get_action_key_label(action_name)


func _on_window_mode_selected(idx: int) -> void:
	SettingsManager.window_mode = idx
	resolution_opt.disabled = (idx == 2)
	SettingsManager.apply_display_settings()


func _on_resolution_selected(idx: int) -> void:
	SettingsManager.resolution_index = idx
	SettingsManager.apply_display_settings()


func _on_rebind_pressed(action_name: String) -> void:
	waiting_action = action_name
	_refresh_key_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if waiting_action.is_empty():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var ev := event as InputEventKey
		if ev.keycode != KEY_ESCAPE:
			var code := ev.keycode if ev.keycode != KEY_NONE else ev.physical_keycode
			if code != KEY_NONE:
				SettingsManager.rebind_action_key(waiting_action, code)
		waiting_action = ""
		_refresh_key_buttons()
		get_viewport().set_input_as_handled()


func _on_reset_pressed() -> void:
	waiting_action = ""
	SettingsManager.reset_to_defaults()
	_sync_from_manager()


func _on_save_and_close_pressed() -> void:
	waiting_action = ""
	SettingsManager.save_settings()
	visible = false
	closed.emit()
