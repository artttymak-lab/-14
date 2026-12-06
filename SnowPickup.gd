extends Area2D
class_name SnowPickup

signal collected(pickup: SnowPickup, amount: int)

const DEFAULT_PICKUP_TEX := preload("res://Sprite-0001.png")

@export var amount: int = 1
@export var pickup_radius: float = 54.0
@export var pickup_texture: Texture2D
@export var show_prompt_when_near: bool = true

var _player_in_range: Node2D = null
var _collected: bool = false
var _prompt_label: Label = null


func _ready() -> void:
	add_to_group("snow_pickups")
	z_index = 5

	set_deferred("monitoring", true)
	set_deferred("monitorable", true)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	call_deferred("_setup_visuals_and_collision")


func _setup_visuals_and_collision() -> void:
	if not is_inside_tree():
		return

	if get_node_or_null("CollisionShape2D") == null:
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = pickup_radius
		cs.shape = shape
		add_child(cs)

	if get_node_or_null("GlowBack") == null:
		var glow := Polygon2D.new()
		glow.name = "GlowBack"
		glow.color = Color(0.55, 0.88, 1.0, 0.25)
		glow.z_index = -1
		var glow_pts := PackedVector2Array()
		for i in range(16):
			var angle := TAU * float(i) / 16.0
			glow_pts.append(Vector2(cos(angle), sin(angle)) * 18.0)
		glow.polygon = glow_pts
		add_child(glow)

	var tex_to_use: Texture2D = pickup_texture if pickup_texture != null else DEFAULT_PICKUP_TEX
	var sprite := get_node_or_null("Sprite2D") as Sprite2D
	if tex_to_use != null:
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = "Sprite2D"
			add_child(sprite)
		sprite.texture = tex_to_use
		sprite.visible = true
	elif sprite != null and sprite.texture != null:
		sprite.visible = true
	elif get_node_or_null("AnimatedSprite2D") == null and get_node_or_null("SnowVisual") == null:
		var visual := Polygon2D.new()
		visual.name = "SnowVisual"
		visual.color = Color(0.92, 0.99, 1.0, 1.0)
		var pts := PackedVector2Array()
		for i in range(12):
			var angle := TAU * float(i) / 12.0
			pts.append(Vector2(cos(angle), sin(angle)) * 10.0)
		visual.polygon = pts
		add_child(visual)

	if show_prompt_when_near and _prompt_label == null:
		_prompt_label = Label.new()
		_prompt_label.name = "PickupPrompt"
		_prompt_label.text = "[E]"
		_prompt_label.position = Vector2(-10.0, -34.0)
		_prompt_label.modulate = Color(1.0, 1.0, 1.0, 0.95)
		_prompt_label.visible = false
		add_child(_prompt_label)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.has_method("add_snowballs"):
		_player_in_range = body


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null


func _process(_delta: float) -> void:
	if _collected:
		return

	var target: Node2D = _find_nearby_player()
	if _prompt_label != null:
		_prompt_label.visible = show_prompt_when_near and (target != null)

	if target == null:
		return

	var wants_pickup := Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_F)
	if wants_pickup and target.has_method("add_snowballs"):
		_collected = true
		target.add_snowballs(amount)
		collected.emit(self, amount)
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		call_deferred("queue_free")


func _find_nearby_player() -> Node2D:
	if is_instance_valid(_player_in_range):
		if global_position.distance_to(_player_in_range.global_position) <= pickup_radius + 28.0:
			return _player_in_range

	var players := get_tree().get_nodes_in_group("player")
	for item in players:
		var p := item as Node2D
		if is_instance_valid(p) and global_position.distance_to(p.global_position) <= pickup_radius + 20.0:
			return p

	return null
