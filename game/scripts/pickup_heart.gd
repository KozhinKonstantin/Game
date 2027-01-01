extends Area2D
## Подбираемое сердце: +2 половинки HP при касании игрока.

@export var heal_amount := 2

func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = Layers.PLAYER
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Sfx.play("heal", 0.03)
		GameState.heal(heal_amount)
		queue_free()