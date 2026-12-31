extends Node2D
## Главная сцена прототипа: сразу кидает игрока в первую комнату.
## Позже здесь будут меню / title screen.

func _ready() -> void:
	GameState.hp = GameState.max_hp
	# откладываем смену сцены: _ready вызывается во время добавления детей в дерево
	get_tree().change_scene_to_file.call_deferred(GameState.SCENE_ROOM)
