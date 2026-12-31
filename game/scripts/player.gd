extends CharacterBody2D
## Игрок-«Санитар»: движение WASD + стрельба в 8 направлений (как в Isaac).
## Повесьте на CharacterBody2D: CollisionShape2D (маленький!) + AnimatedSprite2D.
## Сцена Bullet.tscn: Area2D + Sprite2D + CollisionShape2D, скрипт Bullet.gd.

@export var speed := 130.0
@export var shoot_cooldown := 0.25
@export var bullet_scene: PackedScene
@onready var sprite: Node2D = get_node_or_null("AnimatedSprite2D") if has_node("AnimatedSprite2D") else get_node_or_null("Sprite")

var _shoot_timer := 0.0

func _physics_process(delta: float) -> void:
	# --- движение ---
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input * speed
	move_and_slide()
	_play_dir(input, velocity)

	# --- стрельба (стрелки / правый стик) ---
	_shoot_timer -= delta
	var shot := _shot_direction()
	if shot != Vector2.ZERO and _shoot_timer <= 0.0:
		_shoot_timer = shoot_cooldown
		_spawn_bullet(shot)

func _shot_direction() -> Vector2:
	# с геймпада правый стик даёт аналог сразу; для клавиатуры — 4 действия
	var v := Input.get_vector("shoot_left", "shoot_right", "shoot_up", "shoot_down")
	if v == Vector2.ZERO:
		return Vector2.ZERO
	return v.normalized() # уже включает диагонали при двух клавишах

func _spawn_bullet(dir: Vector2) -> void:
	var b := bullet_scene.instantiate()
	b.global_position = global_position + dir * 10.0
	b.direction = dir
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
