extends Node2D
## Комната-экран (как в Айзеке). Тайлы стен рисуются программно через ColorRect'ы,
## чтобы прототип запускался БЕЗ ассетов. Позже замените на TileMapLayer.
## Двери создаются по layout этажа из GameState: там, где есть соседняя комната.
## Вход в дверь меняет клетку и перезагружает комнату.

@export var room_type: int = 1            # см. FloorGenerator.RoomType
@export var grid_pos := Vector2i.ZERO     # позиция комнаты на сетке этажа
@export var player_scene: PackedScene
@export var enemy_scene: PackedScene      # жук
@export var enemy_fly_scene: PackedScene  # муха
@export var enemy_spider_scene: PackedScene  # паук-стрелок
@export var boss_scene: PackedScene       # личинка-матка
const HUD_SCENE := preload("res://scenes/hud.tscn")
const PEDESTAL_SCENE := preload("res://scenes/pedestal.tscn")
const FLOOR_EXIT_SCENE := preload("res://scenes/floor_exit.tscn")
const PARTICLES_SCENE := preload("res://scenes/particles.tscn")
const DESTRUCTIBLE_SCENE := preload("res://scenes/destructible.tscn")
const PAUSE_MENU_SCENE := preload("res://scenes/pause_menu.tscn")
const CameraShakeScript := preload("res://scripts/camera_shake.gd")

const ROOM := Vector2i(640, 360)          # размер экрана
const WALL := 32                          # толщина стены в пикселях
const DOOR_SIZE := 64
const DOOR_DIRS := {
	Vector2i.UP: "North",
	Vector2i.DOWN: "South",
	Vector2i.LEFT: "West",
	Vector2i.RIGHT: "East",
}

var _layout: Dictionary = {}              # весь этаж (Vector2i -> RoomType)
var _cleared := false
var _doors: Dictionary = {}               # Vector2i (направление) -> Area2D
var _wall_sides: Dictionary = {}          # Vector2i (направление) -> Node2D
var _obstacle_rects: Array[Rect2] = []    # препятствия: занятые области для спавна
var _transitioning := false
var _particles: Node2D
var _camera: Camera2D
var _pause_menu: CanvasLayer

func _ready() -> void:
	# если этаж ещё не сгенерирован (запуск сцены комнаты напрямую) — генерируем
	if GameState.layout.is_empty():
		GameState.start_new_run()
	_layout = GameState.layout
	grid_pos = GameState.current_cell
	room_type = GameState.room_type_at(grid_pos)
	_cleared = GameState.is_cleared(grid_pos)

	_build_walls()
	_build_obstacles()
	_build_doors()
	_spawn_player()
	add_child(HUD_SCENE.instantiate())
	_particles = PARTICLES_SCENE.instantiate()
	add_child(_particles)
	if room_type == FloorGenerator.RoomType.NORMAL or room_type == FloorGenerator.RoomType.CURSED:
		if _cleared:
			_open_doors()
		else:
			_spawn_enemies()
	elif room_type == FloorGenerator.RoomType.BOSS:
		if _cleared:
			_open_doors()
			_spawn_floor_exit()
		else:
			_spawn_boss()
	else:
		_cleared = true
		_open_doors()
		if room_type == FloorGenerator.RoomType.TREASURE:
			_spawn_pedestal()
		elif room_type == FloorGenerator.RoomType.SECRET:
			_spawn_pedestal()
			_spawn_heart_at(Vector2(ROOM.x / 2.0 + 60.0, ROOM.y / 2.0))

func _unhandled_input(event: InputEvent) -> void:
	## Esc — пауза/продолжение.
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_toggle_pause()

func _toggle_pause() -> void:
	if _pause_menu != null and is_instance_valid(_pause_menu):
		# снять паузу
		_pause_menu.queue_free()
		_pause_menu = null
		get_tree().paused = false
		return
	if _transitioning:
		return
	_pause_menu = PAUSE_MENU_SCENE.instantiate()
	_pause_menu.resumed.connect(_on_pause_resumed)
	_pause_menu.quit_to_title.connect(_on_pause_quit)
	add_child(_pause_menu)
	get_tree().paused = true

