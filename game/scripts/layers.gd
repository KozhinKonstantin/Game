class_name Layers
extends RefCounted
## Битовые маски коллизий проекта.
## Правило: тело/area participates, если (its mask & other layer) != 0
## И (other mask & its layer) != 0.

const PLAYER := 1          # CharacterBody2D игрока
const ENEMY := 2           # CharacterBody2D врагов
const WALL := 4            # StaticBody2D стен
const PLAYER_BULLET := 8   # Area2D пуль игрока
const ENEMY_BULLET := 16   # Area2D вражеских пуль
const HURTBOX := 32        # Area2D «уязвимости» игрока
const INTERACT := 64       # Area2D интерактивов: пьедесталы, сердца, люки
const DOOR := 128          # Area2D триггеров дверей