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

var _hurt_flash: ColorRect
var _hurt_tween: Tween
var _toast: Control                    # тост подобранного предмета

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.hp_changed.connect(_on_hp_changed)
	GameState.stats_changed.connect(queue_redraw)
	GameState.player_hurt.connect(_on_player_hurt)
	GameState.item_picked.connect(_show_item_toast)
	queue_redraw()
	_build_save_button()
	_build_hurt_flash()

func _show_item_toast(item: ItemData) -> void:
	## Тост предмета (п.1 роадмапа): название + описание на 2–3 с по центру сверху.
	if item == null:
		return
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	var box := VBoxContainer.new()
	box.name = "ItemToast"
	box.position = Vector2(size.x / 2.0 - 150.0, 44.0)
	box.size = Vector2(300.0, 44.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.text = item.title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color("d8c46a"))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 3)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var desc := Label.new()
	desc.text = item.description
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 9)
	desc.add_theme_color_override("font_color", Color("efe6d0"))
	desc.add_theme_color_override("font_outline_color", Color.BLACK)
	desc.add_theme_constant_override("outline_size", 3)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	box.add_child(desc)
	add_child(box)
	_toast = box
	# подержать 2.2 с и плавно растаять
	var t := create_tween()
	t.tween_interval(2.2)
	t.tween_property(box, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void:
		if is_instance_valid(box):
			box.queue_free()
		if _toast == box:
			_toast = null)

func _build_hurt_flash() -> void:
	## Красная вспышка по краям экрана, когда игрок получает урон.
	## Скрыта по умолчанию: невидимый ColorRect не тратит draw call.
	_hurt_flash = ColorRect.new()
	_hurt_flash.color = Color(0.85, 0.1, 0.1, 0.0)
	_hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_flash.visible = false
	add_child(_hurt_flash)

func _on_player_hurt(_amount: int) -> void:
	if _hurt_flash == null:
		return
	_hurt_flash.visible = true
	_hurt_flash.color.a = 0.4
	if _hurt_tween != null and _hurt_tween.is_valid():
		_hurt_tween.kill()
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_hurt_flash, "color:a", 0.0, 0.35)
	_hurt_tween.tween_callback(func() -> void: _hurt_flash.visible = false)

func _build_save_button() -> void:
	## Кнопка сохранения в правом нижнем углу (F5 тоже работает).
	## Правый угол — чтобы не перекрывать подпись «Этаж N» слева внизу.
	var btn := Button.new()
	btn.text = "Сохранить"
	btn.size = Vector2(90, 22)
	btn.position = Vector2(size.x - 96, size.y - 28)
	btn.add_theme_font_size_override("font_size", 10)
	btn.pressed.connect(_on_save_pressed)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(btn)

func _on_save_pressed() -> void:
	GameState.save_run()

func _on_hp_changed(_new_hp: int, _max_hp: int) -> void:
	queue_redraw()

var _last_dash_ratio := -1.0
var _last_active_ratio := -1.0

func _process(_delta: float) -> void:
	## Перерисовка только когда меняется откат рывка или перезарядка предмета
	## (иначе HUD стоит на месте).
	var p := get_tree().get_first_node_in_group("player")
	var ratio := 1.0
	if p != null and p.has_method("get_dash_cd_ratio"):
		ratio = p.get_dash_cd_ratio()
	var active_ratio := GameState.get_active_cd_ratio()
	if ratio != _last_dash_ratio or active_ratio != _last_active_ratio:
		_last_dash_ratio = ratio
		_last_active_ratio = active_ratio
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		GameState.save_run()
	# F11 — переключение фуллскрина: встроенное действие ui_toggle_fullscreen
	# (Godot 4.8), привязка задана в Input Map project.godot

func _draw() -> void:
	_draw_hearts()
	_draw_stats()
	_draw_dash()
	_draw_active_slot()
	_draw_floor_label()
	_draw_minimap()

func _draw_active_slot() -> void:
	## Слот активного предмета (Space) внизу по центру: инициал мутации +
	## затемняющая шторка перезарядки. Пустой слот — тусклая рамка.
	var font := ThemeDB.fallback_font
	var center := Vector2(size.x / 2.0, size.y - 20.0)
	var box := Rect2(center - Vector2(11, 11), Vector2(22, 22))
	draw_rect(box, Color(0, 0, 0, 0.45))
	var item: ItemData = GameState.active_item
	if item == null:
		draw_rect(box, Color(0.94, 0.90, 0.82, 0.25), false, 1.0)
		draw_string(font, box.position + Vector2(6, 15), "Space",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.94, 0.90, 0.82, 0.35))
		return
	draw_rect(box, Color("d8c46a"), false, 1.0)
	# инициал предмета по центру
	draw_string(font, Rect2(box.position, box.size), item.title.substr(0, 1),
		HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color("efe6d0"))
	# шторка перезарядки: сверху вниз по мере готовности
	var ratio := GameState.get_active_cd_ratio()
	if ratio > 0.0:
		draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * ratio)),
			Color(0, 0, 0, 0.6))
	else:
		# готов: подпись клавиши справа от слота (не упирается в низ экрана)
		draw_string(font, Vector2(box.end.x + 4, center.y + 3), "Space",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("7ad05a"))

