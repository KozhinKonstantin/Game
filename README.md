# The Hive (Улей) 🪰

Рогалик с видом сверху в духе *The Binding of Isaac*, движок **Godot 4.x**.
Сеттинг: рой мутантов захватил био-комбинат; вы — последний Санитар.

## Быстрый старт
1. Скачайте **Godot 4.3+** (стандартная версия, не .NET): godotengine.org/download
2. В менеджере проектов нажмите **Import** и выберите папку `game/` (файл `game/project.godot`).
3. Нажмите **F5** — прототип запускается без ассетов (вместо спрайтов — цветные многоугольники).
   - Движение: **WASD**, стрельба в 8 направлений: **стрелки**, Enter — следующий этаж (отладка).

## Структура
```
game/               # корень проекта Godot (импортировать эту папку)
├── project.godot   # настройки: 640x360, Nearest filter, input map, autoload
├── autoload/       # GameState — HP, предметы, этаж
├── scenes/         # main / room / player / beetle / bullet (.tscn)
├── scripts/        # логика: player, bullet, enemy_beetle, room, floor_generator, item_data
└── data/           # ресурсы предметов (.tres) — создаются через инспектор
docs/
├── SETTING.md      # сеттинг, этажи, список предметов
├── GODOT_SETUP.md  # пошаговая настройка редактора
└── ROADMAP.md      # план работ
```

## Инструментарий художника
- **Aseprite**: персонажи/враги/анимации; теги слоёв → автоматические анимации
  через расширение Godot «Aseprite import» (AssetLib).
- **Pixel Composer**: тайловые сетки комнат, палитра, UI-мокапы.

См. `docs/ROADMAP.md` — что делать дальше.
