extends CanvasLayer
## Меню паузы (Esc): затемнение экрана + кнопки.
## Кнопки строятся программно, как и остальной UI прототипа.

signal resumed
signal quit_to_title

var _buttons: VBoxContainer

func _ready() -> void:
	layer = 100
	# обработка работает и на паузе
	process_mode = Node.PROCESS_MODE_ALWAYS

	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.6)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.offset_bottom = -60
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("d8c46a"))
	add_child(title)

	_buttons = VBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 6)
	_buttons.position = Vector2((640 - 180) / 2.0, 190)
	_buttons.custom_minimum_size = Vector2(180, 0)
	add_child(_buttons)

	_buttons.add_child(_make_button("Продолжить", _on_resume_pressed))
	_buttons.add_child(_make_button("Сохранить", _on_save_pressed))
	_buttons.add_child(_make_button("Выйти в меню", _on_quit_pressed))

func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(180, 26)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(callback)
	return b

func _unhandled_input(event: InputEvent) -> void:
	# Esc — тоже «Продолжить»
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_on_resume_pressed()

func _on_resume_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	resumed.emit()

func _on_save_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	GameState.save_run()

func _on_quit_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	GameState.save_run()
	quit_to_title.emit()