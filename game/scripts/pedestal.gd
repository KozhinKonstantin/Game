extends Area2D
## Пьедестал с предметом в сокровищнице: при касании игрока предмет
## применяется к статам забега, пьедестал исчезает.

@export var item: ItemData

func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = Layers.PLAYER
	body_entered.connect(_on_body_entered)
	if item != null:
		var label := Label.new()
		label.text = item.title
		label.position = Vector2(-60, -46)
		label.size = Vector2(120, 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", Color("efe6d0"))
		add_child(label)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and item != null:
		Sfx.play("pickup", 0.03)
		GameState.apply_item(item)
		GameState.mark_pedestal_taken(GameState.current_cell)
		queue_free()