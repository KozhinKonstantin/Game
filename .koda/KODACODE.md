# KODACODE.md — память проекта The Hive

## Правила работы с этим файлом (для ассистента)
- **ОБЯЗАТЕЛЬНО обновлять этот файл после каждого значимого изменения кода** (новая фича, изменение механик, багфикс).
- Держать запись выжимкой: что сделано, текущее состояние систем, бэклог. Не дублировать код.
- При старте новой сессии ориентироваться на этот файл, не перечитывать весь репозиторий заново.

## Проект
**The Hive (Улей)** — рогалик с видом сверху в духе Isaac, **Godot 4.8** (проект в `game/`, импортировать `game/project.godot`; `config/features="4.8"`).
Сеттинг: рой мутантов захватил био-комбинат; игрок — Санитар.

## Ключевые факты об архитектуре
- **Автолоад `GameState`** (`game/autoload/game_state.gd`): HP в половинках сердец, статы-бонусы от предметов (`dmg_bonus`, `firerate_bonus`, `speed_bonus`, `range_bonus`, `shot_count_bonus`, `spread_angle`, `piercing`), layout этажа, save/load в `user://run_save.json`. Сигналы: `hp_changed`, `stats_changed`, `player_hurt`. **Единственный источник базовых статов игрока**: `BASE_DAMAGE=3.4`, `BASE_SHOOT_COOLDOWN=0.25`, `BASE_SPEED=130`, `BASE_RANGE=2.0` — их используют `player.gd` (@export-дефолты) и `hud.gd`.
- **Автолоад `Sfx`** (`game/autoload/sfx.gd`): синтез звуков в коде (AudioStreamWAV 16-bit mono 22050 Гц, глиссандо + шум + огибающая, `_synth`/`_synth_arp`), пул из 8 AudioStreamPlayer, анти-спам 40 мс на звук, `PROCESS_MODE_ALWAYS` (звук в меню паузы). Вызов: `Sfx.play("shoot")`. Имена: shoot, enemy_hit, enemy_die, hurt, pickup, heal, spit, door, door_open, break, box_hit, boss_hit, boss_charge, boss_die, spawn, floor_exit, ui_click, game_over.
- **Комната** (`game/scripts/room.gd`): комната-экран **640×352 (40×22 тайла ровно)**, стены/двери/препятствия строятся программно из layout. Проём двери = 4 тайла (64px) ровно по центру стены (полуинтервал `[центр-half, центр+half)` в тайлах, НЕ absf). `show_damage_number()` — всплывающие числа урона. `_on_destructible_broken()` — обломки.
- **Слои коллизий** (`game/scripts/layers.gd`): PLAYER=1, ENEMY=2, WALL=4, PLAYER_BULLET=8, ENEMY_BULLET=16, HURTBOX=32, INTERACT=64, DOOR=128.
- **Предметы**: ресурс `ItemData` (`game/scripts/item_data.gd`), лежат в `game/data/items/*.tres` (12 штук), загружаются через `ItemDB` (статический класс, кэш). Поля модификаторов: `shot_count` (доп. снаряды), `spread_degrees` (веер), `piercing` (прошивание), `hp_bonus` (половинки сердец, бывает отрицательным).
- **HUD** (`game/scripts/hud.gd`): рисуется программно в `_draw()` — сердца, панель статов слева (иконки+цифры, фолбэк — `GameState.BASE_*`), мини-карта, красная вспышка при уроне игрока. F5 — сохранение.
- **Враги** (`enemy_beetle/fly/spider`, `boss_larva`): у всех есть `aggro_delay` (~1.2–1.5 c) — кулдаун «пробуждения» после входа игрока в комнату. Урон по ним показывает числа через родителя.
- **Разрушаемые объекты** (`destructible.gd/tscn`): ~45% препятствий комнаты, 10 HP, дроп сердца 10%.
- **Экран (Godot 4.8)**: фуллскрин и растяжение заданы в `project.godot`: `window/size/mode=4` (**Exclusive Fullscreen** — borderless mode=3 давал лаги/задержку ввода из-за DWM), `window/stretch/mode="viewport"`, `window/stretch/aspect="keep"`, `window/stretch/scale_mode="integer"` (ровные пиксели), `window/vsync/vsync_mode=1`, `application/run/max_fps=60`. Переключение — **встроенное действие `ui_toggle_fullscreen`** (4.8), привязки F11 и Alt+Enter в `[input]`. Кастомный `GameState.toggle_fullscreen()` удалён — не возвращать!

