extends Node








const RATE:= 32000
var _cache:= {}
var _rng:= RandomNumberGenerator.new()
var _pool: Array[AudioStreamPlayer] = []

var _noise:= RandomNumberGenerator.new()
var _cache_lock:= Mutex.new()
var _synth_lock:= Mutex.new()
var _bake_task:= -1
const ALL_SOUNDS:= ["logo_hit", "heli", "explosion", "eas", "siren", "wind", "radio", "shotgun", "swing", "hit", "step1", "step2", "step3", "step4", "wet_step", "deck_step", "sea_air", "mt76_fx", "kartal_fx", "punch", "pistol", "reload", "objective", "pickup", "glass", "fire_burst", "horn", "heartbeat", "fire", "clang", "rain", "thunder"]
## Gerçek kayıtlar (assets/audio/gercek, hepsi CC0): ad -> [dosya, çeşit sayısı, ses farkı dB, perde oynaması].
## Listede olmayan adlar aşağıda sentezlenir.
const REAL:= {
	"tufek": ["tufek", 4, -2.0, 0.035], "makineli": ["makineli", 3, -3.0, 0.035], "kalas": ["kalas", 4, -1.0, 0.035],
	"shotgun": ["pompali", 3, 0.0, 0.03], "pistol": ["tabanca", 3, -1.0, 0.03], "sniper": ["durbunlu", 2, 1.0, 0.02],
	"far_shot": ["uzak", 4, 2.0, 0.08], "mag_out": ["sarjor_cik", 2, 0.0, 0.04], "mag_in": ["sarjor_tak", 3, 0.0, 0.04],
	"bolt": ["kurma", 3, 0.0, 0.03], "reload": ["fisek", 3, 2.0, 0.05], "dry": ["bos", 2, 0.0, 0.03], "draw": ["cek", 2, 0.0, 0.04],
	"button": ["dugme", 2, -4.0, 0.02], "pickup": ["canta", 3, 0.0, 0.05], "bandage": ["sargi", 2, 0.0, 0.04],
	"cloth": ["kumas", 3, 0.0, 0.08], "roll": ["kumas", 3, 3.0, 0.08], "flesh": ["isabet", 5, 0.0, 0.08], "headshot": ["kafa", 3, 0.0, 0.05],
	"hit": ["darbe", 3, 0.0, 0.07], "punch": ["darbe", 3, -3.0, 0.1], "fall": ["dusme", 2, 0.0, 0.08], "glass": ["cam", 2, 0.0, 0.05],
	"clang": ["metal", 4, 0.0, 0.08], "ricochet": ["metal", 4, -5.0, 0.16], "explosion": ["patlama", 2, 0.0, 0.05],
	"far_explosion": ["uzak_patlama", 1, 0.0, 0.1], "fire_burst": ["tutusma", 2, 0.0, 0.05], "pain": ["inleme", 8, 0.0, 0.07],
	"hurt": ["inleme", 8, 0.0, 0.04], "death": ["olum", 5, 0.0, 0.05], "swing": ["savurma", 4, 0.0, 0.08],
	"hit_tick": ["dugme", 2, 0.0, 0.02], "kill_tick": ["kafa", 3, -2.0, 0.02],
	"step": ["adim", 5, 0.0, 0.08], "wall": ["beton", 5, -3.0, 0.1], "tin": ["teneke", 3, 0.0, 0.1]
}
const REAL_LOOPS:= {"fire": "ates", "rain": "yagmur", "wind": "ruzgar"}
const THUNDER:= ["gok_yakin1", "gok_yakin2", "gok_uzak1"]
const REAL_DIR:= "res://assets/audio/gercek/"
const VOICES:= 16
const MAX_POINTS:= 18

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 7331
	_noise.seed = 7331
	_bake_task = WorkerThreadPool.add_task(_bake_all, false, "Sfx sentez")
	for i in range(VOICES):
		var p:= AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

func _exit_tree() -> void :
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1

func _bake_all() -> void :
	for sound in ALL_SOUNDS:
		if not REAL.has(sound) and not REAL_LOOPS.has(sound) and sound != "thunder" and not sound.begins_with("step"):
			_ensure(sound)
	for sound in REAL:
		for i in range(int(REAL[sound][1])):
			_sample(str(REAL[sound][0]) + str(i + 1) + ".wav")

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