func _draw_dash() -> void:
	## Индикатор рывка (Shift) под панелью статов: полоса готовности.
	## Зелёная и полная — рывок готов; жёлтая и растущая — идёт откат.
	var ready_ratio := 1.0
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("get_dash_cd_ratio"):
		ready_ratio = 1.0 - clampf(p.get_dash_cd_ratio(), 0.0, 1.0)
	var bar := Rect2(6.0, 116.0, 82.0, 4.0)
	draw_rect(bar, Color(0, 0, 0, 0.35))
	var col := Color("7ad05a") if ready_ratio >= 1.0 else Color("e8c84a")
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ready_ratio, bar.size.y)), col)
	var font := ThemeDB.fallback_font
	var text := "РЫВОК [Shift]" if ready_ratio >= 1.0 else "рывок..."
	draw_string(font, Vector2(6.0, 132.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.94, 0.90, 0.82, 0.65))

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

func _draw_stats() -> void:
	## Панель характеристик слева: иконка + цифра.
	## Значения берутся из игрока в сцене, фолбэк — базовые константы GameState.
	var font := ThemeDB.fallback_font
	var p := get_tree().get_first_node_in_group("player")
	var dmg := GameState.BASE_DAMAGE + GameState.dmg_bonus
	var rate := 1.0 / maxf(GameState.BASE_SHOOT_COOLDOWN, 0.01) + GameState.firerate_bonus
	var spd := GameState.BASE_SPEED + GameState.speed_bonus
	var rng_val := GameState.BASE_RANGE + GameState.range_bonus
	if p != null:
		dmg = p.damage + GameState.dmg_bonus
		rate = 1.0 / maxf(p.shoot_cooldown, 0.01) + GameState.firerate_bonus
		spd = p.speed + GameState.speed_bonus
		rng_val = p.bullet_lifetime + GameState.range_bonus
	var shots := 1 + GameState.shot_count_bonus

	var x := 8.0
	var y := 40.0
	var step := 15.0
	# подложка панели
	draw_rect(Rect2(x - 2, y - 12, 82, step * 5 + 6), Color(0, 0, 0, 0.35))
	var text_color := Color("efe6d0")

	# урон — красный кинжал
	_icon_dagger(Vector2(x + 6, y - 4))
	draw_string(font, Vector2(x + 16, y), "%.1f" % dmg,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_color)
	# скорострельность — жёлтая шеврон-стрелка
	_icon_firerate(Vector2(x + 6, y + step - 4))
	draw_string(font, Vector2(x + 16, y + step), "%.1f/сек" % rate,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_color)
	# скорость — зелёная молния
	_icon_speed(Vector2(x + 6, y + step * 2 - 4))
	draw_string(font, Vector2(x + 16, y + step * 2), "%d" % int(round(spd)),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_color)
	# дальность — голубая стрела
	_icon_range(Vector2(x + 6, y + step * 3 - 4))
	draw_string(font, Vector2(x + 16, y + step * 3), "%.1f c" % rng_val,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_color)
	# снаряды — оранжевые точки
	_icon_shots(Vector2(x + 6, y + step * 4 - 4))
	var shots_text := "x%d" % shots
	if GameState.piercing:
		shots_text += " прошив"
	draw_string(font, Vector2(x + 16, y + step * 4), shots_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, text_color)

func _icon_dagger(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-1.5, -5), c + Vector2(1.5, -5),
		c + Vector2(2.5, 1), c + Vector2(0, 5), c + Vector2(-2.5, 1),
	]), Color("e05a4f"))

func _icon_firerate(c: Vector2) -> void:
	var col := Color("e8c84a")
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-4, -4), c + Vector2(0, 0), c + Vector2(-4, 4),
		c + Vector2(-2, 4), c + Vector2(2, 0), c + Vector2(-2, -4),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(1, -4), c + Vector2(5, 0), c + Vector2(1, 4),
		c + Vector2(3, 4), c + Vector2(7, 0), c + Vector2(3, -4),
	]), col)

func _icon_speed(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(2, -6), c + Vector2(-3, 1), c + Vector2(-0.5, 1),
		c + Vector2(-2, 6), c + Vector2(3, -1), c + Vector2(0.5, -1),
	]), Color("7ad05a"))

func _icon_range(c: Vector2) -> void:
	var col := Color("6ab8d8")
	draw_line(c + Vector2(-5, 0), c + Vector2(3, 0), col, 1.5)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(1, -3), c + Vector2(5, 0), c + Vector2(1, 3),
	]), col)

func _icon_shots(c: Vector2) -> void:
	var col := Color("e8944a")
	for off in [-4.0, 0.0, 4.0]:
		draw_circle(c + Vector2(off, 0), 1.6, col)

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