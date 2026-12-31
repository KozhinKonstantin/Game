extends Node2D
## Простые партиклы: зелёная кровь при попадании/смерти врага.

const PARTICLE_COUNT := 6
const PARTICLE_LIFETIME := 0.4

var _particles: Array = []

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

func _process(delta: float) -> void:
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