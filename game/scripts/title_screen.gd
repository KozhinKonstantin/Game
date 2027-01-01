extends Control
## Тайтл-скрин: Enter / Space — начать забег, Esc — выход.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# окно игры должно получить фокус клавиатуры, иначе Enter/Esc «не работают»
	if DisplayServer.get_name() != "headless":
		get_window().grab_focus()
		DisplayServer.window_move_to_foreground()
		# фуллскрин на старте задан в project.godot (window/size/mode=3),
		# растяжение с сохранением пропорций — window/stretch/aspect="keep".
		# F11 / Alt+Enter переключают режим (встроенное ui_toggle_fullscreen, 4.8)

	var backdrop := ColorRect.new()
	backdrop.color = Color("1a1d14")
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var title := Label.new()
	title.text = "УЛЕЙ\nThe Hive"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.offset_bottom = -80
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("d8c46a"))
	add_child(title)

	var hint := Label.new()
	hint.text = "Enter — начать    Esc — выход    F11 — во весь экран"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.offset_top = 60
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("efe6d0"))
	add_child(hint)

	# кнопки: focus_mode = NONE, чтобы они не перехватывали Enter у _unhandled_input
	var menu := VBoxContainer.new()
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", 6)
	menu.position = Vector2((640 - 160) / 2.0, 200)
	menu.custom_minimum_size = Vector2(160, 0)
	add_child(menu)

	if GameState.has_save():
		menu.add_child(_make_button("Продолжить забег", _on_continue_pressed))
	menu.add_child(_make_button("Новый забег", _on_start_pressed))
	menu.add_child(_make_button("Выход", _on_quit_pressed))

func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(160, 26)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(callback)
	return b

func _on_continue_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	if GameState.load_run():
		get_tree().change_scene_to_file(GameState.SCENE_ROOM)
	else:
		GameState.delete_save()

func _on_start_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	get_tree().change_scene_to_file(GameState.SCENE_MAIN)

func _on_quit_pressed() -> void:
	Sfx.play("ui_click", 0.0)
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	# F11 — встроенное действие ui_toggle_fullscreen (Godot 4.8), см. Input Map
	if event.is_action_pressed("ui_cancel"):
		_on_quit_pressed()
	elif event.is_action_pressed("ui_accept"):
		_on_start_pressed()