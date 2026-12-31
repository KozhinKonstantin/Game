extends Area2D
## Пуля игрока/врага. direction задаётся спавнером.

@export var speed := 320.0
@export var damage := 3.4
@export var lifetime := 2.0
@export var friendly := true          # false => вражеский пуль, слой 2
var direction := Vector2.RIGHT

func _ready() -> void:
	collision_layer = 1 if friendly else 2   # разделение слоёв: враги не ловят свои пули
	body_entered.connect(_on_hit)          # враги — CharacterBody2D
	area_entered.connect(_on_hit_area)     # стены — Area2D в группе "walls"
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta

func _on_hit(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()

func _on_hit_area(area: Area2D) -> void:
	if area.is_in_group("walls"):
		queue_free()
