extends CanvasLayer
class_name BossHud

@export var main_menu_path: String = "res://main_menu.tscn"

var _boss_panel: PanelContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss_fill: StyleBoxFlat
var _banner: Label
var _banner_tween: Tween
var _victory: Control
var _victory_score: Label
var _boss: MouseKing = null


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_top()
	_build_banner()
	_build_victory()


func bind_boss(boss: MouseKing) -> void:
	_boss = boss
	_boss_name.text = Loc.t("boss_name")
	_boss_panel.visible = true
	if not boss.hp_changed.is_connected(_on_boss_hp):
		boss.hp_changed.connect(_on_boss_hp)
	if not boss.phase_changed.is_connected(_on_boss_phase):
		boss.phase_changed.connect(_on_boss_phase)
	if not boss.defeated.is_connected(_on_boss_defeated):
		boss.defeated.connect(_on_boss_defeated)
	_on_boss_hp(boss.hp, boss.max_hp)


func show_banner(text: String, duration: float = 2.5) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.modulate.a = 0.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


func show_victory() -> void:
	if has_node("/root/GameProgress"):
		GameProgress.commit_run()
	var sc := GameProgress.score if has_node("/root/GameProgress") else 0
	var hi := GameProgress.best_score if has_node("/root/GameProgress") else 0
	_victory_score.text = "%s: %d    %s: %d" % [Loc.t("score"), sc, Loc.t("best"), hi]
	_victory.visible = true
	get_tree().paused = true


func _on_boss_hp(current: int, maximum: int) -> void:
	_boss_bar.max_value = maximum
	var tw := create_tween()
	tw.tween_property(_boss_bar, "value", float(current), 0.2)


func _on_boss_phase(phase: int) -> void:
	match phase:
		1:
			_boss_fill.bg_color = Color(0.85, 0.2, 0.2)
		2:
			_boss_fill.bg_color = Color(0.95, 0.5, 0.15)
			show_banner(Loc.t("phase2"))
		3:
			_boss_fill.bg_color = Color(0.75, 0.1, 0.45)
			show_banner(Loc.t("phase3"))


func _on_boss_defeated(_boss_ref: MouseKing) -> void:
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(_boss_panel):
		_boss_panel.visible = false


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().paused = false
	if ResourceLoader.exists(main_menu_path):
		get_tree().change_scene_to_file(main_menu_path)
	else:
		get_tree().reload_current_scene()


func _build_top() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	add_child(margin)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)

	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.custom_minimum_size = Vector2(460.0, 0.0)
	_boss_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_boss_panel)

	var inner := VBoxContainer.new()
	_boss_panel.add_child(inner)

	_boss_name = Label.new()
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.add_theme_font_size_override("font_size", 20)
	inner.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0.0, 22.0)
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 1.0
	_boss_bar.value = 1.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.14, 0.9)
	_boss_fill = StyleBoxFlat.new()
	_boss_fill.bg_color = Color(0.85, 0.2, 0.2)
	_boss_bar.add_theme_stylebox_override("background", bg)
	_boss_bar.add_theme_stylebox_override("fill", _boss_fill)
	inner.add_child(_boss_bar)


func _build_banner() -> void:
	_banner = Label.new()
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_theme_font_size_override("font_size", 38)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.anchor_left = 0.05
	_banner.anchor_right = 0.95
	_banner.anchor_top = 0.3
	_banner.anchor_bottom = 0.3
	_banner.offset_top = -60.0
	_banner.offset_bottom = 60.0
	add_child(_banner)


func _build_victory() -> void:
	_victory = ColorRect.new()
	(_victory as ColorRect).color = Color(0.0, 0.0, 0.05, 0.7)
	_victory.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory.visible = false
	add_child(_victory)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	var title := Label.new()
	title.text = Loc.t("victory")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	box.add_child(title)

	var sub := Label.new()
	sub.text = Loc.t("victory_sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	box.add_child(sub)

	_victory_score = Label.new()
	_victory_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_score.add_theme_font_size_override("font_size", 28)
	box.add_child(_victory_score)

	var restart := _make_button(Loc.t("restart"))
	restart.pressed.connect(_on_restart_pressed)
	box.add_child(restart)

	var menu := _make_button(Loc.t("to_menu"))
	menu.pressed.connect(_on_menu_pressed)
	box.add_child(menu)


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300.0, 68.0)
	b.add_theme_font_size_override("font_size", 26)
	return b
