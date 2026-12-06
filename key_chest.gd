extends Area2D
class_name KeyChest

signal unlocked
signal key_collected(chest: KeyChest)

@export var key_id: String = "key_0"
@export var closed_texture: Texture2D = preload("res://Sprite-0003.png")
@export var open_texture: Texture2D = preload("res://Sprite-0004.png")
@export var pickup_radius: float = 64.0
@export var sprite_scale: Vector2 = Vector2.ONE
@export var label_font_size: int = 16
@export var flavor_index: int = -1

const LABEL_WIDTH := 200.0
const LABEL_HEIGHT := 24.0
const LABEL_GAP := 8.0

var is_unlocked := false
var is_collected := false

var _sprite: Sprite2D
var _label: Label
var _player: Node2D
var _label_tween: Tween


func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_layer = 0
	collision_mask = 0xFFFFFFFF

	_setup_visuals_and_collision()
	body_entered.connect(_on_body_entered)
	_update_visual()


func _setup_visuals_and_collision() -> void:
	_sprite = get_node_or_null("ChestSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "ChestSprite"
		_sprite.scale = sprite_scale
		add_child(_sprite)
	_sprite.z_index = 5

	var old_anim := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if old_anim != null:
		old_anim.visible = false

	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	if shape_node.shape == null:
		var circle := CircleShape2D.new()
		circle.radius = pickup_radius
		shape_node.shape = circle
	shape_node.disabled = false

	_label = get_node_or_null("Label") as Label
	if _label == null:
		_label = Label.new()
		_label.name = "Label"
		add_child(_label)
	_label.z_index = 10
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.add_theme_font_size_override("font_size", label_font_size)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.custom_minimum_size = Vector2(LABEL_WIDTH, LABEL_HEIGHT)
	_label.size = Vector2(LABEL_WIDTH, LABEL_HEIGHT)
	_place_label()

	_setup_solid_body()


func _place_label() -> void:
	var top_y := -24.0
	if closed_texture != null and _sprite != null:
		top_y = -(closed_texture.get_height() * absf(_sprite.scale.y)) * 0.5
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape is RectangleShape2D:
		top_y = minf(top_y, shape_node.position.y - (shape_node.shape as RectangleShape2D).size.y * 0.5)
	_label.position = Vector2(-LABEL_WIDTH * 0.5, top_y - LABEL_HEIGHT - LABEL_GAP)


func _setup_solid_body() -> void:
	if get_node_or_null("SolidBody") != null:
		return

	var body := StaticBody2D.new()
	body.name = "SolidBody"
	body.collision_layer = 1
	body.collision_mask = 0

	var size := Vector2(48.0, 40.0)
	if closed_texture != null and _sprite != null:
		size = Vector2(
			closed_texture.get_width() * absf(_sprite.scale.x),
			closed_texture.get_height() * absf(_sprite.scale.y)
		) * 0.8

	var rect := RectangleShape2D.new()
	rect.size = size
	var cs := CollisionShape2D.new()
	cs.shape = rect
	body.add_child(cs)
	add_child(body)


func _find_player() -> Node2D:
	if _player != null and is_instance_valid(_player):
		return _player
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node2D:
		_player = players[0] as Node2D
	return _player


func _process(_delta: float) -> void:
	if not is_unlocked or is_collected:
		return
	var p := _find_player()
	if p != null and global_position.distance_to(p.global_position) <= pickup_radius:
		_collect_key()


func set_locked(locked: bool) -> void:
	if is_collected:
		return
	var was_unlocked := is_unlocked
	is_unlocked = not locked
	_update_visual()
	if is_unlocked and not was_unlocked:
		if has_node("/root/SoundManager"):
			SoundManager.play_sfx("chest_unlock")
		unlocked.emit()


func unlock_chest() -> void:
	if is_unlocked or is_collected:
		return
	is_unlocked = true
	_update_visual()
	if has_node("/root/SoundManager"):
		SoundManager.play_sfx("chest_unlock")
	unlocked.emit()


func _on_body_entered(body: Node) -> void:
	if not is_unlocked or is_collected:
		return
	if body.is_in_group("player"):
		_collect_key()


func _collect_key() -> void:
	if is_collected:
		return
	is_collected = true
	is_unlocked = true
	_update_visual()
	set_process(false)
	if has_node("/root/SoundManager"):
		SoundManager.play_sfx("key_pickup")
	key_collected.emit(self)


func _update_visual() -> void:
	if _sprite != null:
		_sprite.texture = open_texture if (is_unlocked or is_collected) else closed_texture
		if is_collected:
			_sprite.modulate = Color(0.75, 0.75, 0.75, 0.9)
		elif is_unlocked:
			_sprite.modulate = Color(1.0, 0.96, 0.65)
		else:
			_sprite.modulate = Color(0.8, 0.8, 0.85)

	if _label == null:
		return

	if _label_tween != null and _label_tween.is_valid():
		_label_tween.kill()
	_label.modulate.a = 1.0
	_label.visible = true

	var lang := "ru"
	if has_node("/root/GameProgress"):
		lang = GameProgress.current_lang

	if is_collected:
		var text := "Ключ взят"
		if lang == "en":
			text = "Key taken"
		elif lang == "kk":
			text = "Кілт алынды"
		if has_node("/root/GameProgress"):
			var flavor := GameProgress.key_name(flavor_index)
			if not flavor.is_empty():
				text += " · " + flavor
		_label.text = text
		_label_tween = create_tween()
		_label_tween.tween_interval(1.4)
		_label_tween.tween_property(_label, "modulate:a", 0.0, 0.6)
		_label_tween.tween_callback(func() -> void: _label.visible = false)
	elif is_unlocked:
		if lang == "en":
			_label.text = "Grab the key!"
		elif lang == "kk":
			_label.text = "Кілтті ал!"
		else:
			_label.text = "Забери ключ!"
	else:
		if lang == "en":
			_label.text = "Locked: defeat the mice"
		elif lang == "kk":
			_label.text = "Жабық: тышқандарды жең"
		else:
			_label.text = "Заперто: одолей мышей"
