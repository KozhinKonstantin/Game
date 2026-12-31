class_name FloorGenerator
extends RefCounted
## Процедурная генерация этажа: сетка комнат как в Айзеке.
## Алгоритм: от стартовой комнаты растём случайными соседями (BFS-фронт),
## затем строим минимальный «длинный путь» до босса, остальные тупики —
## бонусные/секретные комнаты. Возвращает словарь координат -> тип комнаты.

enum RoomType { START, NORMAL, TREASURE, BOSS, CURSED, SECRET }

const MAX_ROOMS := 12          # без босса
const GRID_LIMIT := 7          # ограничение размера этажа в клетках
const MIN_BOSS_DIST := 3       # босс не ближе этого по манхэттену
const CURSED_CHANCE := 0.25    # шанс проклятой комнаты
const SECRET_CLEAR_REQUIRED := 3  # сколько комнат зачистить до открытия секрета

static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var rooms := {}                       # Vector2i -> RoomType
	var start := Vector2i.ZERO
	rooms[start] = RoomType.START
	var frontier: Array[Vector2i] = []

	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while rooms.size() < MAX_ROOMS:
		# новый фронт из текущих комнат
		frontier.clear()
		for cell in rooms:
			for d in dirs:
				var n: Vector2i = cell + d
				if n not in rooms and _in_bounds(n):
					frontier.append(n)
		if frontier.is_empty():
			break
		var pick: Vector2i = frontier[rng.randi_range(0, frontier.size() - 1)]
		rooms[pick] = RoomType.NORMAL

	# босс — самая дальняя комната от старта, но не ближе MIN_BOSS_DIST
	var boss_cell := start
	var best := -1
	for cell in rooms:
		var dist := absi(cell.x - start.x) + absi(cell.y - start.y)
		if dist < MIN_BOSS_DIST:
			continue
		if dist > best:
			best = dist
			boss_cell = cell
	if best < 0:
		# этаж слишком маленький — берём самую дальнюю из всех
		for cell in rooms:
			var dist := absi(cell.x - start.x) + absi(cell.y - start.y)
			if dist > best:
				best = dist
				boss_cell = cell
	rooms[boss_cell] = RoomType.BOSS

	# тупики (комнаты с одним входом) — под бонусные комнаты
	var deadends := _deadends(rooms, dirs)

	# сокровищница
	if not deadends.is_empty():
		var i := rng.randi_range(0, deadends.size() - 1)
		rooms[deadends[i]] = RoomType.TREASURE
		deadends.remove_at(i)

	# проклятая комната: с шансом занимает ещё один тупик
	if not deadends.is_empty() and rng.randf() < CURSED_CHANCE:
		var i := rng.randi_range(0, deadends.size() - 1)
		rooms[deadends[i]] = RoomType.CURSED
		deadends.remove_at(i)

	# секретная комната: ещё один тупик, дверь открывается по условию
	if not deadends.is_empty():
		var i := rng.randi_range(0, deadends.size() - 1)
		rooms[deadends[i]] = RoomType.SECRET
	return rooms

static func _deadends(rooms: Dictionary, dirs: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell] != RoomType.NORMAL:
			continue
		var links := 0
		for d in dirs:
			if rooms.has(cell + d):
				links += 1
		if links == 1:
			out.append(cell)
	return out

static func _in_bounds(c: Vector2i) -> bool:
	return absi(c.x) <= GRID_LIMIT / 2 and absi(c.y) <= GRID_LIMIT / 2
