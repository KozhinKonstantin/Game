extends CharacterBody2D
## Враг-«жук»: идёт к игроку, таранит. take_damage + white-flash при попадании.

@export var hp := 6.0
@export var speed := 55.0
@export var contact_damage := 1.0     # урон при касании игрока (половинки сердец)
@onready var sprite: Node2D = get_node_or_null("AnimatedSprite2D") if has_node("AnimatedSprite2D") else get_node_or_null("Sprite")

var _player: Node2D

func _ready() -> void:
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")

func _physics_process(_delta: float) -> void:
	if is_instance_valid(_player):
		velocity = global_position.direction_to(_player.global_position) * speed
		move_and_slide()
		if sprite is Sprite2D or sprite is AnimatedSprite2D:
			sprite.flip_h = velocity.x < 0
		# контактный урон: жук таранит, игрок получает урон с i-frames
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if col.get_collider() == _player and _player.has_method("take_damage"):
				_player.take_damage(contact_damage)
				break

func take_damage(dmg: float) -> void:
	hp -= dmg
	_flash()
	if hp <= 0.0:
		# сюда: дроп hearts/ключей по шансу
		queue_free()

func _flash() -> void:
	if sprite == null:
		return
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = m
	sprite.modulate = Color(3, 3, 3)      # пересвет = белый флеш
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, 0.1)
