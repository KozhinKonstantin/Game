extends Node2D
## Простые партиклы: зелёная кровь при попадании/смерти врага.

const PARTICLE_COUNT := 6
const PARTICLE_LIFETIME := 0.4

var _particles: Array = []
var _damage_numbers := 0              # счётчик живых чисел урона (лимит на экран)

func _ready() -> void:
	z_index = 10

func spawn_blood(pos: Vector2) -> void:
	for i in PARTICLE_COUNT:
		var p := ColorRect.new()
		p.color = Color("4a7a3a")
		p.size = Vector2(3, 3)
		p.position = pos
		add_child(p)
		var vel := Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(40, 100)
		_particles.append({"node": p, "vel": vel, "life": PARTICLE_LIFETIME})

func spawn_debris(pos: Vector2, color: Color) -> void:
	## Обломки разрушаемых объектов: щепки цвета объекта.
	for i in PARTICLE_COUNT + 2:
		var p := ColorRect.new()
		p.color = color.darkened(randf_range(0.0, 0.3))
		p.size = Vector2(3, 3)
		p.position = pos
		add_child(p)
		var vel := Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(50, 120)
		_particles.append({"node": p, "vel": vel, "life": PARTICLE_LIFETIME})

func spawn_damage_number(pos: Vector2, amount: float, color: Color, font_size: int = 10) -> void:
	## Всплывающее число урона: поднимается вверх и тает.
	# при шквале попаданий (веер, скорострел) не заспамливаем экран
	if _damage_numbers >= 24:
		return
	_damage_numbers += 1
	var l := Label.new()
	l.text = str(int(round(amount)))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos + Vector2(randf_range(-5, 5), -10)
	l.z_index = 20
	add_child(l)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 16.0, 0.6)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.chain().tween_callback(func() -> void:
		l.queue_free()
		_damage_numbers -= 1)

func _process(delta: float) -> void:
	# без частиц не аллоцируем массив каждый кадр
	if _particles.is_empty():
		return
	var to_remove: Array = []
	for data in _particles:
		var node: ColorRect = data.node
		if not is_instance_valid(node):
			to_remove.append(data)
			continue
		data.life -= delta
		if data.life <= 0.0:
			node.queue_free()
			to_remove.append(data)
			continue
		node.position += data.vel * delta
		node.modulate.a = data.life / PARTICLE_LIFETIME
	for data in to_remove:
		_particles.erase(data)