class_name FloorGenerator
extends RefCounted
## Процедурная генерация этажа: сетка комнат как в Айзеке.
## Алгоритм: от стартовой комнаты растём случайными соседями (BFS-фронт),
## затем строим минимальный «длинный путь» до босса, остальные тупики —
## бонусные/секретные комнаты. Возвращает словарь координат -> тип комнаты.

enum RoomType { START, NORMAL, TREASURE, BOSS, CURSED }

const MAX_ROOMS := 12          # без босса
const GRID_LIMIT := 7          # ограничение размера этажа в клетках

static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var rooms := {}                       # Vector2i -> RoomType
	var start := Vector2i.ZERO
	rooms[start] = RoomType.START
	var frontier: Array[Vector2i] = []

	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while rooms.size() < MAX_ROOMS and frontier.size() + rooms.size() < MAX_ROOMS:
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

	# босс — самая дальняя комната от старта (Manhattan-расстояние)
	var boss_cell := start
	var best := -1
	for cell in rooms:
		var dist := absi(cell.x - start.x) + absi(cell.y - start.y)
		if dist > best:
			best = dist
			boss_cell = cell
	rooms[boss_cell] = RoomType.BOSS

	# сокровищница — случайная normal-комната с одним входом (тупик)
	var deadends: Array[Vector2i] = []
	for cell in rooms:
		if rooms[cell] != RoomType.NORMAL:
			continue
		var links := 0
		for d in dirs:
			if rooms.has(cell + d):
				links += 1
		if links == 1:
			deadends.append(cell)
	if not deadends.is_empty():
		rooms[deadends[rng.randi_range(0, deadends.size() - 1)]] = RoomType.TREASURE
	return rooms

static func _in_bounds(c: Vector2i) -> bool:
	return absi(c.x) <= GRID_LIMIT / 2 and absi(c.y) <= GRID_LIMIT / 2
