extends CharacterBody2D
## Враг-«паук»: держит дистанцию и плюётся кислотой в игрока.
## Стреляет вражеской пулей (friendly=false), которая бьёт игрока.

@export var hp := 5.0
@export var speed := 45.0
@export var keep_distance := 120.0     # дистанция, которую держит
@export var shoot_interval := 2.2
@export var contact_damage := 1.0
@export var aggro_delay := 1.2        # пауза после входа игрока в комнату, сек
@onready var sprite: Node2D = get_node_or_null("Sprite")

const BULLET_SCENE := preload("res://scenes/bullet.tscn")
const HEART_SCENE := preload("res://scenes/heart.tscn")

var _player: Node2D
var _shoot_timer := 1.0               # первый выстрел не сразу после пробуждения
var _aggro_timer := 0.0
var _kb := Vector2.ZERO               # импульс отбрасывания от пуль (затухает)

func knockback(dir: Vector2, force := 120.0) -> void:
	## Вызов из bullet.gd: короткий толчок в направлении пули.
	_kb = dir * force

func _ready() -> void:
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")
	_aggro_timer = aggro_delay

func _physics_process(delta: float) -> void:
	# «пробуждение»: паук не двигается и не стреляет первое время
	if _aggro_timer > 0.0:
		_aggro_timer -= delta
		velocity = Vector2.ZERO
		scale = Vector2.ONE * (1.0 + 0.08 * sin(_aggro_timer * 12.0))
		return
	scale = Vector2.ONE
	# отбрасывание от попаданий: затухающий импульс поверх движения
	velocity = _kb
	_kb = _kb.move_toward(Vector2.ZERO, 650.0 * delta)
	if not is_instance_valid(_player):
		move_and_slide()
		return
	var to_player := global_position.direction_to(_player.global_position)
	var dist := global_position.distance_to(_player.global_position)

	# держим дистанцию: ближе — отступаем, дальше — приближаемся
	if dist < keep_distance - 20.0:
		velocity += -to_player * speed
	elif dist > keep_distance + 20.0:
		velocity += to_player * speed
	move_and_slide()
	if sprite is Sprite2D or sprite is AnimatedSprite2D:
		sprite.flip_h = to_player.x < 0

	# стрельба
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = shoot_interval
		_shoot(to_player)

func _shoot(dir: Vector2) -> void:
	if BULLET_SCENE == null:
		return
	var b := BULLET_SCENE.instantiate()
	b.global_position = global_position + dir * 12.0
	b.direction = dir
	b.friendly = false          # вражеская пуля
	b.damage = 1.0
	b.speed = 150.0             # медленнее пуль игрока: успеть среагировать и уйти
	b.lifetime = 3.0
	get_parent().add_child(b)
	Sfx.play("spit", 0.12)

func take_damage(dmg: float) -> void:
	hp -= dmg
	_flash()
	_show_damage_number(dmg)
	Sfx.play("enemy_hit")
	if hp <= 0.0:
		Sfx.play("enemy_die")
		_die()

func _show_damage_number(dmg: float) -> void:
	if get_parent() != null and get_parent().has_method("show_damage_number"):
		get_parent().show_damage_number(global_position, dmg)

func _die() -> void:
	if get_parent() != null and get_parent().has_method("_on_enemy_died_blood"):
		get_parent()._on_enemy_died_blood(global_position)
	if get_parent() != null and get_parent().has_method("shake_camera"):
		get_parent().shake_camera(2.5)
	if randf() < 0.2:
		var heart := HEART_SCENE.instantiate()
		heart.global_position = global_position
		get_parent().add_child(heart)
	queue_free()

func _flash() -> void:
	if sprite == null:
		return
	if sprite.material == null:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sprite.material = m
	sprite.modulate = Color(3, 3, 3)
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, 0.1)