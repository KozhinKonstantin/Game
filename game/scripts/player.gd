extends CharacterBody2D
## Игрок-«Санитар»: движение WASD + стрельба в 8 направлений (как в Isaac).
## Повесьте на CharacterBody2D: CollisionShape2D (маленький!) + AnimatedSprite2D.
## Сцена Bullet.tscn: Area2D + Sprite2D + CollisionShape2D, скрипт Bullet.gd.

@export var speed := 130.0
@export var shoot_cooldown := 0.25
@export var damage := 3.4
@export var bullet_lifetime := 2.0
@export var bullet_scene: PackedScene
@export var invuln_time := 0.8        # кадры неуязвимости после урона, сек
@onready var sprite: Node2D = get_node_or_null("AnimatedSprite2D") if has_node("AnimatedSprite2D") else get_node_or_null("Sprite")

var _shoot_timer := 0.0
var _invuln := 0.0

func _physics_process(delta: float) -> void:
	# --- i-frames и мигание ---
	if _invuln > 0.0:
		_invuln = maxf(_invuln - delta, 0.0)
		modulate.a = 0.35 if int(_invuln * 20.0) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0

	# --- движение ---
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input * (speed + GameState.speed_bonus)
	move_and_slide()
	_play_dir(input, velocity)

	# --- стрельба (стрелки / правый стик) ---
	_shoot_timer -= delta
	var shot := _shot_direction()
	if shot != Vector2.ZERO and _shoot_timer <= 0.0:
		_shoot_timer = _effective_cooldown()
		_spawn_bullet(shot)

func _effective_cooldown() -> float:
	## Базовая скорострельность + бонусы предметов (выстрелов/сек).
	var shots_per_sec := 1.0 / maxf(shoot_cooldown, 0.01) + GameState.firerate_bonus
	return 1.0 / maxf(shots_per_sec, 0.5)

func _shot_direction() -> Vector2:
	# с геймпада правый стик даёт аналог сразу; для клавиатуры — 4 действия
	var v := Input.get_vector("shoot_left", "shoot_right", "shoot_up", "shoot_down")
	if v == Vector2.ZERO:
		return Vector2.ZERO
	return v.normalized() # уже включает диагонали при двух клавишах

func take_damage(amount: float) -> void:
	## Урон приходит от врагов и их пуль. HP живёт в GameState (половинки сердец).
	if _invuln > 0.0:
		return
	_invuln = invuln_time
	GameState.take_damage(maxi(1, int(round(amount))))

func _spawn_bullet(dir: Vector2) -> void:
	var b := bullet_scene.instantiate()
	b.global_position = global_position + dir * 10.0
	b.direction = dir
	b.damage = damage + GameState.dmg_bonus
	b.lifetime = bullet_lifetime + GameState.range_bonus
	get_tree().current_scene.add_child(b)

func _play_dir(input: Vector2, vel: Vector2) -> void:
	# анимации появятся, когда подключите AnimatedSprite2D из Aseprite
	if sprite is AnimatedSprite2D == false:
		return
	if vel.length() > 10.0:
		var a := rad_to_deg(input.angle()) # -180..180
		match wrapi(roundi(a / 45.0), 0, 8): # 8 секторов
			0: sprite.play("right")
			1, 7: sprite.play("down")   # вниз на экране = +Y
			2, 6: sprite.play("up")
			4: sprite.play("left")
			3, 5: sprite.play("side")   # за неимением diag-анимаций
	else:
		sprite.play("idle")
