extends Control

@export var game_scene: PackedScene
@export var fallback_scene_path: String = "res://level.tscn"
@export var fade_on_transition: bool = true
@export var fade_duration: float = 0.25

@export var settings_panel: Control
@export var play_button: Button
@export var settings_button: Button
@export var lang_button: Button

var lang_index: int = 0
var changing_scene: bool = false

var best_label: Label
var tag_label: Label
var _egg_buffer: String = ""

var langs: Array[Dictionary] = [
	{
		"locale": "ru",
		"lang_label": "Язык: Русский",
		"play": "Играть",
		"settings": "Настройки",
		"best": "Рекорд: %d",
		"tag": "Сделано с любовью к Караганде",
		"egg": "09 — код Карагандинской области на автономерах"
	},
	{
		"locale": "en",
		"lang_label": "Language: English",
		"play": "Play",
		"settings": "Settings",
		"best": "Best score: %d",
		"tag": "Made with love for Karaganda",
		"egg": "09 is the licence-plate code of Karaganda Region"
	},
	{
		"locale": "kk",
		"lang_label": "Тіл: Қазақша",
		"play": "Ойнау",
		"settings": "Баптаулар",
		"best": "Үздік нәтиже: %d",
		"tag": "Қарағандыға деген сүйіспеншілікпен жасалған",
		"egg": "09 — Қарағанды облысының көлік нөмірінің коды"
	}
]


func _ready() -> void:
	_find_buttons()

	if settings_panel == null:
		settings_panel = get_node_or_null("SettingsMenu") as Control
	if settings_panel == null:
		settings_panel = _find_settings_panel(self)

	if settings_panel != null:
		settings_panel.visible = false
		if settings_panel.has_signal("closed") and not settings_panel.closed.is_connected(_on_settings_closed):
			settings_panel.closed.connect(_on_settings_closed)

	if play_button != null and not play_button.pressed.is_connected(_on_play_pressed):
		play_button.pressed.connect(_on_play_pressed)
	if settings_button != null and not settings_button.pressed.is_connected(_on_settings_pressed):
		settings_button.pressed.connect(_on_settings_pressed)
	if lang_button != null and not lang_button.pressed.is_connected(_on_lang_pressed):
		lang_button.pressed.connect(_on_lang_pressed)

	if has_node("/root/SoundManager"):
		if SoundManager.has_method("connect_buttons"):
			SoundManager.connect_buttons(self)
		if SoundManager.has_method("play_music"):
			SoundManager.play_music("menu_music")

	_build_info_labels()
	_apply_lang(lang_index)


func _build_info_labels() -> void:
	best_label = _make_info_label(22, -96.0, -60.0)
	tag_label = _make_info_label(16, -52.0, -16.0)
	tag_label.modulate = Color(1.0, 1.0, 1.0, 0.75)


func _make_info_label(font_size: int, top: float, bottom: float) -> Label:
	var lbl := Label.new()
	lbl.anchor_left = 0.0
	lbl.anchor_right = 1.0
	lbl.anchor_top = 1.0
	lbl.anchor_bottom = 1.0
	lbl.offset_left = 16.0
	lbl.offset_right = -16.0
	lbl.offset_top = top
	lbl.offset_bottom = bottom
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)
	return lbl


func _refresh_info_labels() -> void:
	var data: Dictionary = langs[lang_index]
	var best_val := GameProgress.best_score if has_node("/root/GameProgress") else 0
	if best_label != null:
		best_label.text = str(data.get("best", "Best: %d")) % best_val
	if tag_label != null:
		tag_label.text = str(data.get("tag", ""))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ev := event as InputEventKey
	if not ev.pressed or ev.echo:
		return

	var ch := ""
	if ev.keycode >= KEY_0 and ev.keycode <= KEY_9:
		ch = str(ev.keycode - KEY_0)
	elif ev.keycode >= KEY_KP_0 and ev.keycode <= KEY_KP_9:
		ch = str(ev.keycode - KEY_KP_0)
	else:
		_egg_buffer = ""
		return

	_egg_buffer = (_egg_buffer + ch).right(2)
	if _egg_buffer == "09":
		_egg_buffer = ""
		_show_egg()


func _show_egg() -> void:
	if tag_label == null:
		return
	tag_label.text = str(langs[lang_index].get("egg", ""))
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_callback(_refresh_info_labels)


func _find_settings_panel(root: Node) -> Control:
	for child in root.get_children():
		if child is Control and child != self and child.has_method("set_language"):
			return child as Control
		var found := _find_settings_panel(child)
		if found != null:
			return found
	return null


func _find_buttons() -> void:
	var path := "MarginContainer/CenterContainer/VBoxContainer/"
	if play_button == null and has_node(path + "Button"):
		play_button = get_node(path + "Button") as Button
	if settings_button == null and has_node(path + "SettingsButton"):
		settings_button = get_node(path + "SettingsButton") as Button
	if lang_button == null and has_node(path + "LangButton"):
		lang_button = get_node(path + "LangButton") as Button


func _on_play_pressed() -> void:
	if changing_scene:
		return
	changing_scene = true
	if play_button != null:
		play_button.disabled = true

	if fade_on_transition and fade_duration > 0.0:
		var fade := ColorRect.new()
		fade.color = Color(0.0, 0.0, 0.0, 0.0)
		fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(fade)

		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, fade_duration)
		await tw.finished
		await get_tree().process_frame

	if game_scene != null:
		var err := get_tree().change_scene_to_packed(game_scene)
		if err != OK:
			_fail_scene("Ошибка загрузки game_scene: %s" % err)
		return

	if not fallback_scene_path.is_empty() and ResourceLoader.exists(fallback_scene_path):
		var err := get_tree().change_scene_to_file(fallback_scene_path)
		if err != OK:
			_fail_scene("Ошибка загрузки %s: %s" % [fallback_scene_path, err])
		return

	_fail_scene("Не задана сцена игры: %s" % fallback_scene_path)


func _fail_scene(msg: String) -> void:
	changing_scene = false
	if play_button != null:
		play_button.disabled = false
	push_warning(msg)


func _on_settings_pressed() -> void:
	if settings_panel == null:
		return
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		var code: String = str(langs[lang_index].get("locale", "ru"))
		if settings_panel.has_method("set_language"):
			settings_panel.set_language(code)


func _on_settings_closed() -> void:
	if settings_panel != null:
		settings_panel.visible = false


func _on_lang_pressed() -> void:
	if langs.is_empty():
		return
	lang_index = (lang_index + 1) % langs.size()
	_apply_lang(lang_index)


func _apply_lang(idx: int) -> void:
	var data: Dictionary = langs[idx]
	var code: String = str(data.get("locale", "ru"))
	TranslationServer.set_locale(code)

	if has_node("/root/GameProgress"):
		GameProgress.set_language(code)

	if play_button != null:
		play_button.text = str(data.get("play", "Play"))
	if settings_button != null:
		settings_button.text = str(data.get("settings", "Settings"))
	if lang_button != null:
		lang_button.text = str(data.get("lang_label", "Language"))

	if settings_panel != null and settings_panel.has_method("set_language"):
		settings_panel.set_language(code)

	_refresh_info_labels()
