extends Area2D
class_name Snowball

@export var speed: float = 760.0
@export var damage: int = 1
@export var lifetime: float = 2.5
@export var hit_check_radius: float = 30.0

var direction: Vector2 = Vector2.RIGHT
var shooter: Node = null
var homing_target: Node2D = null

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")


func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_mask = 0xFFFFFFFF
	z_index = 10

	if get_node_or_null("CollisionShape2D") == null:
		var cs := CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		var shape := CircleShape2D.new()
		shape.radius = 12.0
		cs.shape = shape
		add_child(cs)

	if sprite == null and get_node_or_null("AnimatedSprite2D") == null and get_node_or_null("SnowballFallback") == null:
		var vis := Polygon2D.new()
		vis.name = "SnowballFallback"
		vis.color = Color(0.95, 0.99, 1.0, 1.0)
		var pts := PackedVector2Array()
		for i in range(10):
			var a := TAU * float(i) / 10.0
			pts.append(Vector2(cos(a), sin(a)) * 8.0)
		vis.polygon = pts
		add_child(vis)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)

	rotation = direction.angle()
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _refresh_target_if_needed() -> void:
	if is_instance_valid(homing_target):
		if "is_dead" in homing_target and bool(homing_target.is_dead):
			homing_target = null
		else:
			return

	var best: Node2D = null
	var best_d: float = 1200.0
	for item in get_tree().get_nodes_in_group("enemies"):
		var enemy := item as Node2D
		if not is_instance_valid(enemy) or enemy == shooter:
			continue
		if not enemy.has_method("take_snowball_damage"):
			continue
		if "is_dead" in enemy and bool(enemy.is_dead):
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d < best_d:
			best_d = d
			best = enemy
	homing_target = best


func _physics_process(delta: float) -> void:
	_refresh_target_if_needed()

	if is_instance_valid(homing_target):
		var to_target := homing_target.global_position - global_position
		if to_target.length() <= hit_check_radius:
			_hit_target(homing_target)
			return
		if to_target.length_squared() > 0.001:
			direction = direction.lerp(to_target.normalized(), clampf(18.0 * delta, 0.0, 1.0)).normalized()

	if direction.length_squared() < 0.001:
		direction = Vector2.RIGHT

	rotation = direction.angle()
	position += direction.normalized() * speed * delta


func _hit_target(target: Node) -> void:
	if target == null or target == shooter or not is_instance_valid(target):
		return
	if target.has_method("take_snowball_damage"):
		target.take_snowball_damage(damage)
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter:
		return

	if body.has_method("take_snowball_damage"):
		_hit_target(body)
		return

	if body is StaticBody2D:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	var target: Node = area.get_parent()
	if target != null and target != shooter and target.has_method("take_snowball_damage"):
		_hit_target(target)