var _samples:= {}
var _last:= {}
var _voice:= 0

func _sample(file: String) -> AudioStream:
	_cache_lock.lock()
	var ready: AudioStream = _samples.get(file)
	_cache_lock.unlock()
	if ready != null:
		return ready
	ready = load(REAL_DIR + file) as AudioStream
	_cache_lock.lock()
	_samples[file] = ready
	_cache_lock.unlock()
	return ready

func stream(sound: String) -> AudioStream:
	if REAL.has(sound):
		var info: Array = REAL[sound]
		var count:= int(info[1])
		# Aynı kayıt art arda iki kez çalmaz.
		var pick:= _rng.randi() % count
		if count > 1 and pick == int(_last.get(sound, -1)):
			pick = (pick + 1) % count
		_last[sound] = pick
		return _sample(str(info[0]) + str(pick + 1) + ".wav")
	if REAL_LOOPS.has(sound):
		var looped:= _sample(str(REAL_LOOPS[sound]) + ".ogg")
		if looped is AudioStreamOggVorbis:
			(looped as AudioStreamOggVorbis).loop = true
		return looped
	if sound == "thunder":
		return _sample(str(THUNDER[_rng.randi() % THUNDER.size()]) + ".wav")
	return _ensure(sound)

func _gain(sound: String) -> float:
	return float(REAL[sound][2]) if REAL.has(sound) else 0.0

func _jitter(sound: String, fallback: float) -> float:
	return float(REAL[sound][3]) if REAL.has(sound) else fallback


func play(sound: String, volume_db:= 0.0, pitch_jitter:= 0.06) -> void :
	# Sıradaki boş ses; hepsi doluysa en eskisi kesilir.
	var player: AudioStreamPlayer = null
	for i in range(_pool.size()):
		var p:= _pool[(_voice + i) % _pool.size()]
		if not p.playing:
			player = p
			_voice = (_voice + i + 1) % _pool.size()
			break
	if player == null:
		player = _pool[_voice]
		_voice = (_voice + 1) % _pool.size()
	player.stream = stream(sound)
	player.volume_db = volume_db + _gain(sound)
	var wobble:= _jitter(sound, pitch_jitter)
	player.pitch_scale = 1.0 + _rng.randf_range( - wobble, wobble)
	player.play()

var _points: Array[AudioStreamPlayer3D] = []
var _point:= 0

## Uzayda bir noktadan ses. Çalarlar hazır havuzdan gelir; uzak silah sesi boğuk ve yankılıdır.
func play_at(sound: String, where: Vector3, volume_db:= 0.0, max_distance:= 45.0, pitch:= 1.0) -> void :
	var scene:= get_tree().current_scene
	if scene == null:
		return
	var eye:= get_viewport().get_camera_3d()
	var occluded := false
	if eye != null:
		var far:= eye.global_position.distance_to(where)
		if far > max_distance:
			return
		if far > 3.0 and sound in ["step", "sniper", "tufek", "makineli", "kalas", "shotgun", "pistol", "radio"]:
			var q := PhysicsRayQueryParameters3D.create(eye.global_position, where + Vector3.UP * (0.65 if sound == "step" else 0.0), 1)
			var listener := get_tree().get_first_node_in_group("player") as CollisionObject3D
			if listener != null:
				q.exclude = [listener.get_rid()]
			occluded = not eye.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		if far > 20.0 and sound in ["tufek", "makineli", "kalas", "pistol", "shotgun", "sniper"]:
			sound = "far_shot"
	var p: AudioStreamPlayer3D = null
	for i in range(_points.size() - 1, -1, -1):
		if not is_instance_valid(_points[i]):
			_points.remove_at(i)
	for other in _points:
		if not other.playing:
			p = other
			break
	if p == null and _points.size() < MAX_POINTS:
		p = AudioStreamPlayer3D.new()
		add_child(p)
		_points.append(p)
	if p == null:
		_point = (_point + 1) % _points.size()
		p = _points[_point]
	p.stream = stream(sound)
	p.volume_db = volume_db + _gain(sound) - (6.0 if occluded else 0.0)
	p.attenuation_filter_cutoff_hz = 1650.0 if occluded else 12000.0
	p.attenuation_filter_db = -18.0 if occluded else -8.0
	p.max_distance = max_distance
	p.unit_size = 7.0
	var wobble:= _jitter(sound, 0.07)
	p.pitch_scale = pitch + _rng.randf_range( - wobble, wobble)
	p.global_position = where
	p.play()


