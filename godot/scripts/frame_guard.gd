extends Node
## Telefon zorlanırsa oyunun akıcılığını korur: kare hızı düşük kaldıkça 3B çözünürlük kademe kademe
## iner, rahatlayınca seçilen grafik seviyesinin üst sınırına kadar geri çıkar.
## Arayüz hep tam çözünürlüktedir. Yalnız telefonda çalışır.

const LOW := 44.0
const HIGH := 57.0
const STEP := 0.06
const FLOOR := 0.48
const CEILING := 0.60
const WINDOW := 2.0

var _limit := CEILING
var _slow := 0

var _time := 0.0
var _frames := 0
var _good := 0
var _wait := 4.0

func configure(limit: float) -> void:
	_limit = clampf(limit, FLOOR, 1.0)
	_slow = 0
	_good = 0
	_time = 0.0
	_frames = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	# Harita açılırken yaşanan takılmalar sayılmaz.
	if _wait > 0.0:
		_wait -= minf(delta, 0.1)
		return
	_time += delta
	_frames += 1
	if delta > 0.032:
		_slow += 1
	if _time < WINDOW:
		return
	var fps := float(_frames) / _time
	# Ortalama iyi olsa bile sık takılan cihazda gereksiz çözünürlük artışını bastır.
	if _slow * 6 > _frames:
		fps = minf(fps, LOW - 1.0)
	elif _slow > 3:
		fps = minf(fps, HIGH)
	_slow = 0
	_time = 0.0
	_frames = 0
	var viewport := get_viewport()
	var desired := next_scale(fps, viewport.scaling_3d_scale)
	if not is_equal_approx(desired, viewport.scaling_3d_scale):
		viewport.scaling_3d_scale = desired

## Ölçülen kare hızına göre bir sonraki 3B çözünürlük oranı.
func next_scale(fps: float, now: float) -> float:
	now = clampf(now, FLOOR, _limit)
	if fps < LOW and now > FLOOR:
		_good = -6
		return maxf(FLOOR, now - (STEP * 2.0 if fps < 25.0 else STEP))
	if fps <= HIGH:
		_good = 0
		return now
	_good += 1
	if _good >= 5 and now < _limit:
		_good = 0
		return minf(_limit, now + STEP)
	return now