func _on_pause_resumed() -> void:
	_pause_menu.queue_free()
	_pause_menu = null
	get_tree().paused = false

func _on_pause_quit() -> void:
	## Выход в главное меню: сохранение уже сделано в меню паузы.
	get_tree().paused = false
	_pause_menu = null
	get_tree().change_scene_to_file(GameState.SCENE_TITLE)

func _build_walls() -> void:
	var walls := Node2D.new()
	walls.name = "Walls"
	add_child(walls)
	# пол
	_add_rect(walls, Rect2(0, 0, ROOM.x, ROOM.y), Color("3a3f2b"))   # грязно-болотный
	# 4 стены; в сторонах, где есть дверь, оставляем проём
	for dir in DOOR_DIRS:
		_build_wall_side(walls, dir)

func _build_wall_side(walls: Node2D, dir: Vector2i) -> void:
	## Строит (или перестраивает) одну сторону стены с учётом проёма под дверь.
	if _wall_sides.has(dir):
		var old: Node2D = _wall_sides[dir]
		if is_instance_valid(old):
			old.queue_free()
		_wall_sides.erase(dir)
	var side := Node2D.new()
	side.name = "Wall_" + DOOR_DIRS[dir]
	walls.add_child(side)
	_wall_sides[dir] = side
	# коллизии стен: StaticBody2D на слое WALL, чтобы о них упирались
	# игрок, враги и гасились пули обеих сторон.
	for r in _wall_rects(dir):
		_add_rect(side, r, Color("5c4a2e"))   # ржавчина/бетон
		var body := StaticBody2D.new()
		body.collision_layer = Layers.WALL
		body.collision_mask = 0
		body.add_to_group("walls")
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(r.size)
		shape.shape = rect
		body.position = Vector2(r.position) + Vector2(r.size) / 2.0
		body.add_child(shape)
		side.add_child(body)

func _wall_rects(dir: Vector2i) -> Array[Rect2]:
	## Прямоугольники одной стены; если в ней дверь — два отрезка по краям проёма.
	## Проём делается только в открытой комнате: пока есть враги, стена сплошная.
	var half := DOOR_SIZE / 2.0
	var cx := ROOM.x / 2.0
	var cy := ROOM.y / 2.0
	var has_door := _has_door(dir) and _cleared
	match dir:
		Vector2i.UP:
			if has_door:
				return [Rect2(0, 0, cx - half, WALL), Rect2(cx + half, 0, cx - half, WALL)]
			return [Rect2(0, 0, ROOM.x, WALL)]
		Vector2i.DOWN:
			if has_door:
				return [Rect2(0, ROOM.y - WALL, cx - half, WALL), Rect2(cx + half, ROOM.y - WALL, cx - half, WALL)]
			return [Rect2(0, ROOM.y - WALL, ROOM.x, WALL)]
		Vector2i.LEFT:
			if has_door:
				return [Rect2(0, 0, WALL, cy - half), Rect2(0, cy + half, WALL, cy - half)]
			return [Rect2(0, 0, WALL, ROOM.y)]
		Vector2i.RIGHT:
			if has_door:
				return [Rect2(ROOM.x - WALL, 0, WALL, cy - half), Rect2(ROOM.x - WALL, cy + half, WALL, cy - half)]
			return [Rect2(ROOM.x - WALL, 0, WALL, ROOM.y)]
	return []

func _has_door(dir: Vector2i) -> bool:
	## Есть ли дверь в эту сторону: сосед в layout и (для секрета) разблокирован.
	var neighbor := grid_pos + dir
	if not _layout.has(neighbor):
		return false
	if _layout[neighbor] == FloorGenerator.RoomType.SECRET and not GameState.is_secret_unlocked():
		return false
	return true

