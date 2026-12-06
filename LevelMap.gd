extends Node2D

signal all_keys_collected
signal tutorial_finished

const MouseKingScene: PackedScene = preload("res://mouse_king.tscn")
const MouseKingScript := preload("res://MouseKing.gd")
const WinterThemesScript := preload("res://WinterThemes.gd")
const EnemyMouseScene := preload("res://Enemy_mouse.tscn")
const SnowPickupScene := preload("res://SnowPickup.tscn")
const KeyChestScene := preload("res://KeyChest.tscn")
const DEFAULT_SNOW_TEX := preload("res://Sprite-0001.png")

@export var room_size: Vector2 = Vector2(1152, 648)
@export var transition_duration: float = 0.25
@export var spawn_margin: float = 72.0
@export var rooms_container_path: NodePath = NodePath("Rooms")
@export var start_room_coords: Vector2i = Vector2i(0, 0)
@export var no_enemies_in_start_room: bool = true

@export_group("Pause & Main Menu")
@export var allow_pause: bool = true
@export var main_menu_scene_path: String = "res://main_menu.tscn"
@export var fallback_menu_paths: PackedStringArray = [
	"res://main_menu.tscn",
	"res://MainMenu.tscn",
	"res://scenes/main_menu.tscn",
	"res://Scenes/MainMenu.tscn",
]

@export_group("Tutorial Intro")
@export var show_tutorial_on_start: bool = true
@export var tutorial_title: String = "КАК ИГРАТЬ"
@export var tutorial_steps: PackedStringArray = [
	"1. Двигайся по заснеженным комнатам и собирай снежки на земле.",
	"2. Бросай снежки во вражеских мышей — зачищай комнаты и открывай сундуки с ключами.",
	"3. Грейтесь у костра, чтобы согреться и восстановить силы в холодных комнатах.",
	"4. Собери все ключи (7 шт.) и найди нужный домик, чтобы открыть вход и сразиться с боссом.",
	"5. Если подошёл не к тому домику — ищи следующий, пока не попадёшь в нужный.",
]

@export_group("Boss Room & House Doors")
@export var boss_room_coords: Vector2i = Vector2i(99, 99)
@export var boss_room_scene: PackedScene
@export var house_door_room_coords: Vector2i = Vector2i(0, 0)
@export var apply_house_doors_to_all_rooms: bool = true
@export var required_keys_for_house: int = 7
@export var sync_keys_requirement_with_total: bool = true
@export var randomize_target_house_door: bool = true
@export var house_doors_local_rects: Array[Rect2] = [
	Rect2(110.0, 115.0, 128.0, 86.0),
	Rect2(320.0, 115.0, 128.0, 86.0),
	Rect2(705.0, 115.0, 128.0, 86.0),
]
@export var target_house_door_index: int = 1
@export var boss_monologue_text: String = "ТЫ МЕНЯ НЕ ОДОЛЕЕШЬ,ЩЕЛКУНЧИК!"
@export var boss_monologue_duration: float = 2.6
@export var boss_hp: int = 18

@export_group("Enemies & Chests")
@export var spawn_room_encounters: bool = true
@export var enemies_per_room: int = 10
@export var default_mouse_hp: int = 2
@export var respawn_on_room_reenter: bool = true
@export var enemy_spawn_margin: float = 68.0
@export var spawn_key_chests: bool = true
@export var total_keys_required: int = 7
@export var randomize_chests_on_respawn: bool = true
@export var chest_rooms: Array[Vector2i] = [
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(0, 1),
	Vector2i(-2, 0),
	Vector2i(2, 0),
	Vector2i(0, -2),
]

@export_group("Snowball Pickups")
@export var spawn_snow_pickups: bool = true
@export var snow_spawn_interval: float = 1.0
@export var snow_burst_on_enter: int = 3
@export var unlimited_snow_in_current_room: bool = true
@export var max_active_snow_per_room: int = 12

@export_group("Winter Design & Map")
@export var apply_winter_themes: bool = true
@export_range(0.1, 1.5, 0.05) var room_brightness: float = 0.55
@export var auto_build_missing_rooms: bool = true
@export var auto_build_walls_and_exits: bool = true
@export var remove_legacy_scene_walls: bool = true

@export var grid_coords: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(-1, 0),
	Vector2i(-2, 0),
	Vector2i(-2, -1),
	Vector2i(-2, 1),
	Vector2i(1, 0),
	Vector2i(2, 0),
	Vector2i(2, -1),
	Vector2i(2, 1),
	Vector2i(0, -1),
	Vector2i(0, -2),
	Vector2i(-1, -1),
	Vector2i(1, -1),
	Vector2i(0, 1),
	Vector2i(0, 2),
	Vector2i(-1, 1),
	Vector2i(1, 1),
]

@onready var player: CharacterBody2D = _find_player()
@onready var camera: Camera2D = _find_camera()

var current_room: Vector2i = Vector2i.ZERO
var is_transitioning: bool = false
var is_tutorial_active: bool = false
var is_paused: bool = false
var _tween: Tween

var _room_enemies: Dictionary = {}
var _room_chests: Dictionary = {}
var _room_cleared: Dictionary = {}
var _active_chest_rooms: Array[Vector2i] = []
var _dead_enemies: Dictionary = {}
var _saved_enemy_process_modes: Dictionary = {}
var _snow_spawn_timer: float = 0.0
var _collected_keys: int = 0

var _hud_layer: CanvasLayer
var _score_label: Label
var _flavor_label: Label
var _top_left_pause_btn: Button
var _snow_count_label: Label
var _keys_count_label: Label
var _prompt_label: Label
var _monologue_panel: PanelContainer
var _monologue_label: Label
var _tutorial_panel: PanelContainer
var _tutorial_body_label: Label
var _tutorial_step_index: int = 0
var _pause_panel: PanelContainer
var _settings_panel: PanelContainer
var _pause_status_label: Label
var _victory_panel: PanelContainer
var _defeat_panel: PanelContainer
var _defeat_triggered: bool = false
var _door_cooldown: float = 0.0
var _active_door_room: Vector2i = Vector2i(999999, 999999)
var _active_door_idx: int = -1
var _room_door_zones: Dictionary = {}
var _room_target_door_idx: Dictionary = {}
var _boss_fight_active: bool = false
var _boss_intro_playing: bool = false
var _boss_enemy: Node2D = null
var _rescued_slot: Node2D = null
var _return_room_coords: Vector2i = Vector2i.ZERO
var _return_player_pos: Vector2 = Vector2.ZERO
var _has_saved_return: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	randomize()
	current_room = start_room_coords
	_sync_keys_and_roll_target_door()

	if boss_room_scene == null and ResourceLoader.exists("res://house_visual.tscn"):
		boss_room_scene = load("res://house_visual.tscn")

	if has_node("/root/GameProgress"):
		GameProgress.set_language(TranslationServer.get_locale().left(2))
		GameProgress.reset_run()
		if not GameProgress.score_changed.is_connected(_on_score_changed):
			GameProgress.score_changed.connect(_on_score_changed)
		if not GameProgress.room_flavor_changed.is_connected(_on_room_flavor_changed):
			GameProgress.room_flavor_changed.connect(_on_room_flavor_changed)

	_setup_hud()
	_hide_legacy_snow_hud(get_tree().root)
	_setup_tutorial_ui()
	_setup_pause_ui()

	if has_node("/root/SoundManager") and SoundManager.has_method("play_music"):
		SoundManager.play_music("game_music")

	if player != null and not player.is_in_group("player"):
		player.add_to_group("player")

	if remove_legacy_scene_walls:
		var legacy_walls := get_node_or_null("RoomWalls")
		if legacy_walls != null:
			legacy_walls.queue_free()

	if auto_build_missing_rooms:
		_ensure_rooms_exist()

	_apply_custom_room_scenes()
	_hide_all_room_color_rects()

	if apply_winter_themes:
		_apply_winter_themes()

	if auto_build_walls_and_exits:
		_build_map_boundaries_and_exits()

	_setup_house_doors()

	if spawn_room_encounters:
		_setup_all_room_encounters()

	if spawn_snow_pickups:
		_spawn_snow_burst(current_room, max(2, snow_burst_on_enter))

	var start_center: Vector2 = _get_room_center(current_room)
	if camera != null:
		camera.enabled = true
		camera.position_smoothing_enabled = false
		camera.global_position = start_center

	if player != null:
		player.velocity = Vector2.ZERO
		player.global_position = start_center

	_update_room_aggro(current_room)
	_refresh_resource_counters()
	if has_node("/root/GameProgress"):
		_on_score_changed(GameProgress.score, GameProgress.best_score)

	if show_tutorial_on_start:
		start_tutorial_intro()

	var debug_menu := DebugCheatMenu.new()
	debug_menu.name = "DebugCheatMenu"
	add_child(debug_menu)


