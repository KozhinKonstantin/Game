extends Control
## Тайтл-скрин: Enter / Space — начать забег, Esc — выход.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.color = Color("1a1d14")
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var title := Label.new()
	title.text = "УЛЕЙ\nThe Hive"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("d8c46a"))
	add_child(title)

	var hint := Label.new()
	hint.text = "Enter — начать    Esc — выход"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.offset_top = 60
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("efe6d0"))
	add_child(hint)

	if GameState.has_save():
		var cont := Button.new()
		cont.text = "Продолжить забег"
		cont.size = Vector2(160, 26)
		cont.position = Vector2((640 - 160) / 2.0, 180)
		cont.add_theme_font_size_override("font_size", 12)
		cont.pressed.connect(_on_continue_pressed)
		add_child(cont)

func _on_continue_pressed() -> void:
	if GameState.load_run():
		get_tree().change_scene_to_file(GameState.SCENE_ROOM)
	else:
		GameState.delete_save()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file(GameState.SCENE_MAIN)