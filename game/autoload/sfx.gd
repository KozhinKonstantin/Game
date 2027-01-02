extends Node
## Autoload Sfx — звуковые эффекты, синтезируемые в коде (без внешних ассетов).
## При старте генерируются AudioStreamWAV (16 бит, моно, 22050 Гц) и кладутся
## в пул AudioStreamPlayer'ов. Использование: Sfx.play("shoot").
## Анти-спам: один и тот же звук не играет чаще, чем раз в MIN_INTERVAL_MS,
## чтобы веер снарядов/попадания не превращались в кашу.

const MIX_RATE := 22050
const POOL_SIZE := 8
const MIN_INTERVAL_MS := 40

var _streams: Dictionary = {}          # String -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _last_played: Dictionary = {}      # String -> msec последнего проигрывания

func _ready() -> void:
	# звук должен работать и в меню паузы (дерево на паузе)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build_streams()

func play(sound: String, pitch_variation := 0.06) -> void:
	## Проигрывает синтезированный звук по имени. Неизвестное имя игнорируется.
	var stream: AudioStreamWAV = _streams.get(sound)
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -10000)) < MIN_INTERVAL_MS:
		return
	_last_played[sound] = now
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()

func _build_streams() -> void:
	# выстрел: короткий нисходящий «пик» с шумом
	_streams["shoot"] = _synth(760.0, 240.0, 0.09, 0.22, 0.25, "square")
	# попадание по врагу: тупой щелчок
	_streams["enemy_hit"] = _synth(320.0, 120.0, 0.06, 0.30, 0.55, "sine")
	# смерть врага: падение тона + шум
	_streams["enemy_die"] = _synth(420.0, 70.0, 0.24, 0.36, 0.45, "saw")
	# урон игроку: низкий болезненный тон
	_streams["hurt"] = _synth(220.0, 60.0, 0.32, 0.45, 0.20, "saw")
	# подбор предмета: восходящее арпеджио
	_streams["pickup"] = _synth_arp([440.0, 660.0, 880.0], 0.10, 0.40)
	# лечение: мягкое восходящее «блип»
	_streams["heal"] = _synth(420.0, 840.0, 0.22, 0.35, 0.0, "sine")
	# плевок паука
	_streams["spit"] = _synth(520.0, 180.0, 0.14, 0.26, 0.55, "sine")
	# рывок игрока: короткий восходящий свист
	_streams["dash"] = _synth(300.0, 780.0, 0.12, 0.24, 0.45, "sine")
	# радиальный залп босса: низкий «плюх» с шумом
	_streams["boss_spit"] = _synth(260.0, 70.0, 0.28, 0.34, 0.50, "saw")
	# активный предмет сработал: мощный восходящий «zap»
	_streams["item_active"] = _synth(180.0, 920.0, 0.28, 0.34, 0.20, "square")
	# отказ (предмета нет / идёт перезарядка): короткий низкий «бзз»
	_streams["ui_deny"] = _synth(160.0, 110.0, 0.09, 0.20, 0.10, "square")
	# переход через дверь
	_streams["door"] = _synth(150.0, 90.0, 0.26, 0.30, 0.30, "sine")
	# комната зачищена — двери открылись
	_streams["door_open"] = _synth(180.0, 360.0, 0.30, 0.28, 0.15, "sine")
	# поломка ящика
	_streams["break"] = _synth(200.0, 60.0, 0.18, 0.42, 0.85, "sine")
	# удар по ящику/камню
	_streams["box_hit"] = _synth(180.0, 110.0, 0.07, 0.26, 0.40, "sine")
	# босс: попадание, таран, смерть, спавн прислужников
	_streams["boss_hit"] = _synth(150.0, 70.0, 0.09, 0.32, 0.35, "saw")
	_streams["boss_charge"] = _synth(80.0, 240.0, 0.38, 0.34, 0.15, "saw")
	_streams["boss_die"] = _synth(240.0, 35.0, 0.75, 0.50, 0.35, "saw")
	_streams["spawn"] = _synth(300.0, 520.0, 0.14, 0.25, 0.30, "square")
	# люк на следующий этаж
	_streams["floor_exit"] = _synth(300.0, 900.0, 0.45, 0.38, 0.0, "sine")
	# клик в меню
	_streams["ui_click"] = _synth(600.0, 480.0, 0.06, 0.25, 0.0, "square")
	# смерть игрока
	_streams["game_over"] = _synth(320.0, 40.0, 0.9, 0.45, 0.20, "saw")

func _synth(freq_start: float, freq_end: float, duration: float, volume: float, noise_mix: float, wave: String) -> AudioStreamWAV:
	## Простой однотональный синтез: глиссандо freq_start -> freq_end,
	## форма волны (sine/square/saw), примесь белого шума, огибающая атака+спад.
	var frames := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:%s" % [freq_start, freq_end, duration])
	for i in frames:
		var t := float(i) / float(frames)
		var freq := lerpf(freq_start, freq_end, t)
		phase = fmod(phase + TAU * freq / float(MIX_RATE), TAU)
		var sample := 0.0
		match wave:
			"square": sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw": sample = (phase / TAU) * 2.0 - 1.0
			_: sample = sin(phase)
		if noise_mix > 0.0:
			sample = lerpf(sample, rng.randf_range(-1.0, 1.0), noise_mix)
		# огибающая: быстрая атака 2% + экспоненциальный спад
		var attack := minf(t / 0.02, 1.0)
		var env := attack * pow(1.0 - t, 1.6)
		var v := int(clampf(sample * env * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _wrap_stream(data)

func _synth_arp(freqs: Array, note_duration: float, volume: float) -> AudioStreamWAV:
	## Арпеджио: несколько тонов подряд (например, подбор предмета).
	var note_frames := int(MIX_RATE * note_duration)
	var frames := note_frames * freqs.size()
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in frames:
		var note_index := mini(i / note_frames, freqs.size() - 1)
		var local_t := float(i % note_frames) / float(note_frames)
		var freq: float = freqs[note_index]
		phase = fmod(phase + TAU * freq / float(MIX_RATE), TAU)
		var attack := minf(local_t / 0.05, 1.0)
		var env := attack * pow(1.0 - local_t, 1.2)
		var v := int(clampf(sin(phase) * env * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _wrap_stream(data)

func _wrap_stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