func _collect_enemy_nodes_recursive(node: Node, out_nodes: Array[Node]) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is EnemyMouse or node.name.to_lower().contains("mouse") or node.is_in_group("enemies") or node.is_in_group("enemy"):
		out_nodes.append(node)
	for child in node.get_children():
		_collect_enemy_nodes_recursive(child, out_nodes)


func _set_node_and_children_process_mode_paused(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var id := root.get_instance_id()
	if not _saved_enemy_process_modes.has(id):
		_saved_enemy_process_modes[id] = root.process_mode
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	for child in root.get_children():
		_set_node_and_children_process_mode_paused(child)


func _restore_node_and_children_process_mode(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var id := root.get_instance_id()
	if _saved_enemy_process_modes.has(id):
		root.process_mode = _saved_enemy_process_modes[id] as Node.ProcessMode
	for child in root.get_children():
		_restore_node_and_children_process_mode(child)


func _set_all_enemies_paused(paused_state: bool) -> void:
	var enemies: Array[Node] = []
	_collect_enemy_nodes_recursive(self, enemies)
	if is_instance_valid(_boss_enemy) and not enemies.has(_boss_enemy):
		enemies.append(_boss_enemy)

	if paused_state:
		for enemy in enemies:
			_set_node_and_children_process_mode_paused(enemy)
	else:
		for enemy in enemies:
			_restore_node_and_children_process_mode(enemy)
		_saved_enemy_process_modes.clear()


func _create_solid_black_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 1.0)
	style.border_color = Color(0.32, 0.36, 0.42, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style


func _hide_legacy_snow_hud(node: Node) -> void:
	if node == null or node == _hud_layer:
		return
	if node is Label:
		var lbl := node as Label
		var txt := lbl.text.strip_edges().to_lower()
		if txt.begins_with("снежки") or lbl.name.to_lower().contains("snow"):
			lbl.visible = false
	for child in node.get_children():
		_hide_legacy_snow_hud(child)


func _get_current_snow_count() -> int:
	if player == null:
		return 0
	if player.has_method("get_snow_count"):
		return int(player.get_snow_count())
	if player.has_method("get_snowballs"):
		return int(player.get_snowballs())
	if "snowballs_count" in player:
		return int(player.snowballs_count)
	if "snow_count" in player:
		return int(player.snow_count)
	if "snowballs" in player:
		return int(player.snowballs)
	if "snow" in player:
		return int(player.snow)
	return 0


func _refresh_resource_counters() -> void:
	_hide_legacy_snow_hud(get_tree().root)
	var snow_val := _get_current_snow_count()
	var keys_val := _get_current_keys_count()
	var keys_req := maxi(1, total_keys_required)

	if _snow_count_label != null:
		_snow_count_label.text = "Снежки: %d" % snow_val
	if _keys_count_label != null:
		_keys_count_label.text = "Ключи: %d / %d" % [keys_val, keys_req]


func open_pause_menu() -> void:
	if not allow_pause or is_paused or is_tutorial_active:
		return
	if _pause_panel == null:
		_setup_pause_ui()

	is_paused = true
	if _pause_status_label != null:
		_pause_status_label.text = ""
	if _settings_panel != null:
		_settings_panel.visible = false
	_pause_panel.visible = true

	_set_all_enemies_paused(true)
	get_tree().paused = true


func resume_game() -> void:
	if not is_paused:
		return
	is_paused = false
	if _pause_panel != null:
		_pause_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = false

	_set_all_enemies_paused(false)
	get_tree().paused = false


func open_pause_settings() -> void:
	if not is_paused:
		return
	if _settings_panel == null:
		_setup_pause_ui()
	if _pause_panel != null:
		_pause_panel.visible = false
	if _settings_panel != null:
		_settings_panel.visible = true


func close_pause_settings() -> void:
	if not is_paused:
		return
	if _settings_panel != null:
		_settings_panel.visible = false
	if _pause_panel != null:
		_pause_panel.visible = true


func return_to_main_menu() -> void:
	is_paused = false
	_set_all_enemies_paused(false)
	get_tree().paused = false

	var target_path := _resolve_main_menu_path()
	if target_path.is_empty():
		if _pause_status_label != null:
			_pause_status_label.text = "Сцена главного меню не найдена"
		return

	get_tree().change_scene_to_file(target_path)


func _resolve_main_menu_path() -> String:
	if not main_menu_scene_path.is_empty() and ResourceLoader.exists(main_menu_scene_path):
		return main_menu_scene_path
	for p in fallback_menu_paths:
		if not p.is_empty() and ResourceLoader.exists(p):
			return p
	return ""


func _set_bus_volume_linear(bus_name: String, value: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		return
	var clamped := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))


func _get_bus_volume_linear(bus_name: String) -> float:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx < 0 or AudioServer.is_bus_mute(bus_idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_idx)), 0.0, 1.0)


