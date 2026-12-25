extends Node
## Telefon zorlanırsa oyunun akıcılığını korur: kare hızı düşük kaldıkça 3B çözünürlük kademe kademe
## iner, rahatlayınca geri çıkar. Güçlü telefonda başlangıç değerinin üstüne de çıkar, görüntü netleşir;
## orada kare hızı azıcık bile düşerse geri iner ve o düzeyi bir daha denemez.
## Arayüz hep tam çözünürlüktedir. Yalnız telefonda çalışır.

const LOW := 38.0
const HIGH := 57.0
const STEP := 0.06
const FLOOR := 0.48
const CEILING := 0.88
const STEADY := 54.0
const WINDOW := 2.0

# Bu telefonda akıcı kalan en yüksek düzey; yeni geceye geçince unutulmaz.
static var _top := CEILING

var _base := 0.72
var _time := 0.0
var _frames := 0
var _good := 0
var _wait := 2.0

func _ready() -> void:
	_base = minf(0.62, float(ProjectSettings.get_setting_with_override("rendering/scaling_3d/scale")))
	get_viewport().scaling_3d_scale = _base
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
	if _time < WINDOW:
		return
	var fps := float(_frames) / _time
	_time = 0.0
	_frames = 0
	get_viewport().scaling_3d_scale = next_scale(fps, get_viewport().scaling_3d_scale)

## Ölçülen kare hızına göre bir sonraki 3B çözünürlük oranı.
func next_scale(fps: float, now: float) -> float:
	if fps < LOW and now > FLOOR:
		_good = -6
		if now > _base + 0.001:
			_top = maxf(_base, now - STEP)
		return maxf(FLOOR, now - (STEP * 2.0 if fps < 25.0 else STEP))
	if fps < STEADY and now > _base + 0.001:
		_good = 0
		_top = maxf(_base, now - STEP)
		return _top
	if fps <= HIGH:
		_good = 0
		return now
	_good += 1
	if _good >= 5 and now < maxf(_base, _top):
		_good = 0
		return minf(maxf(_base, _top), now + STEP)
	return now
