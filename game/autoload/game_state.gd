extends Node
## Autoload GameState — глобальное состояние забега (run).
## Хранит HP, предметы, текущий этаж; переключает сцены.

const SCENE_ROOM := "res://scenes/room.tscn"
const SCENE_MAIN := "res://scenes/main.tscn"

signal hp_changed(new_hp: int, max_hp: int)

var max_hp := 6              # в «половинках сердец», как в Айзеке
var hp := 6
var floor_number := 1
var owned_items: Array[String] = []   # id предметов из data/items

func heal(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)

func take_damage(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		get_tree().change_scene_to_file(SCENE_MAIN)  # TODO: экран Game Over

func add_item(id: String) -> void:
	if id not in owned_items:
		owned_items.append(id)
		# TODO: применить пассивные статы предмета к игроку

func next_floor() -> void:
	floor_number += 1
	get_tree().change_scene_to_file(SCENE_ROOM)
