extends Node
## Autoload GameState — глобальное состояние забега (run).
## Хранит HP, предметы, этаж, layout комнат и текущую клетку;
## переключает сцены при переходе между комнатами.

const SCENE_ROOM := "res://scenes/room.tscn"
const SCENE_MAIN := "res://scenes/main.tscn"
const SCENE_TITLE := "res://scenes/title_screen.tscn"
const SCENE_GAME_OVER := "res://scenes/game_over.tscn"
const SAVE_PATH := "user://run_save.json"

# --- базовые статы игрока: единственный источник правды ---
# player.gd берёт их как дефолты @export, hud.gd — для панели статов,
# чтобы значения не дублировались в двух файлах.
const BASE_DAMAGE := 3.4
const BASE_SHOOT_COOLDOWN := 0.25
const BASE_SPEED := 130.0
const BASE_RANGE := 2.0

signal hp_changed(new_hp: int, max_hp: int)
signal stats_changed                     # предметы/загрузка изменили статы — HUD перерисовать
signal player_hurt(amount: int)          # игрок получил урон (красная вспышка экрана)

var max_hp := 6              # в «половинках сердец», как в Айзеке
var hp := 6
var floor_number := 1
var owned_items: Array[String] = []   # id предметов из data/items

# --- накопленные бонусы предметов ---
var dmg_bonus := 0.0
var firerate_bonus := 0.0     # выстрелов/сек
var speed_bonus := 0.0
var range_bonus := 0.0        # lifetime пуль, сек
# --- модификаторы выстрела ---
var shot_count_bonus := 0     # доп. снаряды за выстрел
var spread_angle := 0.0       # угол веера, рад (0 = одиночный выстрел)
var piercing := false         # пули прошивают врагов

# --- состояние этажа ---
var layout: Dictionary = {}           # Vector2i -> FloorGenerator.RoomType
var current_cell := Vector2i.ZERO     # клетка текущей комнаты
var cleared_cells: Dictionary = {}    # клетки, где враги уже убиты
var taken_pedestals: Dictionary = {}  # клетки, где предмет уже забрали
var entry_dir := Vector2i.ZERO        # направление, откуда вошли (для спавна у двери)

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func start_new_run() -> void:
	## Сброс забега и генерация первого этажа.
	max_hp = 6
	hp = max_hp
	floor_number = 1
	owned_items.clear()
	dmg_bonus = 0.0
	firerate_bonus = 0.0
	speed_bonus = 0.0
	range_bonus = 0.0
	shot_count_bonus = 0
	spread_angle = 0.0
	piercing = false
	cleared_cells.clear()
	taken_pedestals.clear()
	current_cell = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	_generate_floor()
	hp_changed.emit(hp, max_hp)
	stats_changed.emit()

func _generate_floor() -> void:
	layout = FloorGenerator.generate(_rng)

func room_type_at(cell: Vector2i) -> int:
	return layout.get(cell, FloorGenerator.RoomType.NORMAL)

func is_secret_unlocked() -> bool:
	## Секретная комната открывается, когда зачищено достаточно комнат этажа.
	return cleared_cells.size() >= FloorGenerator.SECRET_CLEAR_REQUIRED

func is_cleared(cell: Vector2i) -> bool:
	return cleared_cells.has(cell)

func mark_cleared(cell: Vector2i) -> void:
	cleared_cells[cell] = true

func go_to_cell(cell: Vector2i) -> void:
	## Переход в соседнюю комнату: запоминаем, откуда пришли.
	entry_dir = current_cell - cell   # направление «назад», т.е. к двери входа
	current_cell = cell
	save_run()
	# смену сцены откладываем: go_to_cell вызывается из физического колбэка двери
	get_tree().change_scene_to_file.call_deferred(SCENE_ROOM)

func heal(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)