func _rebuild_wall_side(dir: Vector2i) -> void:
	var walls := get_node_or_null("Walls")
	if walls == null:
		return
	_build_wall_side(walls, dir)

func _add_rect(parent: Node, rect: Rect2, color: Color) -> void:
	var c := ColorRect.new()
	c.color = color
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.end.x
	c.offset_bottom = rect.end.y
	parent.add_child(c)

func _door_center(dir: Vector2i) -> Vector2:
	## Центр двери на соответствующей стене.
	match dir:
		Vector2i.UP:    return Vector2(ROOM.x / 2.0, WALL / 2.0)
		Vector2i.DOWN:  return Vector2(ROOM.x / 2.0, ROOM.y - WALL / 2.0)
		Vector2i.LEFT:  return Vector2(WALL / 2.0, ROOM.y / 2.0)
		Vector2i.RIGHT: return Vector2(ROOM.x - WALL / 2.0, ROOM.y / 2.0)
	return Vector2(ROOM / 2.0)

func _build_doors() -> void:
	## Дверь ставится только в сторону, где в layout есть соседняя комната.
	## Дверь в SECRET-комнату появляется лишь после открытия секрета.
	var doors_root := Node2D.new()
	doors_root.name = "Doors"
	add_child(doors_root)
	for dir in DOOR_DIRS:
		_add_door(dir, doors_root)

func _add_door(dir: Vector2i, doors_root: Node) -> void:
	if _doors.has(dir):
		return
	if not _has_door(dir):
		return
	var door := Area2D.new()
	door.name = DOOR_DIRS[dir]
	door.collision_layer = Layers.DOOR
	door.collision_mask = Layers.PLAYER
	door.position = _door_center(dir)
	door.set_meta("dir", dir)
	door.body_entered.connect(_on_door_body_entered.bind(dir))

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	# вытянутая вдоль стены зона входа
	rect.size = Vector2(DOOR_SIZE, WALL) if dir.x == 0 else Vector2(WALL, DOOR_SIZE)
	shape.shape = rect
	door.add_child(shape)

	var visual := ColorRect.new()
	visual.name = "Visual"
	visual.color = Color("1a1d14")   # закрыто: тёмный проём
	visual.size = rect.size
	visual.position = -rect.size / 2.0
	door.add_child(visual)

	doors_root.add_child(door)
	_doors[dir] = door

func _refresh_doors() -> void:
	## Появляются двери, которые ранее были скрыты (например, в секрет).
	var doors_root := get_node_or_null("Doors")
	if doors_root == null:
		return
	for dir in DOOR_DIRS:
		_add_door(dir, doors_root)

func _build_obstacles() -> void:
	## Препятствия детерминированы клеткой этажа: одна и та же комната
	## выглядит одинаково при каждом заходе.
	if room_type == FloorGenerator.RoomType.START or room_type == FloorGenerator.RoomType.BOSS:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d" % [grid_pos.x, grid_pos.y])
	var count := rng.randi_range(2, 4)
	var center := Vector2(ROOM.x / 2.0, ROOM.y / 2.0)
	for i in count:
		var size := Vector2(rng.randf_range(28.0, 56.0), rng.randf_range(28.0, 56.0))
		var pos := Vector2(
			rng.randf_range(WALL + size.x, ROOM.x - WALL - size.x),
			rng.randf_range(WALL + size.y, ROOM.y - WALL - size.y))
		# не загораживаем центр (спавн игрока) и зоны дверей
		if pos.distance_to(center) < 60.0:
			continue
		if _is_near_door(pos):
			continue
		# не перекрываемся с уже поставленными препятствиями
		var rect := Rect2(pos - size / 2.0, size).grow(4.0)
		var overlapped := false
		for r in _obstacle_rects:
			if r.intersects(rect):
				overlapped = true
				break
		if overlapped:
			continue
		# часть препятствий — разрушаемые ящики/камни
		if rng.randf() < 0.45:
			var d := DESTRUCTIBLE_SCENE.instantiate()
			d.object_size = size
			d.object_color = Color("6a5233" if rng.randf() < 0.5 else "5a5a52")
			d.position = pos
			add_child(d)
			_obstacle_rects.append(Rect2(pos - size / 2.0, size))
			continue
		var body := StaticBody2D.new()
		body.collision_layer = Layers.WALL
		body.collision_mask = 0
		body.add_to_group("walls")
		body.position = pos
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		body.add_child(shape)
		var visual := ColorRect.new()
		visual.color = Color("4a3f2b")   # ржавый бетон
		visual.size = size
		visual.position = -size / 2.0
		body.add_child(visual)
		add_child(body)
		_obstacle_rects.append(rect)

