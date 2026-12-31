extends Camera2D
## Тряска экрана: вызывается из любого места через CameraShake.shake().

var _shake_intensity := 0.0
var _shake_decay := 0.0
var _base_pos := Vector2.ZERO

func _ready() -> void:
	_base_pos = position

func shake(intensity: float, duration: float = 0.15) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_decay = duration

func _process(delta: float) -> void:
	if _shake_intensity <= 0.0:
		position = _base_pos
		return
	_shake_intensity = maxf(_shake_intensity - delta * (_shake_intensity / _shake_decay), 0.0)
	var offset := Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	) * _shake_intensity
	position = _base_pos + offset