extends Node
## Prosedürel ses efektleri (dış dosya yok): pompalı, tabanca, sopa, darbe, yaralanma,
## toplama, şarjör, Arınma sireni, gece rüzgârı, dalga borusu, kalp atışı, molotof.
## Sesler oyun açılırken arka planda üretilir; ilk kez çalan ses (ilk atış, ilk darbe)
## telefonda kısa bir donma yapıyordu.

const RATE := 22050
var _cache := {}
var _rng := RandomNumberGenerator.new()
var _pool: Array[AudioStreamPlayer] = []
## Sentez için ayrı rastgele sayı üreteci: arka plan iş parçacığı yalnız bunu kullanır.
var _noise := RandomNumberGenerator.new()
var _cache_lock := Mutex.new()
var _synth_lock := Mutex.new()
var _bake_task := -1
const ALL_SOUNDS := ["eas", "siren", "radio", "wind", "objective", "pickup", "swing", "hit", "punch", "hurt", "shotgun", "reload", "pistol", "death", "horn", "glass", "heartbeat"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 7331
	_noise.seed = 7331
	_bake_task = WorkerThreadPool.add_task(_bake_all, false, "Sfx sentez")
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

func _exit_tree() -> void:
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1

func _bake_all() -> void:
	for sound in ALL_SOUNDS:
		_ensure(sound)

func _ensure(sound: String) -> AudioStreamWAV:
	_cache_lock.lock()
	var ready: AudioStreamWAV = _cache.get(sound)
	_cache_lock.unlock()
	if ready != null:
		return ready
	_synth_lock.lock()
	_cache_lock.lock()
	ready = _cache.get(sound)
	_cache_lock.unlock()
	if ready == null:
		ready = _make(sound)
		_cache_lock.lock()
		_cache[sound] = ready
		_cache_lock.unlock()
	_synth_lock.unlock()
	return ready

func stream(sound: String) -> AudioStreamWAV:
	return _ensure(sound)

## 2D (arayüz/oyuncu) sesi.
func play(sound: String, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	var player: AudioStreamPlayer = null
	for p in _pool:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _pool[0]
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.play()

## Konumlu 3D ses (düşman silahı, yangın vb.).
func play_at(sound: String, where: Vector3, volume_db := 0.0, max_distance := 45.0) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 6.0
	p.pitch_scale = 1.0 + _rng.randf_range(-0.07, 0.07)
	scene.add_child(p)
	p.global_position = where
	p.finished.connect(p.queue_free)
	p.play()

## Döngüsel ses (siren, rüzgâr). Çağıran düğüme bağlanır, onunla birlikte silinir.
func loop(sound: String, owner_node: Node, volume_db := -12.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	owner_node.add_child(p)
	p.play()
	return p

# ------------------------------------------------------------------ sentez

func _make(sound: String) -> AudioStreamWAV:
	var data := PackedFloat32Array()
	var looping := false
	match sound:
		"shotgun":
			data = _blast(0.55, 55.0, 0.09, 1.0)
		"pistol":
			data = _blast(0.28, 140.0, 0.04, 0.7)
		"swing":
			data = _whoosh(0.28)
		"hit":
			data = _thud(0.16, 110.0)
		"punch":
			data = _thud(0.12, 160.0)
		"hurt":
			data = _hurt(0.32)
		"pickup":
			data = _chime([784.0, 1175.0], 0.12)
		"objective":
			data = _chime([523.0, 659.0, 784.0, 1047.0], 0.11)
		"reload":
			data = _clicks()
		"siren":
			data = _siren(4.0)
			looping = true
		"wind":
			data = _wind(6.0)
			looping = true
		"horn":
			data = _horn(1.6)
		"heartbeat":
			data = _heartbeat()
		"glass":
			data = _glass(0.7)
		"death":
			data = _thud(0.45, 70.0)
		"radio":
			data = _radio(0.35)
		"eas":
			data = _eas()
		_:
			data = _thud(0.1, 200.0)
	return _to_wav(data, looping)

func _to_wav(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _buffer(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a

func _blast(seconds: float, body_hz: float, crack: float, gain: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var lp := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		var n := _noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * (0.6 if t < crack else 0.18)
		var env := exp(-t * 9.0)
		var punch := sin(TAU * body_hz * t * (1.0 - t * 0.8)) * exp(-t * 14.0)
		a[i] = (lp * env * 0.9 + punch * 0.8 + (n * exp(-t * 90.0) * 0.6)) * gain
	return a

func _whoosh(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var lp := 0.0
	for i in range(a.size()):
		var t := float(i) / seconds / RATE
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * (0.05 + t * 0.25)
		a[i] = lp * sin(PI * t) * 1.4
	return a

func _thud(seconds: float, hz: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	for i in range(a.size()):
		var t := float(i) / RATE
		a[i] = sin(TAU * hz * t * (1.0 - t)) * exp(-t * 22.0) * 0.9 + _noise.randf_range(-1.0, 1.0) * exp(-t * 120.0) * 0.5
	return a

func _hurt(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var lp := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.08
		var f := 210.0 - t * 260.0
		a[i] = (sin(TAU * f * t) * 0.45 + lp * 0.8) * exp(-t * 7.0)
	return a

func _chime(notes: Array, step: float) -> PackedFloat32Array:
	var a := _buffer(step * notes.size() + 0.35)
	for n in range(notes.size()):
		var start := int(step * n * RATE)
		var hz: float = notes[n]
		for i in range(start, a.size()):
			var t := float(i - start) / RATE
			a[i] += sin(TAU * hz * t) * exp(-t * 6.0) * 0.35 + sin(TAU * hz * 2.0 * t) * exp(-t * 9.0) * 0.1
	return a

func _clicks() -> PackedFloat32Array:
	var a := _buffer(0.5)
	for start_s in [0.0, 0.22]:
		var start := int(start_s * RATE)
		for i in range(start, mini(a.size(), start + 2400)):
			var t := float(i - start) / RATE
			a[i] += (_noise.randf_range(-1.0, 1.0) * exp(-t * 160.0) + sin(TAU * 900.0 * t) * exp(-t * 80.0) * 0.5) * 0.8
	return a

## Acil durum yayın uyarısı: üç kısa veri cızırtısı, ardından 853+960 Hz çift ton.
func _eas() -> PackedFloat32Array:
	var a := _buffer(2.6)
	for b in range(3):
		var start := int((0.08 + b * 0.22) * RATE)
		for i in range(start, mini(a.size(), start + int(0.14 * RATE))):
			var t := float(i - start) / RATE
			var bit := 1.0 if int(t * 520.0) % 2 == 0 else 0.0
			var hz := 2083.0 if bit > 0.5 else 1563.0
			a[i] += sin(TAU * hz * t) * 0.32
	var tone_start := int(0.85 * RATE)
	for i in range(tone_start, a.size()):
		var t := float(i - tone_start) / RATE
		var env := minf(1.0, t * 40.0) * minf(1.0, (a.size() - i) / (0.05 * RATE))
		a[i] += (sin(TAU * 853.0 * t) + sin(TAU * 960.0 * t)) * 0.24 * env
	return a

func _siren(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var phase := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		# Yavaş yükselip alçalan hava saldırısı sireni (döngü sınırında süreklilik için tam periyot).
		var sweep := 0.5 - 0.5 * cos(TAU * t / seconds)
		var hz := 420.0 + sweep * 520.0
		phase += TAU * hz / RATE
		a[i] = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.18 + sin(phase * 3.0) * 0.08) * 0.6
	return a

func _wind(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.02
		lp2 += (lp - lp2) * 0.05
		var gust := 0.6 + 0.4 * sin(TAU * t / seconds * 2.0)
		a[i] = lp2 * 6.0 * gust
	# Döngü kesintisini yumuşat.
	var fade := int(0.25 * RATE)
	for i in range(fade):
		var k := float(i) / fade
		a[i] = a[i] * k + a[a.size() - fade + i] * (1.0 - k)
	return a

func _horn(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	for i in range(a.size()):
		var t := float(i) / RATE
		var env := minf(1.0, t * 8.0) * minf(1.0, (seconds - t) * 3.0)
		var ph := TAU * 98.0 * t
		a[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.2 + sin(ph * 4.02) * 0.1) * env * 0.55
	return a

func _heartbeat() -> PackedFloat32Array:
	var a := _buffer(0.9)
	for start_s in [0.0, 0.26]:
		var start := int(start_s * RATE)
		for i in range(start, a.size()):
			var t := float(i - start) / RATE
			a[i] += sin(TAU * 55.0 * t) * exp(-t * 18.0) * (0.9 if start_s == 0.0 else 0.6)
	return a

func _glass(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var hp := 0.0
	var prev := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		var n := _noise.randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + n - prev)
		prev = n
		var tinkle := sin(TAU * (2400.0 + 900.0 * sin(t * 40.0)) * t) * exp(-t * 10.0) * 0.25
		a[i] = hp * exp(-t * 12.0) * 0.8 + tinkle + _noise.randf_range(-1.0, 1.0) * 0.15 * exp(-t * 2.0) * minf(1.0, t * 4.0)
	return a

func _radio(seconds: float) -> PackedFloat32Array:
	var a := _buffer(seconds)
	var hp := 0.0
	var prev := 0.0
	for i in range(a.size()):
		var t := float(i) / RATE
		var n := _noise.randf_range(-1.0, 1.0)
		hp = 0.9 * (hp + n - prev)
		prev = n
		a[i] = hp * 0.35 * exp(-t * 4.0) + sin(TAU * 1200.0 * t) * 0.15 * (1.0 if t < 0.08 else 0.0)
	return a