func step(volume_db:= -13.0) -> void :
	play("step", volume_db, 0.08)


func step_at(where: Vector3, volume_db:= -16.0) -> void :
	play_at("step", where, volume_db, 16.0)


func loop_at(sound: String, owner_node: Node3D, volume_db:= -10.0, max_distance:= 22.0) -> AudioStreamPlayer3D:
	var p:= AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 4.0
	owner_node.add_child(p)
	p.play()
	return p


func loop(sound: String, owner_node: Node, volume_db:= -12.0) -> AudioStreamPlayer:
	var p:= AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	owner_node.add_child(p)
	p.play()
	return p



func _make(sound: String) -> AudioStreamWAV:
	var data:= PackedFloat32Array()
	var looping:= false
	match sound:
		"shotgun":
			data = _gun(0.55, 7500.0, 11.0, 62.0, 0.95, 1.1, 0.3)
		"pistol":
			data = _gun(0.28, 9500.0, 20.0, 125.0, 0.6, 0.7, 0.24)
		"swing":
			data = _swing(0.3)
		"hit":
			data = _impact(0.32, 82.0, 420.0, 1.0)
		"punch":
			data = _impact(0.2, 115.0, 650.0, 0.75)
		"step1", "step2", "step3", "step4":
			data = _step(int(sound.substr(4)))
		"mt76_fx", "kartal_fx":
			data = _fictional_fx(sound == "kartal_fx")
		"wet_step", "deck_step":
			data = _quality_step(sound == "wet_step")
		"sea_air":
			data = _quality_sea()
			looping = true
		"reload":
			data = _pump()
		"pickup":
			data = _bell([880.0, 1320.0], 0.09, 0.5)
		"objective":
			data = _bell([523.25, 659.25, 783.99, 1046.5], 0.12, 0.55)
		"glass":
			data = _glass(0.7)
		"fire_burst":
			data = _fire_burst()
		"fire":
			data = _fire_loop(3.0)
			looping = true
		"siren":
			data = _siren(4.0)
			looping = true
		"wind":
			data = _night(8.0)
			looping = true
		"horn":
			data = _horn(1.6)
		"logo_hit":
			data = _logo_hit()
		"explosion":
			data = _explosion()
		"heli":
			data = _heli(2.0)
			looping = true
		"heartbeat":
			data = _heartbeat()
		"radio":
			data = _radio(0.35)
		"eas":
			data = _eas()
		"clang":
			data = _clang()
		"thunder":
			data = _thunder()
		"rain":
			data = _rain(3.0)
			looping = true
		_:
			data = _impact(0.12, 200.0, 900.0, 0.5)
	if not looping:
		_normalize(data, 0.92)
	return _to_wav(data, looping)

