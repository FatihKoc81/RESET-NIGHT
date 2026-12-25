extends Node
## Telefon zorlanırsa oyunun akıcılığını korur: kare hızı düşük kaldıkça 3B çözünürlük kademe kademe
## iner, rahatlayınca geri çıkar. Arayüz hep tam çözünürlüktedir. Yalnız telefonda çalışır.

const LOW := 38.0
const HIGH := 57.0
const STEP := 0.06
const FLOOR := 0.48
const WINDOW := 2.0

var _top := 0.72
var _time := 0.0
var _frames := 0
var _good := 0
var _wait := 4.0

func _ready() -> void:
	_top = get_viewport().scaling_3d_scale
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
	var view := get_viewport()
	if fps < LOW and view.scaling_3d_scale > FLOOR:
		view.scaling_3d_scale = maxf(FLOOR, view.scaling_3d_scale - (STEP * 2.0 if fps < 25.0 else STEP))
		_good = -6
	elif fps > HIGH:
		_good += 1
		if _good >= 5 and view.scaling_3d_scale < _top:
			view.scaling_3d_scale = minf(_top, view.scaling_3d_scale + STEP)
			_good = 0
	else:
		_good = 0