## Управление
WASD — движение, стрелки — стрельба (8 направлений), Enter — следующий этаж (отладка), F5 — сохранение, **F11 / Alt+Enter — фуллскрин** (встроенное действие `ui_toggle_fullscreen`, Godot 4.8), **Esc — пауза** (меню: продолжить / сохранить / выйти в меню).

## Что уже сделано (история изменений)
- Базовый прототип: генерация этажей, 3 типа врагов + босс, пьедесталы, сердца, люк на следующий этаж, сейвы.
- Кулдаун активации врагов после входа в комнату (aggro_delay, пульсация scale как намёк).
- Разрушаемые объекты с обломками и дропом.
- Предметы-модификаторы выстрела: `triple_gland` (3 снаряда), `piercing_stinger` (прошивание), `spore_launcher` (5 снарядов веером).
- HUD панель статов слева: урон, скорострельность, скорость, дальность, снаряды.
- Всплывающие числа урона (жёлтые по врагам, красные по игроку) + красная вспышка экрана.
- Полноэкранный режим: игра стартует в НАСТОЯЩЕМ fullscreen (`Window.MODE_FULLSCREEN` в title_screen.gd), F11 — переключение обратно в окно (встроенное `ui_toggle_fullscreen`, Godot 4.8), stretch `viewport`.
- Меню паузы (Esc): `pause_menu.gd/tscn`, логика в room.gd (`_toggle_pause`, `get_tree().paused`), выход в меню через `GameState.SCENE_TITLE`.

## TileMapLayer (сделано)
- `game/scripts/tileset_gen.gd` (class_name TilesetGen): программный тайловый атлас 16×16 (пол, верх/тело/низ стены, открытый проём), статический кэш. **Только отрисовка** — физики в TileSet программно в Godot 4 нет надёжного API. Картинки создаются через `Image.create_empty()` (не `Image.create()` — deprecated с 4.3).
- `room.gd`: пол и стены — TileMapLayer'ы (`_floor_layer`, `_wall_layer`), стена = внешняя рамка 2 тайла, проёмы дверей в `_wall_tile_at()` / `_refresh_walls()`. **Коллизия стен — отдельные StaticBody2D** в контейнере `_wall_collision`, перестраиваются при открытии дверей (`_rebuild_wall_collision` + `_wall_rects`).
- ВАЖНО: не пытаться настраивать физику тайлов через TileSet (метода `set_physics_layer_physics_settings` в Godot 4 нет).