func _is_near_door(pos: Vector2) -> bool:
	for dir in DOOR_DIRS:
		var dc := _door_center(dir)
		if Rect2(dc - Vector2(48, 48), Vector2(96, 96)).has_point(pos):
			return true
	return false

func _physics_process(_delta: float) -> void:
	## Надёжный переход через дверь: проверяем перекрытие каждый кадр,
	## а не только в момент body_entered (иначе можно застрять, если игрок
	## уже стоял в проёме, когда комната зачистилась и дверь открылась).
	if not _cleared or _transitioning:
		return
	for dir in _doors:
		var door: Area2D = _doors[dir]
		for body in door.get_overlapping_bodies():
			if body.is_in_group("player"):
				_on_door_body_entered(body, dir)
				return

func _on_door_body_entered(body: Node2D, dir: Vector2i) -> void:
	## Переход в соседнюю комнату. Дверь закрыта, пока в комнате есть враги.
	if _transitioning:
		return
	if body.is_in_group("player") and _cleared:
		_transitioning = true
		GameState.go_to_cell(grid_pos + dir)

func _spawn_pedestal() -> void:
	## В сокровищнице — пьедестал со случайным ещё не взятым предметом.
	if GameState.is_pedestal_taken(grid_pos):
		return
	var item := ItemDB.pick_random(GameState.owned_items)
	if item == null:
		return
	var ped := PEDESTAL_SCENE.instantiate()
	ped.item = item
	ped.position = Vector2(ROOM / 2.0)
	add_child(ped)

func _spawn_player() -> void:
	# ВАЖНО: именно скрипт camera_shake.gd даёт камере метод shake()
	_camera = CameraShakeScript.new()
	_camera.position_smoothing_enabled = false
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = ROOM.x
	_camera.limit_bottom = ROOM.y
	add_child(_camera)
	_camera.make_current()
	if player_scene == null:
		return
	var p := player_scene.instantiate()
	# пришли из соседней комнаты — появляемся у двери входа, иначе в центре
	if GameState.entry_dir != Vector2i.ZERO and _doors.has(GameState.entry_dir):
		var door_pos: Vector2 = _door_center(GameState.entry_dir)
		p.position = door_pos - Vector2(GameState.entry_dir) * (WALL / 2.0 + 16.0)
	else:
		p.position = Vector2(ROOM / 2.0)
	add_child(p)

func _spawn_enemies() -> void:
	var pool: Array[PackedScene] = []
	if enemy_scene != null:
		pool.append(enemy_scene)
	if enemy_fly_scene != null:
		pool.append(enemy_fly_scene)
	if enemy_spider_scene != null:
		pool.append(enemy_spider_scene)
	if pool.is_empty():
		_cleared = true
		_open_doors()
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cursed := room_type == FloorGenerator.RoomType.CURSED
	var count := rng.randi_range(4, 7) if cursed else rng.randi_range(2, 5)
	for i in count:
		var e := pool[rng.randi_range(0, pool.size() - 1)].instantiate()
		e.position = _free_spawn_pos(rng)
		if cursed:
			# проклятая комната: враги крепче и бьют больнее
			e.hp = e.hp * 1.5
			e.contact_damage = e.contact_damage + 0.5
		e.tree_exited.connect(_on_enemy_died)   # смерть => проверка зачистки
		add_child(e)

