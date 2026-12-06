extends Node

const CONFIG_PATH: String = "user://settings.cfg"

const BUS_MASTER: String = "Master"
const BUS_MUSIC: String = "Music"
const BUS_SFX: String = "SFX"

# Действия, которые можно переназначить в меню настроек
# Если каких-то имён ещё нет в InputMap, менеджер создаст их автоматически
const REBINDABLE_ACTIONS: Array[String] = [
	"move_left",
	"move_right",
	"move_up",
	"move_down"
]

const DEFAULT_KEYS: Dictionary = {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_up": KEY_W,
	"move_down": KEY_S
}

# Пресеты разрешений / пропорций (включая 16:9)
const RESOLUTION_PRESETS: Array[Dictionary] = [
	{"label": "1152x648 (16:9)", "size": Vector2i(1152, 648)},
	{"label": "1280x720 (16:9)", "size": Vector2i(1280, 720)},
	{"label": "1600x900 (16:9)", "size": Vector2i(1600, 900)},
	{"label": "1920x1080 (16:9)", "size": Vector2i(1920, 1080)},
	{"label": "1280x800 (16:10)", "size": Vector2i(1280, 800)}
]

var master_volume: float = 0.8
var music_volume: float = 0.8
var sfx_volume: float = 0.8
var window_mode: int = 0 # 0 = Оконный, 1 = Без рамки, 2 = Полноэкранный
var resolution_index: int = 0
var vsync_enabled: bool = true


func _ready() -> void:
	_ensure_buses_exist()
	_ensure_default_actions()
	load_and_apply()


func _ensure_buses_exist() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)


func _ensure_default_actions() -> void:
	for action_name in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty() and DEFAULT_KEYS.has(action_name):
			var ev := InputEventKey.new()
			ev.keycode = DEFAULT_KEYS[action_name]
			ev.physical_keycode = DEFAULT_KEYS[action_name]
			InputMap.action_add_event(action_name, ev)


func set_bus_volume_linear(bus_name: String, value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	match bus_name:
		BUS_MASTER:
			master_volume = clamped
		BUS_MUSIC:
			music_volume = clamped
		BUS_SFX:
			sfx_volume = clamped

	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx != -1:
		if clamped <= 0.0001:
			AudioServer.set_bus_mute(bus_idx, true)
		else:
			AudioServer.set_bus_mute(bus_idx, false)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))


func get_bus_volume_linear(bus_name: String) -> float:
	match bus_name:
		BUS_MASTER:
			return master_volume
		BUS_MUSIC:
			return music_volume
		BUS_SFX:
			return sfx_volume
	return 1.0


func apply_display_settings() -> void:
	match window_mode:
		0: # Оконный
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		1: # Без рамки
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		2: # Полноэкранный
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	if window_mode != 2 and resolution_index >= 0 and resolution_index < RESOLUTION_PRESETS.size():
		var target_size: Vector2i = RESOLUTION_PRESETS[resolution_index]["size"]
		DisplayServer.window_set_size(target_size)
		_center_window_on_screen(target_size)

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)


func _center_window_on_screen(win_size: Vector2i) -> void:
	var screen_idx := DisplayServer.window_get_current_screen()
	var screen_pos := DisplayServer.screen_get_position(screen_idx)
	var screen_size := DisplayServer.screen_get_size(screen_idx)
	var offset := Vector2i(
		maxi(0, int((screen_size.x - win_size.x) / 2.0)),
		maxi(0, int((screen_size.y - win_size.y) / 2.0))
	)
	DisplayServer.window_set_position(screen_pos + offset)

	if window_mode != 2 and resolution_index >= 0 and resolution_index < RESOLUTION_PRESETS.size():
		var target_size: Vector2i = RESOLUTION_PRESETS[resolution_index]["size"]
		DisplayServer.window_set_size(target_size)

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)


func rebind_action_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	InputMap.action_add_event(action_name, ev)


func get_action_key_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "Не задано"
	var events := InputMap.action_get_events(action_name)
	for ev in events:
		if ev is InputEventKey:
			var key_ev := ev as InputEventKey
			var code := key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
			if code != KEY_NONE:
				return OS.get_keycode_string(code)
	return "Не задано"


func reset_to_defaults() -> void:
	master_volume = 0.8
	music_volume = 0.8
	sfx_volume = 0.8
	window_mode = 0
	resolution_index = 0
	vsync_enabled = true

	for action_name in REBINDABLE_ACTIONS:
		if DEFAULT_KEYS.has(action_name):
			rebind_action_key(action_name, DEFAULT_KEYS[action_name])

	apply_all()
	save_settings()


func apply_all() -> void:
	set_bus_volume_linear(BUS_MASTER, master_volume)
	set_bus_volume_linear(BUS_MUSIC, music_volume)
	set_bus_volume_linear(BUS_SFX, sfx_volume)
	apply_display_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)

	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution_index", resolution_index)
	cfg.set_value("display", "vsync", vsync_enabled)

	for action_name in REBINDABLE_ACTIONS:
		var events := InputMap.action_get_events(action_name)
		for ev in events:
			if ev is InputEventKey:
				var key_ev := ev as InputEventKey
				var code := key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
				cfg.set_value("controls", action_name, int(code))
				break

	cfg.save(CONFIG_PATH)


func load_and_apply() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(CONFIG_PATH)
	if err == OK:
		master_volume = float(cfg.get_value("audio", "master", 0.8))
		music_volume = float(cfg.get_value("audio", "music", 0.8))
		sfx_volume = float(cfg.get_value("audio", "sfx", 0.8))

		window_mode = int(cfg.get_value("display", "window_mode", 0))
		resolution_index = int(cfg.get_value("display", "resolution_index", 0))
		vsync_enabled = bool(cfg.get_value("display", "vsync", true))

		for action_name in REBINDABLE_ACTIONS:
			if cfg.has_section_key("controls", action_name):
				var saved_code := int(cfg.get_value("controls", action_name, KEY_NONE))
				if saved_code != KEY_NONE:
					rebind_action_key(action_name, saved_code as Key)

	apply_all()
