extends CharacterBody2D
## Босс этажа 1: «Личинка-матка».
## Паттерны: спавнит мелких жуков по таймеру и периодически таранит игрока.
## Умирая, оставляет люк на следующий этаж.

signal boss_defeated

@export var hp := 60.0
@export var speed := 40.0
@export var charge_speed := 210.0
@export var charge_damage := 2.0
@export var spawn_interval := 4.0
@export var charge_interval := 6.0
@export var spit_interval := 5.0      # период радиального залпа
@export var spit_bullets := 10        # снарядов в залпе
@export var spit_speed := 130.0       # скорость снарядов залпа
@export var contact_damage := 1.0
@export var aggro_delay := 1.5        # пауза после входа игрока в комнату, сек
@onready var sprite: Node2D = get_node_or_null("Sprite")

const BEETLE_SCENE := preload("res://scenes/beetle.tscn")
const HEART_SCENE := preload("res://scenes/heart.tscn")
const BULLET_SCENE := preload("res://scenes/bullet.tscn")

enum State { IDLE, CHARGE }

var _player: Node2D
var _state: State = State.IDLE
var _spawn_timer := spawn_interval
var _charge_timer := charge_interval
var _charge_time := 0.0
var _charge_dir := Vector2.ZERO
var _aggro_timer := 0.0
var _kb := Vector2.ZERO             # импульс отбрасывания от пуль (босс тяжёлый)
var _spit_timer := 3.0              # первый залп не сразу после пробуждения
var _spit_telegraph := 0.0          # > 0: босс «набухает» перед залпом

func knockback(dir: Vector2, force := 30.0) -> void:
	## Вызов из bullet.gd: босс тяжёлый, отбрасывается слабо.
	_kb = dir * force

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	_player = get_tree().get_first_node_in_group("player")
	_aggro_timer = aggro_delay

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return

	# «пробуждение»: босс не действует первое время
	if _aggro_timer > 0.0:
		_aggro_timer -= delta
		velocity = Vector2.ZERO
		scale = Vector2.ONE * (1.0 + 0.05 * sin(_aggro_timer * 10.0))
		return
	scale = Vector2.ONE

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		_spawn_minions()

	# отбрасывание от попаданий: затухающий импульс
	_kb = _kb.move_toward(Vector2.ZERO, 250.0 * delta)

	# радиальный залп: телеграф (босс набухает) -> веер снарядов во все стороны.
	# только в покое, чтобы не срывать таран
	if _state == State.IDLE:
		if _spit_telegraph > 0.0:
			_spit_telegraph -= delta
			velocity = _kb
			scale = Vector2.ONE * (1.0 + 0.12 * sin(_spit_telegraph * 30.0))
			if _spit_telegraph <= 0.0:
				_spit_radial()
			move_and_slide()
			return
		_spit_timer -= delta
		if _spit_timer <= 0.0:
			_spit_timer = spit_interval
			_spit_telegraph = 0.55
			Sfx.play("boss_charge", 0.12)

	_charge_timer -= delta
	match _state:
		State.IDLE:
			if _charge_timer <= 0.0:
				_charge_timer = charge_interval
				_state = State.CHARGE
				_charge_time = 0.6
				_charge_dir = global_position.direction_to(_player.global_position)
				Sfx.play("boss_charge", 0.04)
			else:
				velocity = _kb + global_position.direction_to(_player.global_position) * speed
				move_and_slide()
		State.CHARGE:
			_charge_time -= delta
			velocity = _charge_dir * charge_speed + _kb
			move_and_slide()
			if _charge_time <= 0.0:
				_state = State.IDLE

	if sprite is Sprite2D or sprite is AnimatedSprite2D:
		sprite.flip_h = velocity.x < 0

	# контактный урон
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_collider() == _player and _player.has_method("take_damage"):
			var dmg := charge_damage if _state == State.CHARGE else contact_damage
			_player.take_damage(dmg)
			break

func _spawn_minions() -> void:
	if BEETLE_SCENE == null:
		return
	Sfx.play("spawn", 0.1)
	var rng := RandomNumberGenerator.new()
	for i in 2:
		var beetle := BEETLE_SCENE.instantiate()
		var offset := Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0))
		beetle.global_position = global_position + offset
		get_parent().add_child(beetle)

func _spit_radial() -> void:
	## Круговой залп вражеских пуль со случайным доворотом — классический
	## паттерн боссов в духе Isaac: между «лучами» есть щели для уклонения.
	Sfx.play("boss_spit", 0.05)
	if BULLET_SCENE == null:
		return
	var offset := randf() * TAU
	for i in spit_bullets:
		var dir := Vector2.RIGHT.rotated(offset + TAU * float(i) / float(spit_bullets))
		var b := BULLET_SCENE.instantiate()
		b.global_position = global_position + dir * 26.0
		b.direction = dir
		b.friendly = false
		b.speed = spit_speed
		b.damage = 1.0
		b.lifetime = 3.5
		get_parent().add_child(b)

func take_damage(dmg: float) -> void:
	hp -= dmg
	_flash()
	Sfx.play("boss_hit")
	if get_parent() != null and get_parent().has_method("show_damage_number"):
		get_parent().show_damage_number(global_position, dmg)
	if hp <= 0.0:
		_die()

func _die() -> void:
	Sfx.play("boss_die", 0.02)
	boss_defeated.emit()
	if get_parent() != null and get_parent().has_method("_on_enemy_died_blood"):
		get_parent()._on_enemy_died_blood(global_position)
	if get_parent() != null and get_parent().has_method("shake_camera"):
		get_parent().shake_camera(8.0, 0.4)
	_drop_heart()
	queue_free()

func _drop_heart() -> void:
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