func _setup_pause_ui() -> void:
	if _hud_layer == null:
		_setup_hud()
	if _pause_panel != null and is_instance_valid(_pause_panel):
		return

	var solid_black := _create_solid_black_panel_style()

	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PauseMenuPanel"
	_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_panel.visible = false
	_pause_panel.z_index = 500
	_pause_panel.add_theme_stylebox_override("panel", solid_black)
	_pause_panel.anchor_left = 0.5
	_pause_panel.anchor_right = 0.5
	_pause_panel.anchor_top = 0.5
	_pause_panel.anchor_bottom = 0.5
	_pause_panel.offset_left = -220.0
	_pause_panel.offset_right = 220.0
	_pause_panel.offset_top = -170.0
	_pause_panel.offset_bottom = 170.0
	_pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_pause_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_pause_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = "Продолжить"
	resume_btn.custom_minimum_size = Vector2(0, 42)
	resume_btn.pressed.connect(resume_game)
	vbox.add_child(resume_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Настройки"
	settings_btn.custom_minimum_size = Vector2(0, 42)
	settings_btn.pressed.connect(open_pause_settings)
	vbox.add_child(settings_btn)

	var menu_btn := Button.new()
	menu_btn.text = "В главное меню"
	menu_btn.custom_minimum_size = Vector2(0, 42)
	menu_btn.pressed.connect(return_to_main_menu)
	vbox.add_child(menu_btn)

	_pause_status_label = Label.new()
	_pause_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_status_label.add_theme_font_size_override("font_size", 14)
	_pause_status_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.75))
	vbox.add_child(_pause_status_label)

	_settings_panel = PanelContainer.new()
	_settings_panel.name = "PauseSettingsPanel"
	_settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_panel.visible = false
	_settings_panel.z_index = 510
	_settings_panel.add_theme_stylebox_override("panel", solid_black)
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -245.0
	_settings_panel.offset_right = 245.0
	_settings_panel.offset_top = -190.0
	_settings_panel.offset_bottom = 190.0
	_settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_settings_panel)

	var s_margin := MarginContainer.new()
	s_margin.add_theme_constant_override("margin_left", 24)
	s_margin.add_theme_constant_override("margin_right", 24)
	s_margin.add_theme_constant_override("margin_top", 20)
	s_margin.add_theme_constant_override("margin_bottom", 20)
	_settings_panel.add_child(s_margin)

	var s_vbox := VBoxContainer.new()
	s_vbox.add_theme_constant_override("separation", 12)
	s_margin.add_child(s_vbox)

	var s_title := Label.new()
	s_title.text = "НАСТРОЙКИ"
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.add_theme_font_size_override("font_size", 22)
	s_title.add_theme_color_override("font_color", Color.WHITE)
	s_vbox.add_child(s_title)

	var master_lbl := Label.new()
	master_lbl.text = "Общая громкость"
	master_lbl.add_theme_color_override("font_color", Color.WHITE)
	s_vbox.add_child(master_lbl)

	var master_slider := HSlider.new()
	master_slider.min_value = 0.0
	master_slider.max_value = 1.0
	master_slider.step = 0.05
	master_slider.value = _get_bus_volume_linear("Master")
	master_slider.value_changed.connect(func(val: float) -> void:
		_set_bus_volume_linear("Master", val)
	)
	s_vbox.add_child(master_slider)

	var fullscreen_btn := Button.new()
	fullscreen_btn.text = "Полный экран / Окно"
	fullscreen_btn.custom_minimum_size = Vector2(0, 38)
	fullscreen_btn.pressed.connect(func() -> void:
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	s_vbox.add_child(fullscreen_btn)

	var tutorial_btn := Button.new()
	tutorial_btn.text = "Показать обучение"
	tutorial_btn.custom_minimum_size = Vector2(0, 38)
	tutorial_btn.pressed.connect(func() -> void:
		close_pause_settings()
		resume_game()
		start_tutorial_intro(0)
	)
	s_vbox.add_child(tutorial_btn)

	var back_btn := Button.new()
	back_btn.text = "Назад"
	back_btn.custom_minimum_size = Vector2(0, 40)
	back_btn.pressed.connect(close_pause_settings)
	s_vbox.add_child(back_btn)


func start_tutorial_intro(step_idx: int = 0) -> void:
	if _tutorial_panel == null:
		_setup_tutorial_ui()

	_tutorial_step_index = clampi(step_idx, 0, maxi(0, tutorial_steps.size() - 1))
	is_tutorial_active = true
	_tutorial_panel.visible = true
	get_tree().paused = true
	_render_tutorial_step()


func _render_tutorial_step() -> void:
	if _tutorial_body_label == null:
		return

	if tutorial_steps.is_empty():
		_tutorial_body_label.text = "Собирай снежки, побеждай мышей, грейся у костра, находи ключи и открой нужный домик."
		return

	var total := tutorial_steps.size()
	var current_line: String = tutorial_steps[_tutorial_step_index]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Шаг %d из %d" % [_tutorial_step_index + 1, total])
	lines.append("")
	lines.append(current_line)
	lines.append("")
	lines.append("Далее / Начать: Enter или Пробел")
	_tutorial_body_label.text = "\n".join(lines)


func _advance_tutorial_step() -> void:
	if not is_tutorial_active:
		return
	if _tutorial_step_index + 1 < tutorial_steps.size():
		_tutorial_step_index += 1
		_render_tutorial_step()
	else:
		close_tutorial_intro()


func close_tutorial_intro() -> void:
	if not is_tutorial_active:
		return
	is_tutorial_active = false
	if _tutorial_panel != null:
		_tutorial_panel.visible = false

	if not is_paused:
		get_tree().paused = false

	_update_room_aggro(current_room)
	tutorial_finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey

		if is_paused:
			if key_event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				if _settings_panel != null and _settings_panel.visible:
					close_pause_settings()
				else:
					resume_game()
			return

		if is_tutorial_active:
			if key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER or key_event.keycode == KEY_SPACE:
				get_viewport().set_input_as_handled()
				_advance_tutorial_step()
			elif key_event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				close_tutorial_intro()
			return

		if allow_pause and (key_event.keycode == KEY_ESCAPE or key_event.keycode == KEY_P):
			get_viewport().set_input_as_handled()
			open_pause_menu()


func _setup_tutorial_ui() -> void:
	if _hud_layer == null:
		_setup_hud()
	if _tutorial_panel != null and is_instance_valid(_tutorial_panel):
		return

	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "TutorialIntroPanel"
	_tutorial_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_tutorial_panel.visible = false
	_tutorial_panel.z_index = 490
	_tutorial_panel.add_theme_stylebox_override("panel", _create_solid_black_panel_style())
	_tutorial_panel.anchor_left = 0.5
	_tutorial_panel.anchor_right = 0.5
	_tutorial_panel.anchor_top = 0.5
	_tutorial_panel.anchor_bottom = 0.5
	_tutorial_panel.offset_left = -340.0
	_tutorial_panel.offset_right = 340.0
	_tutorial_panel.offset_top = -155.0
	_tutorial_panel.offset_bottom = 155.0
	_tutorial_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tutorial_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_tutorial_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_tutorial_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = tutorial_title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(title_lbl)

	_tutorial_body_label = Label.new()
	_tutorial_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_body_label.add_theme_font_size_override("font_size", 18)
	_tutorial_body_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(_tutorial_body_label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	var next_btn := Button.new()
	next_btn.text = "Далее"
	next_btn.custom_minimum_size = Vector2(150, 42)
	next_btn.pressed.connect(_advance_tutorial_step)
	hbox.add_child(next_btn)

	var start_btn := Button.new()
	start_btn.text = "Начать игру"
	start_btn.custom_minimum_size = Vector2(170, 42)
	start_btn.pressed.connect(close_tutorial_intro)
	hbox.add_child(start_btn)


func _sync_keys_and_roll_target_door() -> void:
	if sync_keys_requirement_with_total and total_keys_required > 0:
		required_keys_for_house = total_keys_required
	elif required_keys_for_house <= 0:
		required_keys_for_house = maxi(1, total_keys_required)


func _apply_custom_room_scenes() -> void:
	if boss_room_scene == null:
		return
	var boss_room := _find_room_node(boss_room_coords)
	if boss_room == null:
		return

	var existing := boss_room.get_node_or_null("BossRoomVisual")
	if existing != null:
		existing.queue_free()

	var inst := boss_room_scene.instantiate()
	if inst != null:
		inst.name = "BossRoomVisual"
		if inst is Node2D:
			(inst as Node2D).position = Vector2.ZERO
			(inst as Node2D).z_index = -10
		boss_room.add_child(inst)

	_setup_boss_interior(boss_room)


func _setup_boss_interior(boss_room: Node2D) -> void:
	var old_interior := boss_room.get_node_or_null("BossInterior")
	if old_interior != null:
		old_interior.queue_free()

	var interior := Node2D.new()
	interior.name = "BossInterior"
	interior.z_index = 20
	boss_room.add_child(interior)

	_rescued_slot = Node2D.new()
	_rescued_slot.name = "RescuedTarget"
	_rescued_slot.position = room_size * 0.5 + Vector2(0.0, -90.0)
	interior.add_child(_rescued_slot)

	var king: CharacterBody2D = null
	if MouseKingScene != null:
		king = MouseKingScene.instantiate() as CharacterBody2D
	if king == null:
		king = MouseKingScript.new()
	king.name = "PortalMouseKing"
	if "max_hp" in king:
		king.set("max_hp", maxi(1, boss_hp))
	king.z_index = 50
	interior.add_child(king)
	var room_origin := _get_room_origin(boss_room_coords)
	var bounds := Rect2(room_origin + Vector2(64, 64), room_size - Vector2(128, 128))
	king.setup_arena(bounds, room_origin + room_size * 0.5 + Vector2(0.0, -90.0))
	if king.has_signal("defeated") and not king.is_connected("defeated", _on_boss_defeated):
		king.connect("defeated", _on_boss_defeated)
	_boss_enemy = king

	var exit_area := Area2D.new()
	exit_area.name = "HouseExitZone"
	exit_area.position = Vector2(room_size.x * 0.5, room_size.y - 42.0)
	exit_area.monitoring = true
	exit_area.monitorable = true
	if player != null:
		exit_area.collision_mask = player.collision_layer

	var exit_cs := CollisionShape2D.new()
	var exit_shape := RectangleShape2D.new()
	exit_shape.size = Vector2(140.0, 44.0)
	exit_cs.shape = exit_shape
	exit_area.add_child(exit_cs)

	exit_area.body_entered.connect(func(body: Node) -> void:
		if body == player:
			_exit_boss_house_room()
	)
	interior.add_child(exit_area)


func _on_boss_defeated(_boss: Variant = null) -> void:
	_boss_fight_active = false
	_boss_intro_playing = false
	if has_node("/root/SoundManager") and SoundManager.has_method("play_music"):
		SoundManager.play_music("victory_music")
	_show_victory_screen()


func _show_victory_screen() -> void:
	if _hud_layer == null:
		_setup_hud()
	if _victory_panel != null and is_instance_valid(_victory_panel):
		_victory_panel.visible = true
		get_tree().paused = true
		return

	_victory_panel = PanelContainer.new()
	_victory_panel.name = "VictoryPanel"
	_victory_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_victory_panel.z_index = 600
	_victory_panel.add_theme_stylebox_override("panel", _create_solid_black_panel_style())
	_victory_panel.anchor_left = 0.5
	_victory_panel.anchor_right = 0.5
	_victory_panel.anchor_top = 0.5
	_victory_panel.anchor_bottom = 0.5
	_victory_panel.offset_left = -260.0
	_victory_panel.offset_right = 260.0
	_victory_panel.offset_top = -140.0
	_victory_panel.offset_bottom = 140.0
	_victory_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_victory_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_victory_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_victory_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "ПОБЕДА!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	vbox.add_child(title)

	var msg := Label.new()
	msg.text = "Поздравляем! Мышиный Король побеждён!"
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(msg)

	var restart_btn := Button.new()
	restart_btn.text = "Начать снова"
	restart_btn.custom_minimum_size = Vector2(0, 44)
	restart_btn.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	vbox.add_child(restart_btn)

	get_tree().paused = true


func trigger_defeat_screen() -> void:
	if _defeat_triggered:
		return
	_defeat_triggered = true
	_boss_fight_active = false
	if has_node("/root/SoundManager") and SoundManager.has_method("play_music"):
		SoundManager.play_music("defeat_music")
	_show_defeat_screen()


func _show_defeat_screen() -> void:
	if _hud_layer == null:
		_setup_hud()
	if _defeat_panel != null and is_instance_valid(_defeat_panel):
		_defeat_panel.visible = true
		get_tree().paused = true
		return

	_defeat_panel = PanelContainer.new()
	_defeat_panel.name = "DefeatPanel"
	_defeat_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_defeat_panel.z_index = 600
	_defeat_panel.add_theme_stylebox_override("panel", _create_solid_black_panel_style())
	_defeat_panel.anchor_left = 0.5
	_defeat_panel.anchor_right = 0.5
	_defeat_panel.anchor_top = 0.5
	_defeat_panel.anchor_bottom = 0.5
	_defeat_panel.offset_left = -260.0
	_defeat_panel.offset_right = 260.0
	_defeat_panel.offset_top = -140.0
	_defeat_panel.offset_bottom = 140.0
	_defeat_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_defeat_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_defeat_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_defeat_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "ПОРАЖЕНИЕ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
	vbox.add_child(title)

	var msg := Label.new()
	msg.text = "Не сдавайся! Попробуй пройти снова."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(msg)

	var restart_btn := Button.new()
	restart_btn.text = "Начать снова"
	restart_btn.custom_minimum_size = Vector2(0, 44)
	restart_btn.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	vbox.add_child(restart_btn)

	get_tree().paused = true


func _setup_house_doors() -> void:
	_room_door_zones.clear()
	_room_target_door_idx.clear()
	_active_door_idx = -1
	_active_door_room = Vector2i(999999, 999999)

	var target_rooms: Array[Vector2i] = []
	if apply_house_doors_to_all_rooms:
		for coords in grid_coords:
			if coords != boss_room_coords:
				target_rooms.append(coords)
	else:
		target_rooms.append(house_door_room_coords)

	for coords in target_rooms:
		_setup_doors_for_room(coords)


func _setup_doors_for_room(coords: Vector2i) -> void:
	var room := _find_room_node(coords)
	if room == null:
		return

	var old_doors := room.get_node_or_null("HouseDoors")
	if old_doors != null:
		old_doors.queue_free()

	var doors_root := Node2D.new()
	doors_root.name = "HouseDoors"
	doors_root.z_index = 60
	room.add_child(doors_root)

	var found_rects: Array[Rect2] = []
	_collect_house_collision_rects(room, room, doors_root, found_rects)

	if found_rects.is_empty():
		for r in house_doors_local_rects:
			found_rects.append(r)

	if found_rects.is_empty():
		return

	var chosen_idx := 0
	if randomize_target_house_door:
		chosen_idx = randi() % found_rects.size()
	else:
		chosen_idx = clampi(target_house_door_index, 0, found_rects.size() - 1)

	if coords == house_door_room_coords:
		target_house_door_index = chosen_idx
	_room_target_door_idx[coords] = chosen_idx

	var zones: Array[Area2D] = []
	for i in range(found_rects.size()):
		var rect := found_rects[i]
		var area := Area2D.new()
		area.name = "HouseDoor_%d" % i
		area.position = rect.position + rect.size * 0.5
		area.monitoring = true
		area.monitorable = true
		if player != null:
			area.collision_mask = player.collision_layer

		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		cs.shape = shape
		area.add_child(cs)

		var is_target := (i == chosen_idx)
		area.body_entered.connect(func(body: Node) -> void:
			if body == player or (body is Node and body.is_in_group("player")):
				_active_door_room = coords
				_active_door_idx = i
				_on_house_door_entered(is_target, i)
		)
		area.body_exited.connect(func(body: Node) -> void:
			if body == player or (body is Node and body.is_in_group("player")):
				if _active_door_room == coords and _active_door_idx == i:
					_active_door_idx = -1
					_active_door_room = Vector2i(999999, 999999)
				if _prompt_label != null:
					_prompt_label.text = ""
		)

		doors_root.add_child(area)
		zones.append(area)

	_room_door_zones[coords] = zones


func _collect_house_collision_rects(
	node: Node,
	room_root: Node2D,
	doors_root: Node,
	out_rects: Array[Rect2]
) -> void:
	if node == doors_root or node.name == "AutoBounds" or node.name == "Encounter":
		return

	if node is CollisionShape2D:
		var cs := node as CollisionShape2D
		if cs.shape is RectangleShape2D:
			var rect_shape := cs.shape as RectangleShape2D
			var sz := rect_shape.size * cs.global_scale
			if sz.x >= 56.0 and sz.y >= 36.0 and sz.y <= 260.0:
				var top_left_global := cs.global_position - sz * 0.5
				var top_left_local := top_left_global - room_root.global_position
				var candidate := Rect2(top_left_local, sz)
				if not _is_duplicate_rect(out_rects, candidate):
					out_rects.append(candidate)

	for child in node.get_children():
		_collect_house_collision_rects(child, room_root, doors_root, out_rects)


func _is_duplicate_rect(rects: Array[Rect2], candidate: Rect2) -> bool:
	for r in rects:
		if r.position.distance_to(candidate.position) < 12.0 and r.size.distance_to(candidate.size) < 12.0:
			return true
	return false


func _refresh_active_door_prompt() -> void:
	if _active_door_idx < 0 or not _room_door_zones.has(_active_door_room):
		return
	var zones: Array = _room_door_zones[_active_door_room]
	if _active_door_idx >= zones.size():
		return
	var chosen_idx: int = _room_target_door_idx.get(_active_door_room, target_house_door_index)
	var is_target := (_active_door_idx == chosen_idx)
	var keys_now := _get_current_keys_count()
	if not is_target:
		_show_door_prompt("Этот домик заперт — поищи нужный дом (ключей: %d / %d)" % [keys_now, required_keys_for_house])
	elif keys_now < required_keys_for_house:
		_show_door_prompt("Нужно ключей: %d / %d" % [keys_now, required_keys_for_house])


func _on_house_door_entered(is_target_house: bool, _door_idx: int) -> void:
	if _door_cooldown > 0.0 or is_transitioning or is_tutorial_active or is_paused:
		return

	var keys_now := _get_current_keys_count()
	if not is_target_house:
		_show_door_prompt("Этот домик заперт — поищи нужный дом (ключей: %d / %d)" % [keys_now, required_keys_for_house])
		return

	if keys_now < required_keys_for_house:
		_show_door_prompt("Нужно ключей: %d / %d" % [keys_now, required_keys_for_house])
		return

	_show_door_prompt("")
	_enter_boss_house_room()


func _get_current_keys_count() -> int:
	if has_node("/root/GameProgress") and "keys_collected" in GameProgress:
		return int(GameProgress.keys_collected)
	return _collected_keys


func _show_door_prompt(msg: String) -> void:
	if _prompt_label != null:
		_prompt_label.text = msg


func _enter_boss_house_room() -> void:
	var previous_room := current_room
	_return_room_coords = previous_room
	if player != null:
		_return_player_pos = player.global_position + Vector2(0.0, 36.0)
	_has_saved_return = true
	_active_door_idx = -1
	_active_door_room = Vector2i(999999, 999999)

	current_room = boss_room_coords
	is_transitioning = true
	_door_cooldown = 0.75

	_set_room_player_active(previous_room, false)
	if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
		SoundManager.play_sfx("room_change")

	var boss_center := _get_room_center(boss_room_coords)
	if player != null:
		player.velocity = Vector2.ZERO
		player.global_position = boss_center + Vector2(0.0, 140.0)

	if camera != null:
		camera.global_position = boss_center

	is_transitioning = false
	_start_boss_monologue_and_fight()


func _exit_boss_house_room() -> void:
	if _door_cooldown > 0.0 or is_transitioning:
		return

	var target_room := _return_room_coords if _has_saved_return else house_door_room_coords
	var target_pos := _return_player_pos if _has_saved_return else (_get_room_center(target_room) + Vector2(0.0, 48.0))

	current_room = target_room
	is_transitioning = true
	_door_cooldown = 0.75

	if _monologue_panel != null:
		_monologue_panel.visible = false
	_boss_intro_playing = false
	_boss_fight_active = false

	if is_instance_valid(_boss_enemy):
		if _boss_enemy.has_method("stop_fight"):
			_boss_enemy.call("stop_fight")
		else:
			_boss_enemy.set_physics_process(false)
			_boss_enemy.set_process(false)
			_boss_enemy.visible = false

	if has_node("/root/SoundManager"):
		if SoundManager.has_method("play_sfx"):
			SoundManager.play_sfx("room_change")
		if SoundManager.has_method("play_music"):
			SoundManager.play_music("game_music")

	if player != null:
		player.set_physics_process(true)
		player.velocity = Vector2.ZERO
		player.global_position = target_pos

	if camera != null:
		camera.global_position = _get_room_center(current_room)

	_update_room_aggro(current_room)
	is_transitioning = false


func _start_boss_monologue_and_fight() -> void:
	if _boss_fight_active or _boss_intro_playing:
		return

	_boss_intro_playing = true
	if has_node("/root/SoundManager") and SoundManager.has_method("play_music"):
		SoundManager.play_music("boss_music")

	if is_instance_valid(_boss_enemy):
		var room_origin := _get_room_origin(boss_room_coords)
		var bounds := Rect2(room_origin + Vector2(64, 64), room_size - Vector2(128, 128))
		if _boss_enemy.has_method("setup_arena"):
			_boss_enemy.call("setup_arena", bounds, room_origin + room_size * 0.5 + Vector2(0.0, -90.0))
		else:
			_boss_enemy.global_position = room_origin + room_size * 0.5 + Vector2(0.0, -90.0)
		_boss_enemy.visible = true
		_boss_enemy.set_process(true)
		_boss_enemy.set_physics_process(true)
		if _boss_enemy.has_method("_play_body_appear"):
			_boss_enemy.call("_play_body_appear")

	if player != null:
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	if _monologue_panel != null and _monologue_label != null:
		_monologue_label.text = boss_monologue_text
		_monologue_panel.visible = true

	var tw := create_tween()
	tw.tween_interval(maxf(0.5, boss_monologue_duration))
	tw.tween_callback(_finish_boss_monologue)


func _finish_boss_monologue() -> void:
	if _monologue_panel != null:
		_monologue_panel.visible = false

	_boss_intro_playing = false
	_boss_fight_active = true

	if player != null and not is_tutorial_active and not is_paused:
		player.set_physics_process(true)

	if is_instance_valid(_boss_enemy):
		_boss_enemy.visible = true
		_boss_enemy.set_process(true)
		_boss_enemy.set_physics_process(true)
		if _boss_enemy.has_method("start_fight"):
			_boss_enemy.call("start_fight", player)


func _setup_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ScoreAndEasterHud"
	_hud_layer.layer = 100
	_hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_hud_layer)

	var left_box := VBoxContainer.new()
	left_box.name = "LeftHudBox"
	left_box.process_mode = Node.PROCESS_MODE_ALWAYS
	left_box.position = Vector2(18, 14)
	left_box.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(left_box)

	_top_left_pause_btn = Button.new()
	_top_left_pause_btn.text = "Пауза"
	_top_left_pause_btn.custom_minimum_size = Vector2(140, 34)
	_top_left_pause_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_top_left_pause_btn.pressed.connect(open_pause_menu)
	left_box.add_child(_top_left_pause_btn)

	_snow_count_label = Label.new()
	_snow_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_snow_count_label.add_theme_font_size_override("font_size", 17)
	_snow_count_label.add_theme_color_override("font_color", Color(0.88, 0.97, 1.0))
	_snow_count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_snow_count_label.add_theme_constant_override("outline_size", 4)
	left_box.add_child(_snow_count_label)

	_keys_count_label = Label.new()
	_keys_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_keys_count_label.add_theme_font_size_override("font_size", 17)
	_keys_count_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	_keys_count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_keys_count_label.add_theme_constant_override("outline_size", 4)
	left_box.add_child(_keys_count_label)

	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_score_label.add_theme_font_size_override("font_size", 18)
	_score_label.add_theme_color_override("font_color", Color.WHITE)
	_score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_score_label.add_theme_constant_override("outline_size", 5)
	left_box.add_child(_score_label)

	_flavor_label = Label.new()
	_flavor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_flavor_label.custom_minimum_size = Vector2(680, 24)
	_flavor_label.add_theme_font_size_override("font_size", 14)
	_flavor_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_flavor_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_flavor_label.add_theme_constant_override("outline_size", 4)
	left_box.add_child(_flavor_label)

	_prompt_label = Label.new()
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 0.82
	_prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 20)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt_label.add_theme_constant_override("outline_size", 5)
	_hud_layer.add_child(_prompt_label)

	_monologue_panel = PanelContainer.new()
	_monologue_panel.visible = false
	_monologue_panel.anchor_left = 0.5
	_monologue_panel.anchor_right = 0.5
	_monologue_panel.anchor_top = 0.16
	_monologue_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud_layer.add_child(_monologue_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_monologue_panel.add_child(margin)

	_monologue_label = Label.new()
	_monologue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_monologue_label.add_theme_font_size_override("font_size", 22)
	_monologue_label.add_theme_color_override("font_color", Color.WHITE)
	margin.add_child(_monologue_label)


func _on_score_changed(score: int, best_score: int) -> void:
	if _score_label == null:
		return
	var lang := "ru"
	if has_node("/root/GameProgress"):
		lang = GameProgress.current_lang
	if lang == "kk":
		_score_label.text = "Ұпай: %d  |  Рекорд: %d" % [score, best_score]
	elif lang == "en":
		_score_label.text = "Score: %d  |  Best: %d" % [score, best_score]
	else:
		_score_label.text = "Очки: %d  |  Рекорд: %d" % [score, best_score]


func _on_room_flavor_changed(text: String) -> void:
	if _flavor_label != null:
		_flavor_label.text = text


func _process(delta: float) -> void:
	_refresh_resource_counters()

	if is_tutorial_active or is_paused:
		return

	if _door_cooldown > 0.0:
		_door_cooldown = maxf(0.0, _door_cooldown - delta)

	if _active_door_idx >= 0:
		_refresh_active_door_prompt()

	if spawn_room_encounters \
			and not _room_cleared.get(current_room, false) \
			and _room_enemies.has(current_room):
		var has_alive := false
		for item in _room_enemies[current_room]:
			var enemy := item as EnemyMouse
			if is_instance_valid(enemy) and not _is_mouse_dead(enemy):
				has_alive = true
				break
		if not has_alive:
			_mark_room_cleared(current_room)

	if not spawn_snow_pickups:
		return

	_snow_spawn_timer += delta
	var interval := maxf(0.15, snow_spawn_interval)
	if _snow_spawn_timer >= interval:
		_snow_spawn_timer = 0.0
		_spawn_snow_in_room(current_room)


func _give_snow_to_player(count: int) -> void:
	if player == null or count <= 0:
		return
	if player.has_method("add_snowballs"):
		player.call("add_snowballs", count)
	elif "snowballs_count" in player:
		var cap := int(player.max_snowballs) if "max_snowballs" in player else 99
		player.snowballs_count = mini(cap, int(player.snowballs_count) + count)
		if player.has_method("_update_snow_hud"):
			player.call("_update_snow_hud")
	_refresh_resource_counters()


func _spawn_snow_burst(coords: Vector2i, count: int) -> void:
	for _i in range(count):
		_spawn_snow_in_room(coords)


func _find_room_node(coords: Vector2i) -> Node2D:
	var target_lower := ("room_%d_%d" % [coords.x, coords.y]).to_lower()
	var rooms_node: Node = get_node_or_null(rooms_container_path)
	if rooms_node != null:
		var found := _find_room_recursive(rooms_node, target_lower)
		if found != null:
			return found
	return _find_room_recursive(self, target_lower)


func _find_room_recursive(node: Node, target_lower: String) -> Node2D:
	if node is Node2D and String(node.name).to_lower() == target_lower:
		return node as Node2D
	for child in node.get_children():
		var nested := _find_room_recursive(child, target_lower)
		if nested != null:
			return nested
	return null


func _create_snow_pickup_node() -> Area2D:
	var area := Area2D.new()
	area.add_to_group("snow_pickups")

	var sprite := Sprite2D.new()
	sprite.texture = DEFAULT_SNOW_TEX
	sprite.scale = Vector2(0.5, 0.5)
	area.add_child(sprite)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	shape.shape = circle
	area.add_child(shape)

	area.body_entered.connect(func(body: Node) -> void:
		if not is_instance_valid(area):
			return
		if body == player or (body is Node and body.is_in_group("player")):
			if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
				SoundManager.play_sfx("pickup_snow", -4.0, 0.96, 1.04)
			_give_snow_to_player(1)
			area.queue_free()
	)

	return area


func _spawn_snow_in_room(coords: Vector2i) -> void:
	var room := _find_room_node(coords)
	if room == null:
		return

	var origin := _get_room_origin(coords)
	var pos := origin + Vector2(
		randf_range(120.0, room_size.x - 120.0),
		randf_range(120.0, room_size.y - 120.0)
	)

	var pickup := _create_snow_pickup_node()
	pickup.name = "Snow_%d_%d" % [coords.x, Time.get_ticks_msec()]
	pickup.z_index = 100
	pickup.position = pos - room.global_position
	room.call_deferred("add_child", pickup)


func _hide_all_room_color_rects() -> void:
	var rooms_node: Node = get_node_or_null(rooms_container_path)
	if rooms_node == null:
		return
	for child in rooms_node.get_children():
		if child.name == "Room_%d_%d" % [boss_room_coords.x, boss_room_coords.y]:
			continue
		_hide_color_rects_recursive(child)


func _hide_color_rects_recursive(node: Node) -> void:
	if node is ColorRect:
		(node as ColorRect).visible = false
		(node as ColorRect).queue_free()
		return
	for child in node.get_children():
		_hide_color_rects_recursive(child)


func move_to_room_offset(offset: Vector2i) -> void:
	enter_direction(offset)


func enter_direction(dir: Vector2i) -> void:
	if is_transitioning or is_tutorial_active or is_paused or dir == Vector2i.ZERO:
		return

	var next_room: Vector2i = current_room + dir
	if not grid_coords.has(next_room):
		return

	var previous_room: Vector2i = current_room
	var entry_side: Vector2i = -dir
	var spawn_pos: Vector2 = _get_spawn_position_for_entry(next_room, entry_side)

	is_transitioning = true
	current_room = next_room
	_snow_spawn_timer = 0.0
	_active_door_idx = -1
	_active_door_room = Vector2i(999999, 999999)
	if _prompt_label != null:
		_prompt_label.text = ""

	if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
		SoundManager.play_sfx("room_change")

	_set_room_player_active(previous_room, false)
	if respawn_on_room_reenter and previous_room != boss_room_coords and not _room_cleared.get(previous_room, false):
		_respawn_room_enemies(previous_room)

	if player != null:
		player.velocity = Vector2.ZERO
		player.global_position = spawn_pos

	if respawn_on_room_reenter and next_room != boss_room_coords and not _room_cleared.get(next_room, false):
		_respawn_room_enemies(next_room)

	if spawn_snow_pickups:
		_spawn_snow_burst(current_room, max(1, snow_burst_on_enter))

	_update_room_aggro(current_room)

	if camera != null:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_CUBIC)
		_tween.set_ease(Tween.EASE_OUT)
		_tween.tween_property(camera, "global_position", _get_room_center(current_room), transition_duration)
		_tween.finished.connect(_on_transition_finished, CONNECT_ONE_SHOT)
	else:
		is_transitioning = false


