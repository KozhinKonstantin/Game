extends Control
## Экран смерти. R — начать заново, Esc — выход.

func _ready() -> void:
	# на случай, если в забеге умерли на паузе — гарантированно снять её
	get_tree().paused = false
	Sfx.play("game_over", 0.0)
	# кнопка «заново» — вся область экрана
	var label := Label.new()
	label.text = "ВЫ ПОГИБЛИ\n\nНажмите R, чтобы начать заново"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 20)
	add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		get_tree().change_scene_to_file(GameState.SCENE_MAIN)