## Найденные и исправленные баги (ревизия)
- **Тряска экрана не работала**: room.gd создавал `Camera2D.new()` без скрипта, а `shake()` есть только в `camera_shake.gd`. Теперь камера создаётся через `CameraShakeScript.new()`.
- **Камера дёргалась на паузе**: `_process` в camera_shake.gd теперь пропускает кадры при `get_tree().paused`.
- **Утечка материалов**: `_flash()` у всех врагов создавал новый CanvasItemMaterial на каждое попадание — теперь создаётся один раз.
- **ItemDB перечитывал диск** на каждый пьедестал — добавлен статический кэш.
- **Спам чисел урона**: при скоростреле/веере экран засыпал Label'ами — лимит 24 одновременно живых.
- **Препятствия перекрывались** друг с другом — добавлена проверка пересечения rect'ов.
- **Пауза + смерть**: game_over.gd теперь гарантирует снятие паузы.
- **`set_tile_render_layer` не существует**: `tileset_gen.gd` вызывал несуществующий метод TileSet — игра падала при запуске с «Invalid call. Nonexistent function 'set_tile_render_layer'». Строка удалена; порядок отрисовки «пол под стенами» обеспечивается порядком добавления TileMapLayer в room.gd (Floor раньше Walls).
- **Адаптация под Godot 4.8**: удалён кастомный `GameState.toggle_fullscreen()` и обработчики F11 в hud.gd/title_screen.gd — используется встроенное действие `ui_toggle_fullscreen` (привязки F11 и Alt+Enter в `[input]` project.godot); `Image.create()` → `Image.create_empty()` в tileset_gen.gd.
- **Двери криво + полоса внизу**: комната была 640×360 = 22.5 тайла (низ стены не в сетке), проём двери считался `absf(x - cx) < half` → 3 тайла (48px) со смещением. Исправлено: `ROOM = 640×352` (40×22 тайла), проём — полуинтервал `[cx-half, cx+half)` (ровно 64px по центру), `cx = COLS/2`, `cy = ROWS/2`, `half = DOOR_SIZE/TILE/2`.
- **Кнопка «Сохранить» перекрывала «Этаж N»**: перенесена в правый нижний угол (`size.x - 96`).
- **Игра не растягивалась на весь экран**: добавлены `window/size/mode=3`, `window/stretch/aspect="keep"` в project.godot; ручной `Window.MODE_FULLSCREEN` из title_screen.gd убран.
- **«Полоска» у ящиков**: в `destructible.gd` border/plank позиционировались как `-object_size/2 + ...` внутри `_visual` (который сам со смещением `-size/2`) → полоска уезжала влево. Теперь локальные координаты `0..object_size`: border внизу (`y = size.y - 2`), plank по центру (`y = size.y/2 - 1`).
- **Лаги в фуллскрине**: borderless Fullscreen (mode=3) + DWM-композитинг + нецелое масштабирование + неограниченный FPS. Исправлено: mode=4 (Exclusive Fullscreen), `stretch/scale_mode="integer"`, `vsync_mode=1`, `run/max_fps=60`. Пер-кадровые оптимизации: `camera_shake._process` не пишет position без тряски; `player._play_dir` вызывает `sprite.play()` только при смене направления (`_current_anim`); `room._physics_process` отсеивает двери по расстоянию (`_player`, DOOR_SIZE²) перед `get_overlapping_bodies()`; `_hurt_flash` скрыт (visible=false) вне вспышки, `_hurt_tween` переиспользуется (kill перед новым).

## Бэклог / идеи на будущее
- Вынести базовые статы игрока (damage, cooldown, speed, lifetime) из player.gd в GameState, чтобы HUD не дублировал константы. — **СДЕЛАНО** (`GameState.BASE_*`).
- Заменить программные ColorRect на TileMapLayer и реальные спрайты (Aseprite).
- Больше предметов-модификаторов (варианты выстрела) — **частично: +4 предмета** (wasp_wing, glass_gland, long_stinger, spider_eye).
- Звук, музыка. — **SFX синтез в коде сделано** (`autoload/sfx.gd`); остаётся музыка и замена синтеза на живые паки.
- Проверка запуска в Godot-редакторе (в терминале Godot не в PATH, автотесты не гонялись).
- Показ названия/описания взятого предмета (тост в HUD).
- Активные предметы (`ItemData.Kind.ACTIVE` есть, механики нет).

## История сессий
- **Сессия 2 (звук + баланс)**: добавлен автолоад `Sfx` (синтез 18 звуков, пул, анти-спам), вызовы `Sfx.play()` во всех игровых событиях (игрок, жуки/мухи/пауки, босс, ящики, двери, пьедестал, сердце, люк, меню, game over); `BASE_*` статы перенесены в GameState; +4 предмета (.tres). README/ROADMAP/KODACODE обновлены.
- **Сессия 3 (фикс запуска + Godot 4.8)**: удалён несуществующий `set_tile_render_layer` (краш при запуске); адаптация под 4.8 — встроенное `ui_toggle_fullscreen` (F11/Alt+Enter в Input Map) вместо кастомного `toggle_fullscreen()`, `Image.create_empty()`. README/KODACODE обновлены.
- **Сессия 4 (геометрия комнаты + фуллскрин)**: комната 640×352 (40×22 тайла), проём двери ровно 4 тайла по центру стены; ящики без «полоски» (локальные координаты); кнопка «Сохранить» в правый нижний угол; фуллскрин+stretch в project.godot (`window/size/mode=3`, `window/stretch/aspect="keep"`); в docs/ROADMAP.md записан глобальный план (этапы 1–3 + техдолг).
- **Сессия 5 (лаги в фуллскрине)**: mode=4 (Exclusive Fullscreen), scale_mode="integer", vsync=1, max_fps=60; пер-кадровые оптимизации в camera_shake/player/room/hud. README/KODACODE обновлены.