func _on_transition_finished() -> void:
	is_transitioning = false
	_update_room_aggro(current_room)


func respawn_all_rooms() -> void:
	_collected_keys = 0
	_dead_enemies.clear()
	_room_cleared.clear()
	_has_saved_return = false
	_active_door_idx = -1
	_active_door_room = Vector2i(999999, 999999)
	_sync_keys_and_roll_target_door()
	_setup_house_doors()
	if has_node("/root/GameProgress"):
		GameProgress.reset_run()
	if spawn_room_encounters:
		_setup_all_room_encounters()
		_update_room_aggro(current_room)
	_refresh_resource_counters()


func _apply_mouse_hp(enemy: EnemyMouse, hp_value: int) -> void:
	if enemy == null:
		return
	if "max_hp" in enemy:
		enemy.max_hp = hp_value
	if "hp" in enemy:
		enemy.hp = hp_value
	elif "health" in enemy:
		enemy.health = hp_value
	elif "current_hp" in enemy:
		enemy.current_hp = hp_value


func _is_mouse_dead(enemy: EnemyMouse) -> bool:
	if not is_instance_valid(enemy):
		return true
	if _dead_enemies.has(enemy.get_instance_id()):
		return true
	if "is_dead" in enemy and enemy.is_dead:
		return true
	if "hp" in enemy and enemy.hp <= 0:
		return true
	if "health" in enemy and enemy.health <= 0:
		return true
	return false


