extends CharacterBody2D
## Враг-«муха»: летит к игроку по синусоиде, задевает касанием.
## Слабее жука (hp 3), но быстрее и непредсказуемее.

@export var hp := 3.0
@export var speed := 90.0
@export var wave_amplitude := 60.0   # амплитуда синусоиды, px/сек
@export var wave_frequency := 4.0    # частота колебаний, рад/сек
@export var contact_damage := 1.0
@export var heart_drop_chance := 0.2
@export var aggro_delay := 1.2        # пауза после входа игрока в комнату, сек
@onready var sprite: Node2D = get_node_or_null("Sprite")

const HEART_SCENE := preload("res://scenes/heart.tscn")

var _player: Node2D
var _time := 0.0
var _aggro_timer := 0.0
var _kb := Vector2.ZERO            # импульс отбрасывания от пуль (затухает)

func knockback(dir: Vector2, force := 150.0) -> void:
	## Вызов из bullet.gd: короткий толчок в направлении пули.
	_kb = dir * force

func _ready() -> void:
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player")
	_aggro_timer = aggro_delay

func _physics_process(delta: float) -> void:
	# «пробуждение»: враг не действует первое время, чтобы игрок успел сориентироваться
	if _aggro_timer > 0.0:
		_aggro_timer -= delta
		velocity = Vector2.ZERO
		scale = Vector2.ONE * (1.0 + 0.08 * sin(_aggro_timer * 12.0))
		return
	scale = Vector2.ONE
	# отбрасывание от попаданий: затухающий импульс поверх движения
	velocity = _kb
	_kb = _kb.move_toward(Vector2.ZERO, 800.0 * delta)
	if not is_instance_valid(_player):
		move_and_slide()
		return
	_time += delta
	var to_player := global_position.direction_to(_player.global_position)
	# перпендикуляр к направлению полёта — вдоль него колеблемся
	var perp := Vector2(-to_player.y, to_player.x)
	velocity += to_player * speed + perp * sin(_time * wave_frequency) * wave_amplitude
	move_and_slide()
	if sprite is Sprite2D or sprite is AnimatedSprite2D:
		sprite.flip_h = velocity.x < 0
	# контактный урон
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_collider() == _player and _player.has_method("take_damage"):
			_player.take_damage(contact_damage)
			break

func take_damage(dmg: float) -> void:
	hp -= dmg
	_flash()
	_show_damage_number(dmg)
	Sfx.play("enemy_hit")
	if hp <= 0.0:
		Sfx.play("enemy_die")
		_drop_heart()
		queue_free()

func _show_damage_number(dmg: float) -> void:
	if get_parent() != null and get_parent().has_method("show_damage_number"):
		get_parent().show_damage_number(global_position, dmg)

func _drop_heart() -> void:
	if get_parent() != null and get_parent().has_method("_on_enemy_died_blood"):
		get_parent()._on_enemy_died_blood(global_position)
	if get_parent() != null and get_parent().has_method("shake_camera"):
		get_parent().shake_camera(2.0)
	if randf() < heart_drop_chance:
		var heart := HEART_SCENE.instantiate()
		heart.global_position = global_position
		get_parent().add_child(heart)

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