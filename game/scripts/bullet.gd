extends Area2D
## Пуля игрока/врага. direction задаётся спавнером.
## Слои разводят цели: своя пуля бьёт только чужих и стены.

@export var speed := 320.0
@export var damage := 3.4
@export var lifetime := 2.0
@export var friendly := true          # false => вражеский пуль
@export var piercing := false         # прошивает врагов насквозь (не бьёт стены)
var direction := Vector2.RIGHT
var _hit_bodies: Array = []           # прошиваемая пуля не бьёт одну цель дважды
var _sprite: Sprite2D
var _time := 0.0

const PLAYER_BULLET_COLOR := Color("fff2c0")   # тёплое жёлтое: «наша» пуля
const ENEMY_BULLET_COLOR := Color("ff5a3c")    # красно-оранжевое: «чужая» пуля
const ENEMY_BULLET_SCALE := 1.5                # вражеская пуля крупнее — её видно

func _ready() -> void:
	if friendly:
		collision_layer = Layers.PLAYER_BULLET
		collision_mask = Layers.ENEMY | Layers.WALL
		add_to_group("player_bullets")
	else:
		collision_layer = Layers.ENEMY_BULLET
		collision_mask = Layers.PLAYER | Layers.WALL
		add_to_group("enemy_bullets")
	# визуальное различение: вражеские пули красные, крупнее и пульсируют
	_sprite = get_node_or_null("Sprite") as Sprite2D
	if _sprite != null:
		if friendly:
			_sprite.modulate = PLAYER_BULLET_COLOR
		else:
			_sprite.modulate = ENEMY_BULLET_COLOR
			_sprite.scale = Vector2.ONE * ENEMY_BULLET_SCALE
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	# вражеская пуля пульсирует — читается как «опасность» на фоне наших выстрелов
	if not friendly and _sprite != null:
		_time += delta
		_sprite.scale = Vector2.ONE * (ENEMY_BULLET_SCALE + 0.3 * sin(_time * 18.0))

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("destructibles"):
		body.take_damage(damage)
		queue_free()
		return
	if body.is_in_group("walls"):
		queue_free()
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
		# отбрасывание цели по направлению пули (game feel)
		if body.has_method("knockback"):
			body.knockback(direction)
		if piercing and body not in _hit_bodies:
			_hit_bodies.append(body)   # прошивающая пуля летит дальше
			return
	queue_free()