func _freeze_as_corpse(enemy: EnemyMouse) -> void:
	if not is_instance_valid(enemy):
		return
	enemy.visible = true
	enemy.modulate = Color(0.65, 0.72, 0.85, 0.9)
	enemy.set_process(false)
	enemy.set_physics_process(false)
	if enemy.has_method("set_player_in_room"):
		enemy.set_player_in_room(false, null)
	if enemy is CollisionObject2D:
		var body := enemy as CollisionObject2D
		body.set_deferred("collision_layer", 0)
		body.set_deferred("collision_mask", 0)


func _on_enemy_died(enemy: EnemyMouse, coords: Vector2i) -> void:
	if is_instance_valid(enemy):
		_dead_enemies[enemy.get_instance_id()] = true
		_freeze_as_corpse(enemy)

	_on_room_enemy_defeated(enemy, coords)


func _respawn_room_enemies(coords: Vector2i) -> void:
	if no_enemies_in_start_room and coords == start_room_coords:
		return
	if _room_cleared.get(coords, false):
		return
	if not _room_enemies.has(coords):
		return

	var enemies: Array = _room_enemies[coords]
	for item in enemies:
		var enemy := item as EnemyMouse
		if not is_instance_valid(enemy):
			continue
		if _is_mouse_dead(enemy):
			_freeze_as_corpse(enemy)
			continue
		enemy.respawn_at_home()


