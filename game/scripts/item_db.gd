class_name ItemDB
extends RefCounted
## Загрузка всех предметов-мутаций из res://data/items/*.tres.
## Список кэшируется: папка статична, перечитывать диск на каждый
## пьедестал незачем.

const ITEMS_DIR := "res://data/items"

static var _cache: Array[ItemData] = []

static func load_all() -> Array[ItemData]:
	if not _cache.is_empty():
		return _cache
	var items: Array[ItemData] = []
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		push_warning("ItemDB: не найдена папка %s" % ITEMS_DIR)
		return items
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var res := load(ITEMS_DIR + "/" + file)
		if res is ItemData:
			items.append(res)
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return a.id < b.id)
	_cache = items
	return items

static func pick_random(owned: Array[String]) -> ItemData:
	var all := load_all()
	var pool: Array[ItemData] = []
	for item in all:
		if item.id not in owned:
			pool.append(item)
	if pool.is_empty():
		return null
	return pool[randi() % pool.size()]

static func find_by_id(id: String) -> ItemData:
	## Поиск предмета по id (нужно для загрузки сохранённого активного предмета).
	for item in load_all():
		if item.id == id:
			return item
	return null