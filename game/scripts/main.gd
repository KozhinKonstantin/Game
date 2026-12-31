extends Node2D
## Главная сцена прототипа: сразу кидает игрока в первую комнату.
## Позже здесь будут меню / title screen.

func _ready() -> void:
	GameState.hp = GameState.max_hp
	get_tree().change_scene_to_file(GameState.SCENE_ROOM)
