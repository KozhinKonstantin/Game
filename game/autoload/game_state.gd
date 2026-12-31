extends Node
## Autoload GameState — глобальное состояние забега (run).
## Хранит HP, предметы, этаж, layout комнат и текущую клетку;
## переключает сцены при переходе между комнатами.

const SCENE_ROOM := "res://scenes/room.tscn"
const SCENE_MAIN := "res://scenes/main.tscn"
const SCENE_GAME_OVER := "res://scenes/game_over.tscn"

signal hp_changed(new_hp: int, max_hp: int)

var max_hp := 6              # в «половинках сердец», как в Айзеке
var hp := 6
var floor_number := 1
var owned_items: Array[String] = []   # id предметов из data/items

# --- состояние этажа ---
var layout: Dictionary = {}           # Vector2i -> FloorGenerator.RoomType
var current_cell := Vector2i.ZERO     # клетка текущей комнаты
var cleared_cells: Dictionary = {}    # клетки, где враги уже убиты
var entry_dir := Vector2i.ZERO        # направление, откуда вошли (для спавна у двери)

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func start_new_run() -> void:
	## Сброс забега и генерация первого этажа.
	hp = max_hp
	floor_number = 1
	owned_items.clear()
	cleared_cells.clear()
	current_cell = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	_generate_floor()
	hp_changed.emit(hp, max_hp)

func _generate_floor() -> void:
	layout = FloorGenerator.generate(_rng)

func room_type_at(cell: Vector2i) -> int:
	return layout.get(cell, FloorGenerator.RoomType.NORMAL)

func is_cleared(cell: Vector2i) -> bool:
	return cleared_cells.has(cell)

func mark_cleared(cell: Vector2i) -> void:
	cleared_cells[cell] = true

func go_to_cell(cell: Vector2i) -> void:
	## Переход в соседнюю комнату: запоминаем, откуда пришли.
	entry_dir = current_cell - cell   # направление «назад», т.е. к двери входа
	current_cell = cell
	get_tree().change_scene_to_file(SCENE_ROOM)

func heal(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)

func take_damage(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		get_tree().change_scene_to_file(SCENE_GAME_OVER)

func add_item(id: String) -> void:
	if id not in owned_items:
		owned_items.append(id)
		# TODO: применить пассивные статы предмета к игроку

func next_floor() -> void:
	floor_number += 1
	cleared_cells.clear()
	current_cell = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	_generate_floor()
	get_tree().change_scene_to_file(SCENE_ROOM)