func _spawn_heart_at(pos: Vector2) -> void:
	var heart := preload("res://scenes/heart.tscn").instantiate()
	heart.position = pos
	add_child(heart)

func _on_enemy_died_blood(pos: Vector2) -> void:
	if _particles != null:
		_particles.spawn_blood(pos)

func _on_destructible_broken(pos: Vector2, color: Color) -> void:
	## Разрушаемый объект сломан: обломки и лёгкая тряска экрана.
	if _particles != null:
		_particles.spawn_debris(pos, color)
	shake_camera(1.5)

func show_damage_number(pos: Vector2, amount: float, is_player := false) -> void:
	## Всплывающие числа урона: по врагам — жёлтые, по игроку — крупные красные.
	if _particles == null:
		return
	if is_player:
		_particles.spawn_damage_number(pos, amount, Color("ff5a4f"), 13)
	else:
		_particles.spawn_damage_number(pos, amount, Color("ffe08a"), 10)

func shake_camera(intensity: float, duration: float = 0.15) -> void:
	## Тряска экрана: вызывается врагами/боссом при попаданиях и смерти.
	if _camera != null and is_instance_valid(_camera):
		_camera.shake(intensity, duration)

func _spawn_boss() -> void:
	if boss_scene == null:
		_cleared = true
		GameState.mark_cleared(grid_pos)
		_open_doors()
		return
	var boss := boss_scene.instantiate()
	boss.position = Vector2(ROOM.x / 2.0, ROOM.y / 2.0 - 40.0)
	boss.tree_exited.connect(_on_enemy_died)
	add_child(boss)

func _spawn_floor_exit() -> void:
	## Люк появляется в комнате босса после его смерти.
	if FLOOR_EXIT_SCENE == null:
		return
	var exit := FLOOR_EXIT_SCENE.instantiate()
	exit.position = Vector2(ROOM / 2.0)
	add_child(exit)

func _on_enemy_died() -> void:
	# вызывается из tree_exited: враг ещё может числиться в дереве,
	# поэтому проверяем через следующий кадр
	_check_cleared.call_deferred()

func _check_cleared() -> void:
	if _cleared:
		return
	# отложенный вызов мог прийти уже после смены сцены
	if not is_inside_tree():
		return
	var alive := get_tree().get_nodes_in_group("enemies")
	# считаем только живых (не помеченных на удаление)
	for e in alive:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			return
	_cleared = true
	GameState.mark_cleared(grid_pos)
	_refresh_doors()
	_open_doors()

func _open_doors() -> void:
	## Зачистка комнаты открывает двери: в стене появляется проём,
	## сам проём подсвечивается.
	for dir in _doors:
		var door: Area2D = _doors[dir]
		var visual := door.get_node_or_null("Visual") as ColorRect
		if visual != null:
			visual.color = Color("d8c46a")   # грязно-жёлтый: открыто
		_rebuild_wall_side(dir)

func _free_spawn_pos(rng: RandomNumberGenerator) -> Vector2:
	## Свободная точка внутри комнаты: не в стенах и не внутри препятствий,
	## иначе враг может застрять и комната никогда не зачистится.
	var margin := WALL + 16.0
	for attempt in 30:
		var p := Vector2(
			rng.randf_range(margin, ROOM.x - margin),
			rng.randf_range(margin, ROOM.y - margin))
		if _is_free_point(p):
			return p
	return Vector2(ROOM / 2.0)

func _is_free_point(p: Vector2) -> bool:
	var radius := 14.0
	for r in _obstacle_rects:
		if r.grow(radius).has_point(p):
			return false
	return true
