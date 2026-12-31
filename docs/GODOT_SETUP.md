# Настройка Godot 4 для пиксельного рогалика ( Binding of Isaac-like )

## 1. Установка
- Скачайте **Godot 4.x стабильный** (не .NET-версию, если не планируете C#)
  с godotengine.org. Для пиксель-арта и GDScript достаточно обычной сборки.
- Создайте проект: **New Project → Forward+** или лучше **Mobile** / даже
  **Compatibility** — для 2D-пиксель-арта Compatibility (GL Common) лёгче и
  стабильнее на слабых ПК. Тестировать билды можно на любом.

## 2. Проект-настройки (Project Settings)

### Display / Window (базовое разрешение)
Isaac-подобная игра = один экран комнаты. Ставим маленькое «виртуальное»
разрешение и масштабируем:
```
display/window/size/viewport_width      = 640
display/window/size/viewport_height     = 360   # 16:9, кратно 16-пиксельной сетке
display/window/stretch/mode             = viewport
display/window/stretch/aspect           = keep
```
Итог: игра рисуется в 640x360 и целочисленно растягивается — пиксели ровные.
(Если тайлы 32px и комната 15x9 тайлов + стены — возьмите 800x480 или 960x540.)

### Пиксельная чёткость
```
display/window/handhelds/vr_mode...     — не трогаем
rendering/textures/canvas_textures/default_texture_filter = Nearest
```
**Обязательно**: иначе спрайты будут мыльными при увеличении. Если где-то
нужен HUD с гладким шрифтом — у конкретного узла переключите фильтр обратно.

### Рендер
```
rendering/2d/snap/snap_2d_transforms_to_pixel = true   # дёрганье мелких спрайтов меньше
rendering/anti_aliasing/quality/msaa_2d       = Disabled
```
`snap_2d_vertices_to_pixel` — по вкусу; трансформации обычно достаточно.

### Input Map (стрельба в 8 направлений как в Isaac)
Создайте действия: `move_up/down/left/right` (WASD + стрелки) и
`shoot_up/down/left/right` (стрелки, если движение на WASD). Геймпад:
`shoot_*` привяжите к левому стику (Axis values), `dash` — к Right Trigger.

### Rendering → Textures
```
textures/vram_compression/import_etc2_astc = включите только если нужен мобильный билд
```

## 3. Структура папок
```
res://
├── autoload/        # GameState.gd, AudioDirector.gd, SaveManager.gd (проектные синглтоны)
├── scenes/
│   ├── player/  enemies/  rooms/  items/  ui/  main/
├── resources/       # .tres: RoomTemplate, ItemData, EnemyData (кастомные Resource)
├── sprites/         # из Aseprite (.png + атласы), tilesets/
├── audio/
└── shaders/         # pixel-perfect постобработка, vignette
```
Совет: данные предметов/врагов делайте через **кастомные Resource**
(`class_name ItemData extends Resource`) — редактируются в инспекторе как
литералы, легко балансировать без кода. Это то же, на чём построен контент Isaac-клонов.

## 4. Ключевые узлы для жанра
- **Player**: `CharacterBody2D` + `CollisionShape2D` (маленький хитбокс, как в Isaac!) + `AnimatedSprite2D`. Движение — `velocity` + `move_and_slide()`.
- **Пули**: `Area2D` с `timer`-lifetime, pooling (Array свободных пуль) — их тысячи.
- **Комната**: `TileMapLayer` (в 4.3+ вместо TileMap) для пола/стен + точки спавна врагов (`Marker2D`) + двери (`InstancePlaceholder`).
- **Переход между комнатами**: камера `Camera2D` c `position_smoothing` выкл; переход — мгновенный (как в Isaac) или шейдер-затемнение.
- **Процеденная генерация этажа**: граф комнат (GridGraph, случайный обход) — отдельный скрипт-генератор, хранит seed. `RandomNumberGenerator.new()` с seed → ран реплеится (как seeds в Isaac).
- **Анимация врагов/мерцание при уроне**: `CanvasItem.material` + `hit_flash` шейдер (одноканальный white flash).

## 5. Импорт из Aseprite
Вариант А (рекомендую): плагин **Aseprite Godot Importer**
(https://github.com/aegisxy/aseprite-godot-import-plugin или built-in с 4.4:
Godot 4.4 умеет импортировать .aseprite напрямую через расширения).
- Godot 4.4+: `Project → Tools → Manage Extensions → "Aseprite import"` —
  тогда `.aseprite`-файл кладётся в res:// и сам создаёт `AnimatedSprite2D`
  со всеми тегами/направлениями (теги Aseprite = анимации!).
- Экспорт вручную: File → Export Sprite Sheet → Rows/Columns, галка
  "By nine slices" не нужна; метаданные JSON рядом с PNG.
Настройки импорта PNG: `Filter = off` (ставится автоматически из-за
default_texture_filter=Nearest, но проверьте на каждом атласе).

## 6. Пайплайн с Pixel Composer
- Делайте **тайловые сетки комнат** (пол/стены/декор) в PC: он удобнее для
  ассемблинга больших спрайтшитов и UI-мокапов.
- Анимации персонажей — в Aseprite (timeline + tags), экспорт в Godot.
- Палитру держите фиксированной (Recolor/Palette mode в Aseprite), ~32 цвета
  на всю игру — стиль и скорость итераций.
- Размер спрайта игрока: 16x24 или 24x32 px при тайле 16px.

## 7. Полезные плагины (AssetLib, ставятся из редактора)
- **Aseprite import** (см. выше)
- **Phantom Camera** — превью камеры в редакторе
- **Dialogic 2** — если захотите диалоги/NPC
- **GDQuest Tweener easing / Dungeon generator** — опционально

## 8. Версионирование
- `git init` уже есть. Добавьте `.gitignore`:
```
.godot/
*.import.tmp
export_presets.cfg   # если там ключи подписи (или коммитьте без секретов)
```
- Коммитьте `project.godot`, `*.tscn`, `*.tres`, ассеты. Формат сцен — text,
  конфликты решаются нормально.

## 9. План первых 7 дней
1. День 1: настройки выше + сцена `Room.tscn` (TileMapLayer, границы).
2. День 2: CharacterBody2D-игрок, 8-направленная стрельба пулями-Area2D.
3. День 3: враг-«жук» (Chase-логика), смерть, дроп.
4. День 4: зачистка → двери → переход в следующую комнату (без генерации).
5. День 5: генератор этажа (граф 6–10 комнат, seed).
6. День 6: HP-система (сердца как ресурс-Resource), предметы-модификаторы.
7. День 7: босс-комната + победный луп. MVP готов.
