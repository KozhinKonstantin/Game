class_name LightGen
extends RefCounted
## Программная радиальная градиент-текстура для PointLight2D (без ассетов).
## Кэшируется статически: строится один раз за запуск игры.

static var _glow: ImageTexture

static func get_glow() -> ImageTexture:
	if _glow != null:
		return _glow
	var size := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(center) / center.x   # 0..1
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a   # мягкое затухание к краю
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_glow = ImageTexture.create_from_image(img)
	return _glow