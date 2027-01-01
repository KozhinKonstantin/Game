class_name TilesetGen
extends RefCounted
## Генерация тайлового атласа для комнат ПРОГРАММНО (без внешних ассетов).
## Тайлы 16x16: пол, стена (верх/тело/низ), открытый проём двери.
## Кэш статический: атлас строится один раз за запуск игры.

const TILE := 16

enum Tile { FLOOR, WALL_TOP, WALL_BODY, WALL_BOTTOM, DOOR_OPEN }

static var _atlas: TileSet

static func get_atlas() -> TileSet:
	if _atlas != null:
		return _atlas
	_atlas = _build()
	return _atlas

static func _build() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)

	# один атлас-текстура: тайлы в ряд по 16px
	var images: Array[Image] = [
		_make_floor(),
		_make_wall_top(),
		_make_wall_body(),
		_make_wall_bottom(),
		_make_door_open(),
	]
	var atlas := ImageTexture.create_from_image(_concat_horizontal(images))
	var source := TileSetAtlasSource.new()
	source.texture = atlas
	for i in images.size():
		source.create_tile(Vector2i(i, 0))
	ts.add_source(source, 0)

	# ВАЖНО: атлас только для ОТРИСОВКИ. Коллизия стен делается отдельными
	# StaticBody2D в room.gd — физический слой TileSet программно в Godot 4
	# надёжно не настраивается (нет публичного API для формы тайла).
	# Порядок отрисовки «пол под стенами» задаётся порядком добавления
	# TileMapLayer в room.gd (Floor добавляется раньше Walls).
	return ts

static func _concat_horizontal(images: Array[Image]) -> Image:
	var w := TILE * images.size()
	var out := Image.create_empty(w, TILE, false, Image.FORMAT_RGBA8)
	for i in images.size():
		out.blit_rect(images[i], Rect2i(0, 0, TILE, TILE), Vector2i(i * TILE, 0))
	return out

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, c)

static func _make_floor() -> Image:
	## Грязно-болотный пол с редкими пятнами.
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var base := Color("3a3f2b")
	for y in TILE:
		for x in TILE:
			var c := base
			var r := rng.randf()
			if r < 0.06:
				c = Color("343927")
			elif r < 0.10:
				c = Color("40452f")
			_px(img, x, y, c)
	return img

static func _make_wall_top() -> Image:
	## Верхняя кромка стены: светлая полоса + кирпичная кладка.
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var base := Color("5c4a2e")
	for y in TILE:
		for x in TILE:
			var c := base
			if y < 2:
				c = Color("7a6238")            # подсветка кромки
			elif y >= TILE - 2:
				c = Color("4a3a24")            # тень низа
			elif y == 7 or y == 15:
				c = Color("463722")            # шов кладки
			elif (y % 8) < 7 and ((x + (8 if y >= 8 else 0)) % 16) == 15:
				c = Color("463722")            # вертикальные швы в шахматном порядке
			_px(img, x, y, c)
	return img

static func _make_wall_body() -> Image:
	## Тело стены: та же кладка, темнее.
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var base := Color("54432a")
	for y in TILE:
		for x in TILE:
			var c := base
			if y == 7 or y == 15:
				c = Color("40321f")
			elif (y % 8) < 7 and ((x + (8 if y >= 8 else 0)) % 16) == 15:
				c = Color("40321f")
			_px(img, x, y, c)
	return img

static func _make_wall_bottom() -> Image:
	## Нижняя кромка стены: тёмная.
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var base := Color("4a3a24")
	for y in TILE:
		for x in TILE:
			var c := base
			if y >= TILE - 3:
				c = Color("3a2d1c")
			_px(img, x, y, c)
	return img

static func _make_door_open() -> Image:
	## Открытый проём: тёмный пол дверного проёма (визуально «дыра»).
	var img := Image.create_empty(TILE, TILE, false, Image.FORMAT_RGBA8)
	var base := Color("24281c")
	for y in TILE:
		for x in TILE:
			var c := base
			if y < 2 or y >= TILE - 2 or x < 1 or x >= TILE - 1:
				c = Color("1a1d14")
			_px(img, x, y, c)
	return img