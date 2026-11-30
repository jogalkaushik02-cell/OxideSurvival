extends Node
## All audio is synthesised at runtime, so the game has sound with zero audio
## files and works completely offline.

const RATE := 22050
const POOL_SIZE := 10

var streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _ambient: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 90210
	_build_streams()
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_pool.append(player)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Ambient"
	_ambient.stream = streams.get("wind", null)
	add_child(_ambient)

func start_ambient() -> void:
	if _ambient != null and not _ambient.playing:
		_ambient.play()

func stop_ambient() -> void:
	if _ambient != null:
		_ambient.stop()

func set_master_volume(linear: float) -> void:
	var value := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(0, value <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))

func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _get_stream(sound)
	if stream == null:
		return
	var player: AudioStreamPlayer = null
	for candidate in _pool:
		if not candidate.playing:
			player = candidate
			break
	if player == null and not _pool.is_empty():
		player = _pool[0]
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch, 0.4, 2.0)
	player.play()

func play_at(sound: String, world_position: Vector3, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _get_stream(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = volume_db
	player.max_distance = 34.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	var root: Node = get_tree().current_scene
	if root == null:
		root = self
	root.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()

func stream_for(sound: String) -> AudioStream:
	return _get_stream(sound)

func _get_stream(sound: String) -> AudioStream:
	var value: Variant = streams.get(sound, null)
	if value is AudioStream:
		return value as AudioStream
	return null

func _build_streams() -> void:
	streams["chop"] = _make_chop()
	streams["hit"] = _make_hit()
	streams["swing"] = _make_swing()
	streams["pickup"] = _make_pickup()
	streams["craft"] = _make_craft()
	streams["place"] = _make_place()
	streams["eat"] = _make_eat()
	streams["wolf"] = _make_wolf()
	streams["death"] = _make_death()
	streams["click"] = _make_click()
	streams["wind"] = _make_wind()
	streams["fire"] = _make_fire()

func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var count := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var value := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(int(i) * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = count
	return stream

func _buffer(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * seconds))
	return samples

func _make_chop() -> AudioStreamWAV:
	var samples := _buffer(0.24)
	var last := 0.0
	for i in range(samples.size()):
		var t := float(i) / RATE
		var env := exp(-t * 16.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, 0.35)
		var body := sin(TAU * 170.0 * t) * 0.35
		samples[i] = (last * 0.6 + body) * env
	return _wav(samples)

func _make_hit() -> AudioStreamWAV:
	var samples := _buffer(0.20)
	for i in range(samples.size()):
		var t := float(i) / RATE
		var env := exp(-t * 20.0)
		samples[i] = (sin(TAU * 92.0 * t) * 0.55 + _rng.randf_range(-0.25, 0.25)) * env
	return _wav(samples)

func _make_swing() -> AudioStreamWAV:
	var samples := _buffer(0.18)
	var last := 0.0
	for i in range(samples.size()):
		var t := float(i) / RATE
		var env := sin(PI * t / 0.18)
		last = lerpf(last, _rng.randf_range(-1.0, 1.0), 0.18)
		samples[i] = last * env * 0.45
	return _wav(samples)

func _make_pickup() -> AudioStreamWAV:
	var samples := _buffer(0.20)
	for i in range(samples.size()):
		var t := float(i) / RATE
		var freq := 720.0 if t < 0.08 else 1040.0
		var local := fmod(t, 0.08)
		var env := exp(-local * 28.0)
		samples[i] = sin(TAU * freq * t) * env * 0.35
	return _wav(samples)

func _make_craft() -> AudioStreamWAV:
	var samples := _buffer(0.46)
	var notes := [440.0, 554.0, 659.0, 880.0]
	for i in range(samples.size()):
		var t := float(i) / RATE
		var index := mini(int(t / 0.10), notes.size() - 1)
		var freq: float = notes[index]
		var local := fmod(t, 0.10)
		var env := exp(-local * 18.0)
		samples[i] = sin(TAU * freq * t) * env * 0.28
	return _wav(samples)

func _make_place() -> AudioStreamWAV:
	var samples := _buffer(0.26)
	for i in range(samples.size()):
		var t := float(i) / RATE
		var env := exp(-t * 14.0)
		samples[i] = (sin(TAU * 70.0 * t) * 0.55 + _rng.randf_range(-0.15, 0.15)) * env
	return _wav(samples)

func _make_eat() -> AudioStreamWAV:
	var samples := _buffer(0.28)
	var last := 0.0
	for i in range(samples.size()):
		var t := float(i) / RATE
		var gate := 0.5 + 0.5 * sin(TAU * 18.0 * t)
		var env := exp(-t * 7.0) * gate
		last = lerpf(last, _rng.randf_range(-1.0, 1.0), 0.5)
		samples[i] = last * env * 0.4
	return _wav(samples)

func _make_wolf() -> AudioStreamWAV:
	var samples := _buffer(0.85)
	for i in range(samples.size()):
		var t := float(i) / RATE
		var freq := lerpf(190.0, 72.0, t / 0.85)
		var env := sin(PI * t / 0.85)
		var growl := sin(TAU * freq * t) * 0.4
		var rasp := _rng.randf_range(-0.2, 0.2)
		samples[i] = (growl + rasp) * env
	return _wav(samples)

func _make_death() -> AudioStreamWAV:
	var samples := _buffer(1.0)
	for i in range(samples.size()):
		var t := float(i) / RATE
		var freq := lerpf(220.0, 55.0, t)
		var env := exp(-t * 2.2)
		samples[i] = sin(TAU * freq * t) * env * 0.4
	return _wav(samples)

func _make_click() -> AudioStreamWAV:
	var samples := _buffer(0.07)
	for i in range(samples.size()):
		var t := float(i) / RATE
		samples[i] = sin(TAU * 1100.0 * t) * exp(-t * 55.0) * 0.25
	return _wav(samples)

func _make_wind() -> AudioStreamWAV:
	var samples := _buffer(4.0)
	var brown := 0.0
	for i in range(samples.size()):
		var t := float(i) / RATE
		brown = clampf(brown * 0.996 + _rng.randf_range(-1.0, 1.0) * 0.012, -1.0, 1.0)
		var swell := 0.55 + 0.25 * sin(TAU * 0.11 * t) + 0.12 * sin(TAU * 0.27 * t)
		samples[i] = brown * swell * 0.8
	return _wav(samples, true)

func _make_fire() -> AudioStreamWAV:
	var samples := _buffer(2.4)
	var hiss := 0.0
	for i in range(samples.size()):
		hiss = lerpf(hiss, _rng.randf_range(-1.0, 1.0), 0.12)
		var base := hiss * 0.10
		var pop := 0.0
		if _rng.randf() < 0.0012:
			pop = _rng.randf_range(0.25, 0.6)
		samples[i] = base + pop
	return _wav(samples, true)
