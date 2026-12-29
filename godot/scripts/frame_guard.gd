extends Node
## Telefon zorlanırsa oyunun akıcılığını korur: kare hızı düşük kaldıkça 3B çözünürlük kademe kademe
## iner, rahatlayınca geri çıkar. Güçlü telefonda başlangıç değerinin üstüne de çıkar, görüntü netleşir;
## orada kare hızı azıcık bile düşerse geri iner ve o düzeyi bir daha denemez.
## Arayüz hep tam çözünürlüktedir. Yalnız telefonda çalışır.

const LOW := 38.0
const HIGH := 57.0
const STEP := 0.06
const FLOOR := 0.48
const CEILING := 0.60
const STEADY := 54.0
const WINDOW := 2.0

# User selection is the strict ceiling. Adaptive changes never exceed it.
var _limit:=CEILING
var _time := 0.0
var _frames := 0
var _good := 0
var _wait := 4.0

func configure(limit:float)->void:
	_limit=clampf(limit,FLOOR,1.0)
	_good=0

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
	if _time < WINDOW:
		return
	var fps := float(_frames) / _time
	_time = 0.0
	_frames = 0
	get_viewport().scaling_3d_scale = next_scale(fps, get_viewport().scaling_3d_scale)

## Ölçülen kare hızına göre bir sonraki 3B çözünürlük oranı.
func next_scale(fps: float, now: float) -> float:
	now=clampf(now,FLOOR,_limit)
	if fps<LOW and now>FLOOR:
		_good=-6
		return maxf(FLOOR,now-(STEP*2.0 if fps<25.0 else STEP))
	if fps<=HIGH:
		_good=0
		return now
	_good+=1
	if _good>=5 and now<_limit:
		_good=0
		return minf(_limit,now+STEP)
	return now
