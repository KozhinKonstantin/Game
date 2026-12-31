extends Node2D
## Комната-экран (как в Айзеке). Тайлы стен рисуются программно через ColorRect'ы,
## чтобы прототип запускался БЕЗ ассетов. Позже замените на TileMapLayer.
## Двери: Area2D $Doors/{North,South,East,West} в группе "doors" — при входе
## переходим в соседнюю комнату этажа.

@export var room_type: int = 1            # см. FloorGenerator.RoomType
@export var grid_pos := Vector2i.ZERO     # позиция комнаты на сетке этажа
@export var player_scene: PackedScene
@export var enemy_scene: PackedScene      # заготовка: жук

const ROOM := Vector2i(640, 360)          # размер экрана
const WALL := 32                          # толщина стены в пикселях
const DOOR_SIZE := 64

var _layout: Dictionary = {}              # весь этаж (Vector2i -> RoomType)
var _cleared := false

func _ready() -> void:
	_build_walls()
	_spawn_player()
	if room_type == FloorGenerator.RoomType.NORMAL or room_type == FloorGenerator.RoomType.CURSED:
		_spawn_enemies()
	else:
		_open_doors()

func _build_walls() -> void:
	var walls := Node2D.new()
	walls.name = "Walls"
	add_child(walls)
	# пол
	_add_rect(walls, Rect2(0, 0, ROOM.x, ROOM.y), Color("3a3f2b"))   # грязно-болотный
	# 4 стены
	_add_rect(walls, Rect2(0, 0, ROOM.x, WALL), Color("5c4a2e"))     # ржавчина/бетон
	_add_rect(walls, Rect2(0, ROOM.y - WALL, ROOM.x, WALL), Color("5c4a2e"))
	_add_rect(walls, Rect2(0, 0, WALL, ROOM.y), Color("5c4a2e"))
	_add_rect(walls, Rect2(ROOM.x - WALL, 0, WALL, ROOM.y), Color("5c4a2e"))
	# коллизии стен: StaticBody2D на слое WALL, чтобы о них упирались
	# игрок, враги и гасились пули обеих сторон.
	for r in [Rect2(0,0,ROOM.x,WALL), Rect2(0,ROOM.y-WALL,ROOM.x,WALL),
			Rect2(0,0,WALL,ROOM.y), Rect2(ROOM.x-WALL,0,WALL,ROOM.y)]:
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
		walls.add_child(body)

func _add_rect(parent: Node, rect: Rect2, color: Color) -> void:
	var c := ColorRect.new()
	c.color = color
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.end.x
	c.offset_bottom = rect.end.y
	parent.add_child(c)

func _spawn_player() -> void:
	if player_scene == null:
		return
	var p := player_scene.instantiate()
	p.position = Vector2(ROOM / 2.0)
	add_child(p)

func _spawn_enemies() -> void:
	if enemy_scene == null:
		_cleared = true
		_open_doors()
		return
	var rng := RandomNumberGenerator.new()
	for i in rng.randi_range(2, 5):
		var e := enemy_scene.instantiate()
		e.position = Vector2(rng.randf_range(WALL * 2, ROOM.x - WALL * 2),
			rng.randf_range(WALL * 2, ROOM.y - WALL * 2))
		e.tree_exited.connect(_on_enemy_died)   # смерть => проверка зачистки
		add_child(e)

func _on_enemy_died() -> void:
	# вызывается из tree_exited: враг ещё может числиться в дереве,
	# поэтому проверяем через следующий кадр
	_check_cleared.call_deferred()

func _check_cleared() -> void:
	if _cleared:
		return
	var alive := get_tree().get_nodes_in_group("enemies")
	# считаем только живых (не помеченных на удаление)
	for e in alive:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			return
	_cleared = true
	_open_doors()

func _open_doors() -> void:
	# заглушка: позже тут будут спрайты дверей + проходимые collision
	pass

func _unhandled_input(event: InputEvent) -> void:
	# отладочный переход по клавише E (позже — через двери)
	if event.is_action_pressed("ui_accept"):
		GameState.next_floor()
