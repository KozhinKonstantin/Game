extends CharacterBody2D
## Игрок-«Санитар»: движение WASD + стрельба в 8 направлений (как в Isaac).
## Повесьте на CharacterBody2D: CollisionShape2D (маленький!) + AnimatedSprite2D.
## Сцена Bullet.tscn: Area2D + Sprite2D + CollisionShape2D, скрипт Bullet.gd.

@export var speed := GameState.BASE_SPEED
@export var shoot_cooldown := GameState.BASE_SHOOT_COOLDOWN
@export var damage := GameState.BASE_DAMAGE
@export var bullet_lifetime := GameState.BASE_RANGE
@export var bullet_scene: PackedScene
@export var invuln_time := 0.8        # кадры неуязвимости после урона, сек
# --- рывок (Shift): быстрый манёвр с кадрами неуязвимости ---
@export var dash_speed := 380.0
@export var dash_duration := 0.16
@export var dash_cooldown := 1.1
@export var dash_invuln := 0.25
@onready var sprite: Node2D = get_node_or_null("AnimatedSprite2D") if has_node("AnimatedSprite2D") else get_node_or_null("Sprite")

var _shoot_timer := 0.0
var _invuln := 0.0
var _current_anim := ""
var _dash_timer := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2.ZERO
var _aim_dir := Vector2.RIGHT        # последнее направление стрельбы/движения (для активных предметов)

func _physics_process(delta: float) -> void:
	# --- i-frames и мигание ---
	if _invuln > 0.0:
		_invuln = maxf(_invuln - delta, 0.0)
		modulate.a = 0.35 if int(_invuln * 20.0) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0

	_dash_cd = maxf(_dash_cd - delta, 0.0)

	# --- движение / рывок ---
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _dash_timer > 0.0:
		# рывок: фиксированное направление, во время него игрок неуязвим
		_dash_timer -= delta
		velocity = _dash_dir * dash_speed
		_invuln = maxf(_invuln, 0.05)
	else:
		if input != Vector2.ZERO and _dash_cd <= 0.0 and Input.is_just_pressed("dash"):
			_start_dash(input)
		if input != Vector2.ZERO:
			_aim_dir = input     # без выстрела «взгляд» следует за движением
		velocity = input * (speed + GameState.speed_bonus)
	move_and_slide()
	_play_dir(input if input != Vector2.ZERO else _dash_dir, velocity)

	# --- стрельба (стрелки / правый стик) ---
	_shoot_timer -= delta
	var shot := _shot_direction()
	if shot != Vector2.ZERO:
		_aim_dir = shot          # помним направление для активных предметов
	if shot != Vector2.ZERO and _shoot_timer <= 0.0:
		_shoot_timer = _effective_cooldown()
		_spawn_bullet(shot)

	# --- активный предмет (Space) ---
	if Input.is_just_pressed("use_item"):
		if not GameState.use_active_item(global_position, _aim_dir):
			Sfx.play("ui_deny")

func _effective_cooldown() -> float:
	## Базовая скорострельность + бонусы предметов (выстрелов/сек).
	var shots_per_sec := 1.0 / maxf(shoot_cooldown, 0.01) + GameState.firerate_bonus
	return 1.0 / maxf(shots_per_sec, 0.5)

func _start_dash(dir: Vector2) -> void:
	## Запуск рывка: импульс в текущем направлении + кадра неуязвимости.
	_dash_dir = dir
	_dash_timer = dash_duration
	_dash_cd = dash_cooldown
	_invuln = maxf(_invuln, dash_invuln)
	Sfx.play("dash")

func get_dash_cd_ratio() -> float:
	## Доля оставшегося отката рывка: 0 = готов (индикатор в HUD).
	if dash_cooldown <= 0.0:
		return 0.0
	return clampf(_dash_cd / dash_cooldown, 0.0, 1.0)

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
	Sfx.play("hurt")
	_invuln = invuln_time
	var dmg := maxi(1, int(round(amount)))
	# крупное красное число урона над игроком
	if get_parent() != null and get_parent().has_method("show_damage_number"):
		get_parent().show_damage_number(global_position, dmg, true)
	GameState.take_damage(dmg)

func _spawn_bullet(dir: Vector2) -> void:
	## Один выстрел может быть мультишра/веером (зависит от предметов).
	Sfx.play("shoot")
	var count := 1 + GameState.shot_count_bonus
	var base_angle := dir.angle()
	for i in count:
		var b := bullet_scene.instantiate()
		b.global_position = global_position + dir * 10.0
		var angle := base_angle
		if count > 1:
			# равномерный веер: от -spread/2 до +spread/2
			angle += lerpf(-GameState.spread_angle / 2.0, GameState.spread_angle / 2.0,
				float(i) / float(count - 1))
		b.direction = Vector2.RIGHT.rotated(angle)
		b.damage = damage + GameState.dmg_bonus
		b.lifetime = bullet_lifetime + GameState.range_bonus
		b.piercing = GameState.piercing
		get_tree().current_scene.add_child(b)

func _play_dir(input: Vector2, vel: Vector2) -> void:
	# анимации появятся, когда подключите AnimatedSprite2D из Aseprite
	if sprite is AnimatedSprite2D == false:
		return
	var anim := "idle"
	if vel.length() > 10.0:
		var a := rad_to_deg(input.angle()) # -180..180, 0 = вправо
		match wrapi(roundi(a / 45.0), 0, 8): # 8 секторов по 45°
			0: anim = "right"
			1, 2, 3: anim = "down"   # вниз на экране = +Y
			4: anim = "left"
			5, 6, 7: anim = "up"
	# play() шлёт сигнал animation_changed и трогает состояние каждый вызов —
	# дёргаем его только при реальной смене направления (иначе 60 раз в секунду)
	if anim != _current_anim:
		_current_anim = anim
		sprite.play(anim)