func take_damage(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	player_hurt.emit(amount)
	if hp == 0:
		get_tree().change_scene_to_file.call_deferred(SCENE_GAME_OVER)

func add_item(id: String) -> void:
	if id not in owned_items:
		owned_items.append(id)

func apply_item(item: ItemData) -> void:
	## Применяет предмет к статам забега. Повторный id игнорируется.
	if item == null or item.id in owned_items:
		return
	owned_items.append(item.id)
	dmg_bonus += item.dmg_bonus
	firerate_bonus += item.firerate_bonus
	speed_bonus += item.speed_bonus
	range_bonus += item.range_bonus
	shot_count_bonus += item.shot_count
	if item.spread_degrees > 0.0:
		# берём самый широкий веер из предметов
		spread_angle = maxf(spread_angle, deg_to_rad(item.spread_degrees))
	piercing = piercing or item.piercing
	if item.hp_bonus != 0:
		max_hp = maxi(1, max_hp + item.hp_bonus)
		hp = clampi(hp + item.hp_bonus, 0, max_hp)
		hp_changed.emit(hp, max_hp)
	stats_changed.emit()

func is_pedestal_taken(cell: Vector2i) -> bool:
	return taken_pedestals.has(cell)

func mark_pedestal_taken(cell: Vector2i) -> void:
	taken_pedestals[cell] = true

func next_floor() -> void:
	floor_number += 1
	cleared_cells.clear()
	taken_pedestals.clear()
	current_cell = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	_generate_floor()
	save_run()
	get_tree().change_scene_to_file.call_deferred(SCENE_ROOM)

# --- save/load ---

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_run() -> void:
	## Сохраняет текущий забег в user://run_save.json.
	var data := {
		"max_hp": max_hp,
		"hp": hp,
		"floor_number": floor_number,
		"owned_items": owned_items,
		"dmg_bonus": dmg_bonus,
		"firerate_bonus": firerate_bonus,
		"speed_bonus": speed_bonus,
		"range_bonus": range_bonus,
		"shot_count_bonus": shot_count_bonus,
		"spread_angle": spread_angle,
		"piercing": piercing,
		"current_cell": [current_cell.x, current_cell.y],
		"entry_dir": [entry_dir.x, entry_dir.y],
		"cleared": _serialize_cells(cleared_cells),
		"taken_pedestals": _serialize_cells(taken_pedestals),
		"layout": _serialize_cells(layout),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: не удалось открыть %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(data))
	file.close()

func load_run() -> bool:
	## Загружает забег из user://run_save.json. true — успех.
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed == null or not (parsed is Dictionary):
		return false
	max_hp = int(parsed.get("max_hp", 6))
	hp = int(parsed.get("hp", max_hp))
	floor_number = int(parsed.get("floor_number", 1))
	owned_items.clear()
	for id in parsed.get("owned_items", []):
		owned_items.append(str(id))
	dmg_bonus = float(parsed.get("dmg_bonus", 0.0))
	firerate_bonus = float(parsed.get("firerate_bonus", 0.0))
	speed_bonus = float(parsed.get("speed_bonus", 0.0))
	range_bonus = float(parsed.get("range_bonus", 0.0))
	shot_count_bonus = int(parsed.get("shot_count_bonus", 0))
	spread_angle = float(parsed.get("spread_angle", 0.0))
	piercing = bool(parsed.get("piercing", false))
	var cc: Array = parsed.get("current_cell", [0, 0])
	current_cell = Vector2i(int(cc[0]), int(cc[1]))
	var ed: Array = parsed.get("entry_dir", [0, 0])
	entry_dir = Vector2i(int(ed[0]), int(ed[1]))
	layout = _deserialize_cells(parsed.get("layout", {}))
	cleared_cells = _deserialize_cells(parsed.get("cleared", {}))
	taken_pedestals = _deserialize_cells(parsed.get("taken_pedestals", {}))
	hp_changed.emit(hp, max_hp)
	stats_changed.emit()
	return true

func toggle_fullscreen() -> void:
	## F11: переключение между полноэкранным режимом и максимизированным окном.
	var win := get_window()
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_MAXIMIZED
	else:
		win.mode = Window.MODE_FULLSCREEN

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)

func _serialize_cells(dict: Dictionary) -> Dictionary:
	## Vector2i -> строка "x,y" (JSON не умеет парные ключи).
	var out := {}
	for key in dict:
		out["%d,%d" % [key.x, key.y]] = dict[key]
	return out

func _deserialize_cells(dict: Dictionary) -> Dictionary:
	var out := {}
	for key in dict:
		var parts: Array = str(key).split(",")
		if parts.size() == 2:
			out[Vector2i(int(parts[0]), int(parts[1]))] = dict[key]
	return out
