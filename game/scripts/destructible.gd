extends StaticBody2D
## Разрушаемый объект (ящик/камень): блокирует movement и пули,
## разрушается выстрелами игрока, при поломке оставляет обломки
## и с небольшим шансом дропает сердце.

@export var object_size := Vector2(36, 36)
@export var object_color := Color("6a5233")
@export var hp := 10.0
@export var heart_drop_chance := 0.1

const HEART_SCENE := preload("res://scenes/heart.tscn")

var _visual: ColorRect

func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = Layers.WALL
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = object_size
	shape.shape = rect
	add_child(shape)

	# ящик отбрасывает тень от фонаря игрока (Light2D shadow)
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	var h := object_size / 2.0
	poly.polygon = PackedVector2Array([
		Vector2(-h.x, -h.y), Vector2(h.x, -h.y),
		Vector2(h.x, h.y), Vector2(-h.x, h.y),
	])
	occ.occluder = poly
	add_child(occ)

	_visual = ColorRect.new()
	_visual.color = object_color
	_visual.size = object_size
	_visual.position = -object_size / 2.0
	add_child(_visual)
	# тёмная рамка + «доски», чтобы объект читался как ящик.
	# ВАЖНО: координаты дочерних ColorRect — внутри _visual (0..object_size),
	# а не в глобальных координатах объекта (иначе полоски уезжают влево).
	var border := ColorRect.new()
	border.color = object_color.darkened(0.45)
	border.size = Vector2(object_size.x, 2)
	border.position = Vector2(0, object_size.y - 2)      # нижняя тёмная кромка
	_visual.add_child(border)
	var plank := ColorRect.new()
	plank.color = object_color.darkened(0.3)
	plank.size = Vector2(object_size.x, 2)
	plank.position = Vector2(0, object_size.y / 2.0 - 1)  # доска по центру
	_visual.add_child(plank)

func take_damage(dmg: float) -> void:
	hp -= dmg
	_flash()
	Sfx.play("box_hit")
	if hp <= 0.0:
		_break()

func _break() -> void:
	Sfx.play("break")
	if get_parent() != null and get_parent().has_method("_on_destructible_broken"):
		get_parent()._on_destructible_broken(global_position, object_color)
	if randf() < heart_drop_chance:
		var heart := HEART_SCENE.instantiate()
		heart.global_position = global_position
		get_parent().add_child(heart)
	queue_free()

func _flash() -> void:
	if _visual == null:
		return
	_visual.modulate = Color(2.5, 2.5, 2.5)
	var t := create_tween()
	t.tween_property(_visual, "modulate", Color.WHITE, 0.1)