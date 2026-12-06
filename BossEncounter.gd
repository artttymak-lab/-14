extends Node
class_name BossEncounter

@export var boss_scene: PackedScene
@export var boss_room: Vector2i = Vector2i.ZERO
@export var require_all_keys: bool = true
@export var wall_thickness: float = 48.0
@export var victory_delay: float = 1.8
@export var main_menu_path: String = "res://main_menu.tscn"

var _level: Node
var _hud: BossHud
var _keys_ready: bool = false
var _boss: MouseKing = null
var _finished: bool = false


func _ready() -> void:
	_level = get_parent()

	_hud = BossHud.new()
	_hud.main_menu_path = main_menu_path
	add_child(_hud)

	if _level != null and _level.has_signal("all_keys_collected"):
		if not _level.is_connected("all_keys_collected", _on_all_keys_collected):
			_level.connect("all_keys_collected", _on_all_keys_collected)
	_keys_ready = not require_all_keys


func _process(_delta: float) -> void:
	if _boss != null or _finished or not _keys_ready or _level == null:
		return
	if bool(_level.get("is_transitioning")):
		return
	if _level.get("current_room") != boss_room:
		return
	_spawn_boss()


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F9:
			_keys_ready = true


func _on_all_keys_collected() -> void:
	_keys_ready = true
	_hud.show_banner(Loc.t("keys_done"), 4.0)


func _spawn_boss() -> void:
	var player := _level.get("player") as Node2D
	if player == null:
		return

	var room_size: Vector2 = _level.get("room_size")
	var origin := Vector2(boss_room) * room_size
	var wall := Vector2(wall_thickness, wall_thickness)
	var inner := Rect2(origin + wall, room_size - wall * 2.0)
	var spawn_pos := origin + room_size * 0.5 + Vector2(0.0, -room_size.y * 0.22)

	var boss: MouseKing = null
	if boss_scene != null:
		boss = boss_scene.instantiate() as MouseKing
	if boss == null:
		boss = MouseKing.new()

	_level.add_child(boss)
	boss.setup_arena(inner, spawn_pos)
	boss.defeated.connect(_on_boss_defeated)
	_hud.bind_boss(boss)
	_hud.show_banner(Loc.t("boss_awakens"))
	boss.start_fight(player)
	_boss = boss


func _on_boss_defeated(_boss_ref: MouseKing) -> void:
	_finished = true
	await get_tree().create_timer(victory_delay).timeout
	if is_instance_valid(_hud):
		_hud.show_victory()
