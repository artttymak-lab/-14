extends Area2D
class_name BossProjectile

var direction: Vector2 = Vector2.RIGHT
var speed: float = 300.0
var damage: int = 1
var lifetime: float = 5.0
var radius: float = 12.0
var color: Color = Color(1.0, 0.82, 0.25)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0xFFFFFFFF & ~(1 << 1)
	monitoring = true
	monitorable = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)
	z_index = 50
	queue_redraw()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.55, Color(1.0, 1.0, 1.0, 0.9))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		if body.has_method("take_freeze_damage"):
			body.take_freeze_damage(damage)
		queue_free()
	elif not body.is_in_group("enemies"):
		queue_free()
