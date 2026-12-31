extends Control
## HUD комнаты: сердца HP, номер этажа, мини-карта этажа.
## Рисуется программно (без ассетов) в _draw.

const HEART_FULL := Color("e05a4f")
const HEART_EMPTY := Color("3a3a30")
const HEART_SIZE := 9.0
const HEART_GAP := 26.0
const MAP_CELL := 7.0
const MAP_STEP := 11.0
const MAP_COLORS := {
	FloorGenerator.RoomType.START: Color("8a8a70"),
	FloorGenerator.RoomType.NORMAL: Color("6b8a4a"),
	FloorGenerator.RoomType.TREASURE: Color("d8c46a"),
	FloorGenerator.RoomType.BOSS: Color("c0443c"),
	FloorGenerator.RoomType.CURSED: Color("ff5fbf"),
	FloorGenerator.RoomType.SECRET: Color("4a3a6a"),
}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.hp_changed.connect(_on_hp_changed)
	queue_redraw()
	_build_save_button()

func _build_save_button() -> void:
	## Кнопка сохранения в левом нижнем углу (F5 тоже работает).
	var btn := Button.new()
	btn.text = "Сохранить"
	btn.size = Vector2(90, 22)
	btn.position = Vector2(6, size.y - 28)
	btn.add_theme_font_size_override("font_size", 10)
	btn.pressed.connect(_on_save_pressed)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(btn)

func _on_save_pressed() -> void:
	GameState.save_run()

func _on_hp_changed(_new_hp: int, _max_hp: int) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		GameState.save_run()

func _draw() -> void:
	_draw_hearts()
	_draw_floor_label()
	_draw_minimap()

func _draw_hearts() -> void:
	var halves := GameState.max_hp
	var hearts := int(ceil(halves / 2.0))
	for i in hearts:
		var center := Vector2(18.0 + i * HEART_GAP, 18.0)
		_draw_heart(center, HEART_EMPTY, false)
		var hp_left := GameState.hp - i * 2
		if hp_left >= 2:
			_draw_heart(center, HEART_FULL, false)
		elif hp_left == 1:
			_draw_heart(center, HEART_FULL, true)

func _draw_heart(center: Vector2, color: Color, half: bool) -> void:
	var s := HEART_SIZE
	if half:
		# левая половина сердца
		var pts := PackedVector2Array([
			center + Vector2(-s, -s * 0.35),
			center + Vector2(-s, -s * 0.95),
			center + Vector2(-s * 0.5, -s * 1.15),
			center + Vector2(0, -s * 0.7),
			center + Vector2(0, s),
		])
		draw_colored_polygon(pts, color)
	else:
		var pts := PackedVector2Array([
			center + Vector2(-s, -s * 0.35),
			center + Vector2(-s, -s * 0.95),
			center + Vector2(-s * 0.5, -s * 1.15),
			center + Vector2(0, -s * 0.7),
			center + Vector2(s * 0.5, -s * 1.15),
			center + Vector2(s, -s * 0.95),
			center + Vector2(s, -s * 0.35),
			center + Vector2(0, s),
		])
		draw_colored_polygon(pts, color)

func _draw_floor_label() -> void:
	var font := ThemeDB.fallback_font
	var text := "Этаж %d" % GameState.floor_number
	draw_string(font, Vector2(14, size.y - 12), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("efe6d0"))

func _draw_minimap() -> void:
	var cell_size := Vector2(MAP_CELL, MAP_CELL)
	# центр мини-карты сдвинут так, чтобы соседние клетки влезали со всех сторон
	var origin := Vector2(size.x - 14.0 - MAP_STEP * 3.0, 14.0 + MAP_STEP * 3.0)
	for cell in GameState.layout:
		var offset := Vector2(cell - GameState.current_cell) * MAP_STEP
		# рисуем только ближние клетки, чтобы карта не вылезала за экран
		if absf(offset.x) > MAP_STEP * 3.0 or absf(offset.y) > MAP_STEP * 3.0:
			continue
		var pos := origin + offset
		var room_type: int = GameState.layout[cell]
		var color: Color = MAP_COLORS.get(room_type, MAP_COLORS[FloorGenerator.RoomType.NORMAL])
		draw_rect(Rect2(pos - cell_size / 2.0, cell_size), color)
		if cell == GameState.current_cell:
			draw_rect(Rect2(pos - cell_size / 2.0, cell_size), Color("efe6d0"), false, 1.0)