func _pick_random_chest_rooms() -> void:
	_active_chest_rooms.clear()
	if not spawn_key_chests or total_keys_required <= 0:
		return

	if randomize_chests_on_respawn:
		var candidates: Array[Vector2i] = []
		for coords in grid_coords:
			if coords != boss_room_coords and coords != start_room_coords:
				candidates.append(coords)
		if candidates.is_empty():
			return
		candidates.shuffle()
		var count := mini(total_keys_required, candidates.size())
		for i in range(count):
			_active_chest_rooms.append(candidates[i])
	else:
		for coords in chest_rooms:
			if coords != boss_room_coords \
					and coords != start_room_coords \
					and grid_coords.has(coords) \
					and not _active_chest_rooms.has(coords):
				_active_chest_rooms.append(coords)
				if _active_chest_rooms.size() >= total_keys_required:
					break


func _should_place_chest_in_room(coords: Vector2i) -> bool:
	if not spawn_key_chests or coords == boss_room_coords or coords == start_room_coords:
		return false
	return _active_chest_rooms.has(coords)


func _create_chest_node() -> Node2D:
	if KeyChestScene != null:
		var inst := KeyChestScene.instantiate()
		if inst is Node2D:
			return inst as Node2D
	return KeyChest.new()


func _setup_all_room_encounters() -> void:
	var wall_thickness := 32.0
	_room_chests.clear()
	_room_enemies.clear()
	_pick_random_chest_rooms()

	var diff_scale := 1.0
	if has_node("/root/GameProgress"):
		diff_scale = GameProgress.get_difficulty_scale()
	var count_per_room := int(round(float(enemies_per_room) * diff_scale))
	var chest_idx := 0

	for coords in grid_coords:
		if coords == boss_room_coords:
			continue

		var room := _find_room_node(coords)
		if room == null:
			continue

		var old_encounter := room.get_node_or_null("Encounter")
		if old_encounter != null:
			old_encounter.queue_free()

		var encounter_root := Node2D.new()
		encounter_root.name = "Encounter"
		room.add_child(encounter_root)

		var origin := _get_room_origin(coords)
		var inner_bounds := Rect2(
			origin + Vector2(wall_thickness, wall_thickness),
			room_size - Vector2(wall_thickness * 2.0, wall_thickness * 2.0)
		)
		var center := _get_room_center(coords)

		if _should_place_chest_in_room(coords):
			var chest: Node2D = _create_chest_node()
			if chest != null:
				chest.name = "KeyChest"
				chest.set("key_id", "key_%d_%d" % [coords.x, coords.y])
				if "flavor_index" in chest:
					chest.set("flavor_index", chest_idx)
				chest_idx += 1
				encounter_root.add_child(chest)
				chest.global_position = center
				if chest.has_method("set_locked"):
					chest.call("set_locked", true)
				if chest.has_signal("key_collected") and not chest.is_connected("key_collected", _on_key_collected):
					chest.connect("key_collected", _on_key_collected)
				_room_chests[coords] = chest

		var enemies: Array[EnemyMouse] = []
		var should_spawn_enemies := EnemyMouseScene != null and count_per_room > 0
		if no_enemies_in_start_room and coords == start_room_coords:
			should_spawn_enemies = false

		if should_spawn_enemies:
			for i in range(count_per_room):
				var enemy := EnemyMouseScene.instantiate() as EnemyMouse
				if enemy == null:
					continue
				enemy.name = "Mouse_%d" % i
				_apply_mouse_hp(enemy, default_mouse_hp)
				var spawn_pos := _pick_enemy_spawn_pos(inner_bounds, center)
				encounter_root.add_child(enemy)
				enemy.setup_room(inner_bounds, spawn_pos)
				enemy.defeated.connect(func(_a = null, _b = null, _c = null) -> void:
					_on_enemy_died(enemy, coords)
				)
				enemies.append(enemy)

		_room_enemies[coords] = enemies
		_room_cleared[coords] = enemies.is_empty()


