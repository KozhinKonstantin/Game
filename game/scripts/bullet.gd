extends Area2D
## Пуля игрока/врага. direction задаётся спавнером.
## Слои разводят цели: своя пуля бьёт только чужих и стены.

@export var speed := 320.0
@export var damage := 3.4
@export var lifetime := 2.0
@export var friendly := true          # false => вражеский пуль
var direction := Vector2.RIGHT

func _ready() -> void:
	if friendly:
		collision_layer = Layers.PLAYER_BULLET
		collision_mask = Layers.ENEMY | Layers.WALL
		add_to_group("player_bullets")
	else:
		collision_layer = Layers.ENEMY_BULLET
		collision_mask = Layers.PLAYER | Layers.WALL
		add_to_group("enemy_bullets")
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("walls"):
		queue_free()
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()
