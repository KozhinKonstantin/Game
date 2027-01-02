class_name ItemData
extends Resource
## Описание предмета-мутации. Создаётся через Filesystem -> Create -> Resource
## или в инспекторе; баланс правится без кода.

enum Kind { PASSIVE, ACTIVE }

@export var id: String                # "feromones", "toad_belly"...
@export var title: String             # "Феромоны тревоги"
@export_multiline var description: String
@export var kind: Kind = Kind.PASSIVE
@export var icon: Texture2D           # спрайт 16x16 из Aseprite
# --- пассивные статы (0 = не менять) ---
@export var dmg_bonus := 0.0
@export var firerate_bonus := 0.0     # выстрелов/сек
@export var speed_bonus := 0.0
@export var range_bonus := 0.0        # lifetime пульса, сек
@export var hp_bonus := 0             # в половинках сердец
# --- модификаторы выстрела ---
@export var shot_count := 0           # сколько ДОПОЛНИТЕЛЬНЫХ снарядов за выстрел
@export var spread_degrees := 0.0     # угол веера между крайними снарядами, градусы
@export var piercing := false         # пули прошивают врагов насквозь
# --- активные предметы (Kind.ACTIVE, клавиша Space) ---
@export var active_effect := ""       # "acid_spray" / "spore_nova" / "adrenaline"
@export var active_cooldown := 0.0    # перезарядка способности, сек