func _pick_enemy_spawn_pos(inner_bounds: Rect2, room_center: Vector2) -> Vector2:
	var min_x := inner_bounds.position.x + enemy_spawn_margin
	var max_x := inner_bounds.end.x - enemy_spawn_margin
	var min_y := inner_bounds.position.y + enemy_spawn_margin
	var max_y := inner_bounds.end.y - enemy_spawn_margin

	for _attempt in range(20):
		var pos := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
		if pos.distance_to(room_center) > 76.0:
			return pos

	return Vector2(min_x, min_y)


func _update_room_aggro(active_room: Vector2i) -> void:
	for coords in _room_enemies.keys():
		_set_room_player_active(coords, coords == active_room and not is_tutorial_active and not is_paused)


func _set_room_player_active(coords: Vector2i, active: bool) -> void:
	if not _room_enemies.has(coords):
		return
	var enemies: Array = _room_enemies[coords]
	for item in enemies:
		var enemy := item as EnemyMouse
		if is_instance_valid(enemy) and not _is_mouse_dead(enemy):
			enemy.set_player_in_room(active, player if active else null)


func _on_room_enemy_defeated(_enemy: EnemyMouse, coords: Vector2i) -> void:
	if _room_cleared.get(coords, false):
		return

	var enemies: Array = _room_enemies.get(coords, [])
	for item in enemies:
		var enemy := item as EnemyMouse
		if is_instance_valid(enemy) and not _is_mouse_dead(enemy):
			return

	_mark_room_cleared(coords)


func _mark_room_cleared(coords: Vector2i) -> void:
	if _room_cleared.get(coords, false):
		return
	_room_cleared[coords] = true

	if has_node("/root/GameProgress"):
		var egg := GameProgress.register_room_cleared(coords)
		if not egg.is_empty():
			print("[EasterEgg] ", egg)

	if _room_chests.has(coords):
		var chest: Node = _room_chests[coords]
		if is_instance_valid(chest):
			if chest.has_method("unlock_chest"):
				chest.call("unlock_chest")
			elif chest.has_method("set_locked"):
				chest.call("set_locked", false)


func _on_key_collected(_chest: Variant = null) -> void:
	_collected_keys = mini(total_keys_required, _collected_keys + 1)
	if has_node("/root/GameProgress"):
		GameProgress.keys_collected = _collected_keys
		GameProgress.add_points(100)
	_refresh_resource_counters()
	print("Ключей собрано: %d / %d" % [_collected_keys, total_keys_required])

	if player != null and player.has_method("add_key"):
		player.add_key(1)

	if _collected_keys >= total_keys_required:
		if has_node("/root/SoundManager") and SoundManager.has_method("play_sfx"):
			SoundManager.play_sfx("all_keys")
		all_keys_collected.emit()