func _to_wav(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var bytes:= PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav:= AudioStreamWAV.new()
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
	var a:= PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a

func _normalize(a: PackedFloat32Array, peak: float) -> void :
	var top:= 0.0001
	for v in a:
		top = maxf(top, absf(v))
	var k:= peak / top
	for i in range(a.size()):
		a[i] *= k


func _soft(x: float) -> float:
	return x / (1.0 + absf(x))


func _reverb(dry: PackedFloat32Array, wet: float, decay: float, damp:= 0.35) -> PackedFloat32Array:
	var tail:= int(decay * 0.8 * RATE)
	var a:= dry.duplicate()
	a.resize(dry.size() + tail)
	var out:= a.duplicate()
	var combs:= [0.0297, 0.0371, 0.0411, 0.0437]
	var mix:= PackedFloat32Array()
	mix.resize(a.size())
	for c in combs:
		var d:= int(float(c) * RATE)
		var g:= pow(10.0, -3.0 * float(c) / decay)
		var buf:= PackedFloat32Array()
		buf.resize(d)
		var idx:= 0
		var lp:= 0.0
		for i in range(a.size()):
			var y:= buf[idx]
			lp = y * (1.0 - damp) + lp * damp
			buf[idx] = a[i] + lp * g
			idx = (idx + 1) % d
			mix[i] += y * 0.25
	for ap in [0.005, 0.0017]:
		var d2:= int(float(ap) * RATE)
		var b2:= PackedFloat32Array()
		b2.resize(d2)
		var j:= 0
		for i in range(mix.size()):
			var x:= mix[i]
			var y2:= b2[j] - 0.7 * x
			b2[j] = x + 0.7 * y2
			mix[i] = y2
			j = (j + 1) % d2
	for i in range(out.size()):
		out[i] = out[i] + mix[i] * wet
	return out


func _gun(seconds: float, bright_hz: float, decay: float, body_hz: float, body: float, gain: float, wet: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var l1:= 0.0
	var l2:= 0.0
	var hp_prev:= 0.0
	var hp:= 0.0
	var phase:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		var cutoff:= bright_hz * exp( - t * 16.0) + 380.0
		var k:= clampf(TAU * cutoff / RATE, 0.0, 0.99)
		l1 += (n - l1) * k
		l2 += (l1 - l2) * k
		hp = 0.92 * (hp + n - hp_prev)
		hp_prev = n
		var attack:= minf(1.0, t * 2000.0)
		var blast:= l2 * exp( - t * decay) * attack * 1.6
		var f:= body_hz * (1.0 - minf(0.45, t * 2.2))
		phase += TAU * f / RATE
		var thump:= sin(phase) * exp( - t * 13.0) * body
		var crack:= hp * exp( - t * 45.0) * 0.55
		var click:= n * (1.0 if t < 0.0016 else 0.0)
		a[i] = _soft((blast + thump + crack + click) * gain * 1.8)
	return _reverb(a, wet, 1.1, 0.45)


func _swing(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var low:= 0.0
	var band:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var u:= t / seconds
		var hz:= 350.0 + 1700.0 * sin(PI * u)
		var f:= 2.0 * sin(PI * hz / RATE)
		var n:= _noise.randf_range(-1.0, 1.0)
		low += f * band
		var high:= n - low - 0.35 * band
		band += f * high
		a[i] = band * pow(sin(PI * u), 2.0) * 1.2
	return a


func _impact(seconds: float, body_hz: float, knock_hz: float, gain: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var lp:= 0.0
	var hp:= 0.0
	var prev:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.12
		hp = 0.85 * (hp + n - prev)
		prev = n
		var thump:= sin(TAU * body_hz * t * (1.0 - t * 1.2)) * exp( - t * 26.0)
		var knock:= sin(TAU * knock_hz * t) * exp( - t * 40.0) * 0.35
		var smack:= lp * exp( - t * 38.0) * 1.3 + hp * exp( - t * 140.0) * 0.4
		a[i] = _soft((thump + knock + smack) * gain * 1.6)
	return _reverb(a, 0.12, 0.35, 0.5)


func _step(variant: int) -> PackedFloat32Array:
	var a:= _buffer(0.17)
	var lp:= 0.0
	var hp:= 0.0
	var prev:= 0.0
	var heel_hz:= 700.0 + variant * 90.0
	var gap:= 0.028 + variant * 0.006
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * clampf(TAU * heel_hz / RATE, 0.0, 0.9)
		hp = 0.8 * (hp + n - prev)
		prev = n
		var heel:= lp * exp( - t * 85.0) * 1.4 + sin(TAU * (95.0 + variant * 7.0) * t) * exp( - t * 60.0) * 0.5
		var toe:= 0.0
		if t > gap:
			var tt:= t - gap
			toe = lp * exp( - tt * 70.0) * 0.7
		var grit:= hp * exp( - t * 30.0) * 0.12
		a[i] = heel + toe + grit
	return a


func _pump() -> PackedFloat32Array:
	var a:= _buffer(0.55)
	var lp:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.25
		var v:= 0.0
		for hit in [[0.0, 1.0, 2400.0], [0.24, 1.3, 1700.0]]:
			var t0: float = hit[0]
			if t >= t0:
				var tt:= t - t0
				v += (n * exp( - tt * 220.0) + sin(TAU * float(hit[2]) * tt) * exp( - tt * 70.0) * 0.45 + sin(TAU * 3700.0 * tt) * exp( - tt * 90.0) * 0.25 + sin(TAU * 160.0 * tt) * exp( - tt * 45.0) * 0.4) * float(hit[1])
		if t > 0.03 and t < 0.22:
			v += lp * 0.12 * sin(PI * (t - 0.03) / 0.19)
		a[i] = v
	return _reverb(a, 0.1, 0.3, 0.5)


func _bell(notes: Array, step: float, gain: float) -> PackedFloat32Array:
	var a:= _buffer(step * notes.size() + 0.6)
	for n in range(notes.size()):
		var start:= int(step * n * RATE)
		var hz: float = notes[n]
		for i in range(start, a.size()):
			var t:= float(i - start) / RATE
			var env:= minf(1.0, t * 300.0)
			a[i] += (sin(TAU * hz * t) * exp( - t * 5.0) + sin(TAU * hz * 2.76 * t) * exp( - t * 9.0) * 0.25 + sin(TAU * hz * 5.4 * t) * exp( - t * 14.0) * 0.1) * env * gain * 0.6
	return _reverb(a, 0.25, 1.0, 0.3)


func _glass(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var hp:= 0.0
	var prev:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		hp = 0.75 * (hp + n - prev)
		prev = n
		a[i] = hp * exp( - t * 18.0) * 1.0
	for k in range(38):
		var start:= int(pow(_noise.randf(), 1.6) * (seconds - 0.08) * RATE)
		var hz:= _noise.randf_range(2600.0, 7200.0)
		var amp:= _noise.randf_range(0.15, 0.45) * (1.0 - float(start) / a.size())
		var dec:= _noise.randf_range(40.0, 90.0)
		for i in range(start, mini(a.size(), start + int(0.08 * RATE))):
			var t:= float(i - start) / RATE
			a[i] += sin(TAU * hz * t) * exp( - t * dec) * amp
	return _reverb(a, 0.18, 0.6, 0.3)


func _fire_burst() -> PackedFloat32Array:
	var a:= _buffer(1.3)
	var l1:= 0.0
	var l2:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var cutoff:= 300.0 + 2600.0 * minf(1.0, t / 0.25) * exp( - maxf(0.0, t - 0.25) * 2.5)
		var k:= clampf(TAU * cutoff / RATE, 0.0, 0.95)
		l1 += (_noise.randf_range(-1.0, 1.0) - l1) * k
		l2 += (l1 - l2) * k
		var env:= minf(1.0, t / 0.12) * exp( - maxf(0.0, t - 0.2) * 2.2)
		var rumble:= sin(TAU * 48.0 * t) * env * 0.5
		a[i] = _soft((l2 * 1.8 + rumble) * env * 1.5)
	return a


## Kalkana çarpan mermi: kısa, tınısı çabuk sönen sac sesi.
func _clang() -> PackedFloat32Array:
	var a:= _buffer(0.34)
	for i in range(a.size()):
		var t:= float(i) / RATE
		var ring:= sin(TAU * 1130.0 * t) * 0.5 + sin(TAU * 1873.0 * t) * 0.4 + sin(TAU * 2960.0 * t) * 0.3
		a[i] = ring * exp( - t * 17.0) + _noise.randf_range(-1.0, 1.0) * exp( - t * 90.0) * 0.8
	return a


func _thunder() -> PackedFloat32Array:
	var a:= _buffer(3.4)
	var lp:= 0.0
	var l2:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.03
		l2 += (lp - l2) * 0.05
		var roll:= exp( - t * 1.1) * (0.7 + 0.3 * sin(TAU * 1.7 * t) * sin(TAU * 0.6 * t + 1.0))
		a[i] = _soft(l2 * 26.0 * roll * minf(1.0, t * 14.0) + lp * 3.0 * exp( - t * 7.0))
	return a


func _rain(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var low:= 0.0
	var high:= 0.0
	for i in range(a.size()):
		var n:= _noise.randf_range(-1.0, 1.0)
		low += (n - low) * 0.22
		high += (low - high) * 0.02
		a[i] = (low - high) * 0.8
	for k in range(int(seconds * 60.0)):
		var start:= _noise.randi_range(0, a.size() - 260)
		var amp:= _noise.randf_range(0.05, 0.3)
		for i in range(start, start + 220):
			a[i] += _noise.randf_range(-1.0, 1.0) * exp( - float(i - start) / 40.0) * amp
	_seam(a, 0.2)
	_normalize(a, 0.55)
	return a


func _fire_loop(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var lp:= 0.0
	for i in range(a.size()):
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.04
		a[i] = lp * 1.6
	for k in range(int(seconds * 26.0)):
		var start:= _noise.randi_range(0, a.size() - 400)
		var amp:= _noise.randf_range(0.1, 0.6)
		var dec:= _noise.randf_range(250.0, 600.0)
		for i in range(start, start + 360):
			var t:= float(i - start) / RATE
			a[i] += _noise.randf_range(-1.0, 1.0) * exp( - t * dec) * amp
	_seam(a, 0.2)
	_normalize(a, 0.7)
	return a


func _night(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var rumble:= 0.0
	var r2:= 0.0
	var wind:= 0.0
	var w2:= 0.0
	var phase:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		rumble += (_noise.randf_range(-1.0, 1.0) - rumble) * 0.01
		r2 += (rumble - r2) * 0.02
		wind += (_noise.randf_range(-1.0, 1.0) - wind) * 0.03
		w2 += (wind - w2) * 0.06
		var gust:= 0.55 + 0.45 * sin(TAU * t / seconds * 2.0)
		var siren_env:= maxf(0.0, sin(PI * t / seconds)) * 0.05
		phase += TAU * (560.0 + 220.0 * sin(TAU * t / 2.0)) / RATE
		a[i] = r2 * 10.0 + w2 * 5.0 * gust + sin(phase) * siren_env
	_seam(a, 0.4)
	_normalize(a, 0.75)
	return a


func _seam(a: PackedFloat32Array, seconds: float) -> void :
	var fade:= int(seconds * RATE)
	for i in range(fade):
		var k:= float(i) / fade
		a[i] = a[i] * k + a[a.size() - fade + i] * (1.0 - k)
	a.resize(a.size() - fade)


func _logo_hit() -> PackedFloat32Array:
	var a:= _buffer(2.2)
	var lp:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.05
		var boom:= sin(TAU * 42.0 * t * (1.0 - t * 0.15)) * exp( - t * 2.2)
		var ring:= (sin(TAU * 220.0 * t) * 0.4 + sin(TAU * 331.0 * t) * 0.25 + sin(TAU * 497.0 * t) * 0.15) * exp( - t * 3.0) * 0.35
		a[i] = _soft((boom * 1.4 + ring + lp * exp( - t * 8.0) * 1.2) * 1.3)
	return _reverb(a, 0.3, 2.0, 0.4)


func _explosion() -> PackedFloat32Array:
	var a:= _buffer(2.4)
	var l1:= 0.0
	var l2:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		var k:= clampf(TAU * (180.0 + 1800.0 * exp( - t * 6.0)) / RATE, 0.0, 0.9)
		l1 += (n - l1) * k
		l2 += (l1 - l2) * k
		var env:= minf(1.0, t * 300.0) * exp( - t * 2.4)
		var thump:= sin(TAU * 34.0 * t) * exp( - t * 3.5)
		a[i] = _soft((l2 * 2.2 * env + thump * 1.2) * 1.4)
	return _reverb(a, 0.35, 2.2, 0.55)


func _heli(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var lp:= 0.0
	var turb:= 0.0
	var blade_hz:= 18.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.06
		turb += (n - turb) * 0.4
		var ph:= fmod(t * blade_hz, 1.0)
		var chop:= exp( - ph * 14.0)
		var whine:= sin(TAU * 1650.0 * t) * 0.03
		a[i] = lp * chop * 2.2 + sin(TAU * 36.0 * t) * chop * 0.6 + turb * 0.05 + whine
	_normalize(a, 0.8)
	return a


func _heartbeat() -> PackedFloat32Array:
	var a:= _buffer(0.9)
	for beat in [[0.0, 1.0, 52.0], [0.24, 0.7, 60.0]]:
		var start:= int(float(beat[0]) * RATE)
		var lp:= 0.0
		for i in range(start, a.size()):
			var t:= float(i - start) / RATE
			lp += (_noise.randf_range(-1.0, 1.0) - lp) * 0.03
			a[i] += (sin(TAU * float(beat[2]) * t) * exp( - t * 16.0) + lp * exp( - t * 30.0) * 0.6) * float(beat[1])
	return a


func _eas() -> PackedFloat32Array:
	var a:= _buffer(2.6)
	for b in range(3):
		var start:= int((0.08 + b * 0.22) * RATE)
		for i in range(start, mini(a.size(), start + int(0.14 * RATE))):
			var t:= float(i - start) / RATE
			var bit:= 1.0 if int(t * 520.0) % 2 == 0 else 0.0
			var hz:= 2083.0 if bit > 0.5 else 1563.0
			a[i] += sin(TAU * hz * t) * 0.32
	var tone_start:= int(0.85 * RATE)
	for i in range(tone_start, a.size()):
		var t:= float(i - tone_start) / RATE
		var env:= minf(1.0, t * 40.0) * minf(1.0, (a.size() - i) / (0.05 * RATE))
		a[i] += (sin(TAU * 853.0 * t) + sin(TAU * 960.0 * t)) * 0.24 * env
	return a

func _siren(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var phase:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE

		var sweep:= 0.5 - 0.5 * cos(TAU * t / seconds)
		var hz:= 420.0 + sweep * 520.0
		phase += TAU * hz / RATE
		a[i] = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.18 + sin(phase * 3.0) * 0.08) * 0.6
	return a

func _horn(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	for i in range(a.size()):
		var t:= float(i) / RATE
		var env:= minf(1.0, t * 8.0) * minf(1.0, (seconds - t) * 3.0)
		var ph:= TAU * 98.0 * t
		a[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.2 + sin(ph * 4.02) * 0.1) * env * 0.55
	return a

func _radio(seconds: float) -> PackedFloat32Array:
	var a:= _buffer(seconds)
	var hp:= 0.0
	var prev:= 0.0
	for i in range(a.size()):
		var t:= float(i) / RATE
		var n:= _noise.randf_range(-1.0, 1.0)
		hp = 0.9 * (hp + n - prev)
		prev = n
		a[i] = hp * 0.35 * exp( - t * 4.0) + sin(TAU * 1200.0 * t) * 0.15 * (1.0 if t < 0.08 else 0.0)
	return a

# Original virtual material Foley. Not a recording and no musical phrase.
func _quality_step(wet: bool) -> PackedFloat32Array:
	var samples := _buffer(.19 if wet else .24)
	var hiss := 0.0
	for i in range(samples.size()):
		var t := float(i)/RATE
		hiss = lerpf(hiss,_noise.randf_range(-1.0,1.0),.35 if wet else .13)
		var soft := sin(TAU*(106.0 if wet else 145.0)*t)*exp(-t*27.0)
		var contact := (hiss*.65+soft*.35)*minf(t*130.0,1.0)*exp(-t*(14.0 if wet else 21.0))
		samples[i] = contact*.56
	return samples

func _quality_sea() -> PackedFloat32Array:
	var a := _buffer(5.0)
	var slow := 0.0
	var fine := 0.0
	for i in range(a.size()):
		var t := float(i)/RATE
		var n := _noise.randf_range(-1.0,1.0)
		slow = lerpf(slow,n,.010)
		fine = lerpf(fine,n,.045)
		var swell := .36+.16*cos(TAU*t*.4)+.09*sin(TAU*t*.6)
		a[i]=(slow*.75+fine*.25)*swell
	_seam(a,.4)
	return a

## Stylized action-game audio. A synthetic abstract impact/noise envelope;
## not modeled after a real weapon or copied recording.
func _fictional_fx(heavy: bool) -> PackedFloat32Array:
	var a := _buffer(.27 if heavy else .20)
	var n := 0.0
	for i in range(a.size()):
		var t:=float(i)/RATE
		n=lerpf(n,_noise.randf_range(-1.0,1.0),.32)
		var impact:= sin(TAU*(84.0 if heavy else 121.0)*t)*exp(-t*19.0)
		a[i]=(n*.66*exp(-t*31.0)+impact*.34)*minf(t*1200.0,1.0)
	return a