func _ensure_rooms_exist() -> void:
	var rooms_node: Node = get_node_or_null(rooms_container_path)
	if rooms_node == null:
		var created := Node2D.new()
		created.name = "Rooms"
		add_child(created)
		rooms_node = created

	var all_coords: Array[Vector2i] = grid_coords.duplicate()
	if not all_coords.has(boss_room_coords):
		all_coords.append(boss_room_coords)

	for coords in all_coords:
		var room_name := "Room_%d_%d" % [coords.x, coords.y]
		var room := rooms_node.get_node_or_null(room_name) as Node2D
		if room == null:
			room = Node2D.new()
			room.name = room_name
			rooms_node.add_child(room)
		room.position = Vector2(coords) * room_size


func _apply_winter_themes() -> void:
	var rooms_node: Node = get_node_or_null(rooms_container_path)
	if rooms_node == null:
		return

	var boss_room_name := "Room_%d_%d" % [boss_room_coords.x, boss_room_coords.y]
	for child in rooms_node.get_children():
		if child is Node2D and child.name.begins_with("Room_") and child.name != boss_room_name:
			var parts := child.name.split("_")
			if parts.size() >= 3 and parts[1].is_valid_int() and parts[2].is_valid_int():
				var coords := Vector2i(int(parts[1]), int(parts[2]))
				var old_theme := child.get_node_or_null("RoomWinterTheme")
				if old_theme != null:
					old_theme.queue_free()
				var theme_node := WinterThemesScript.new()
				theme_node.name = "RoomWinterTheme"
				child.add_child(theme_node)
				theme_node.build_theme_for_room(child as Node2D, coords, grid_coords.size())


func _build_map_boundaries_and_exits() -> void:
	var old_exits := get_node_or_null("Exits")
	if old_exits != null:
		old_exits.queue_free()

	var room_set: Dictionary = {}
	for coords in grid_coords:
		room_set[coords] = true

	var wall_thickness := 32.0
	var door_width := 120.0

	for coords in grid_coords:
		var room := _find_room_node(coords)
		if room == null:
			continue

		var old_bounds := room.get_node_or_null("AutoBounds")
		if old_bounds != null:
			old_bounds.queue_free()

		var bounds := Node2D.new()
		bounds.name = "AutoBounds"
		room.add_child(bounds)

		var wall_body := StaticBody2D.new()
		wall_body.name = "Walls"
		bounds.add_child(wall_body)

		var has_left := room_set.has(coords + Vector2i(-1, 0))
		var has_right := room_set.has(coords + Vector2i(1, 0))
		var has_up := room_set.has(coords + Vector2i(0, -1))
		var has_down := room_set.has(coords + Vector2i(0, 1))

		_add_horizontal_wall(wall_body, 0.0, room_size.x, wall_thickness, has_up, door_width)
		_add_horizontal_wall(wall_body, room_size.y - wall_thickness, room_size.x, wall_thickness, has_down, door_width)
		_add_vertical_wall(wall_body, 0.0, room_size.y, wall_thickness, has_left, door_width)
		_add_vertical_wall(wall_body, room_size.x - wall_thickness, room_size.y, wall_thickness, has_right, door_width)

		if has_left:
			_add_exit_trigger(bounds, Rect2(0.0, (room_size.y - door_width) * 0.5, 20.0, door_width), Vector2i(-1, 0))
		if has_right:
			_add_exit_trigger(bounds, Rect2(room_size.x - 20.0, (room_size.y - door_width) * 0.5, 20.0, door_width), Vector2i(1, 0))
		if has_up:
			_add_exit_trigger(bounds, Rect2((room_size.x - door_width) * 0.5, 0.0, door_width, 20.0), Vector2i(0, -1))
		if has_down:
			_add_exit_trigger(bounds, Rect2((room_size.x - door_width) * 0.5, room_size.y - 20.0, door_width, 20.0), Vector2i(0, 1))


func _add_horizontal_wall(parent: StaticBody2D, top: float, width: float, thickness: float, has_gap: bool, gap_width: float) -> void:
	if not has_gap:
		_add_wall_rect(parent, Rect2(0.0, top, width, thickness))
		return
	var seg := (width - gap_width) * 0.5
	_add_wall_rect(parent, Rect2(0.0, top, seg, thickness))
	_add_wall_rect(parent, Rect2(seg + gap_width, top, seg, thickness))


func _add_vertical_wall(parent: StaticBody2D, left: float, height: float, thickness: float, has_gap: bool, gap_width: float) -> void:
	if not has_gap:
		_add_wall_rect(parent, Rect2(left, 0.0, thickness, height))
		return
	var seg := (height - gap_width) * 0.5
	_add_wall_rect(parent, Rect2(left, 0.0, thickness, seg))
	_add_wall_rect(parent, Rect2(left, seg + gap_width, thickness, seg))


func _add_wall_rect(parent: StaticBody2D, rect: Rect2) -> void:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	cs.shape = sh
	cs.position = rect.position + rect.size * 0.5
	parent.add_child(cs)


func _add_exit_trigger(parent: Node2D, rect: Rect2, offset: Vector2i) -> void:
	var area := Area2D.new()
	area.position = rect.position + rect.size * 0.5
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	cs.shape = sh
	area.add_child(cs)
	area.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			move_to_room_offset(offset)
	)
	parent.add_child(area)


func _find_player() -> CharacterBody2D:
	if has_node("Player") and get_node("Player") is CharacterBody2D:
		return get_node("Player") as CharacterBody2D
	return _find_first_character_body(self)


func _find_first_character_body(root: Node) -> CharacterBody2D:
	for child in root.get_children():
		if child is CharacterBody2D:
			return child as CharacterBody2D
		var nested: CharacterBody2D = _find_first_character_body(child)
		if nested != null:
			return nested
	return null


func _find_camera() -> Camera2D:
	if has_node("Camera2D") and get_node("Camera2D") is Camera2D:
		return get_node("Camera2D") as Camera2D
	return _find_first_camera(self)


func _find_first_camera(root: Node) -> Camera2D:
	for child in root.get_children():
		if child is Camera2D:
			return child as Camera2D
		var nested: Camera2D = _find_first_camera(child)
		if nested != null:
			return nested
	return null


func _get_room_origin(coords: Vector2i) -> Vector2:
	return Vector2(coords) * room_size


func _get_room_center(coords: Vector2i) -> Vector2:
	return _get_room_origin(coords) + room_size * 0.5


func _get_spawn_position_for_entry(coords: Vector2i, entered_from_side: Vector2i) -> Vector2:
	var marker: Marker2D = _find_entry_marker(coords, entered_from_side)
	if marker != null:
		return marker.global_position

	var origin: Vector2 = _get_room_origin(coords)
	var center: Vector2 = _get_room_center(coords)

	if entered_from_side.x < 0:
		return Vector2(origin.x + spawn_margin, center.y)
	elif entered_from_side.x > 0:
		return Vector2(origin.x + room_size.x - spawn_margin, center.y)
	elif entered_from_side.y < 0:
		return Vector2(center.x, origin.y + spawn_margin)
	elif entered_from_side.y > 0:
		return Vector2(center.x, origin.y + room_size.y - spawn_margin)

	return center


func _find_entry_marker(coords: Vector2i, entered_from_side: Vector2i) -> Marker2D:
	var marker_name: String = _get_marker_name_for_side(entered_from_side)
	if marker_name.is_empty():
		return null

	var target_lower := ("room_%d_%d" % [coords.x, coords.y]).to_lower()
	var room_node: Node = _find_room_recursive(self, target_lower)
	if room_node == null:
		return null

	return _find_marker_recursive(room_node, marker_name)


func _get_marker_name_for_side(side: Vector2i) -> String:
	if side == Vector2i(-1, 0):
		return "SpawnFromLeft"
	elif side == Vector2i(1, 0):
		return "SpawnFromRight"
	elif side == Vector2i(0, -1):
		return "SpawnFromTop"
	elif side == Vector2i(0, 1):
		return "SpawnFromBottom"
	return ""


func _find_marker_recursive(node: Node, target_name: String) -> Marker2D:
	for child in node.get_children():
		if child is Marker2D and child.name == target_name:
			return child as Marker2D
		var found: Marker2D = _find_marker_recursive(child, target_name)
		if found != null:
			return found
	return null
