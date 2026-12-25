extends Control
## Açılış videosu (RESET_NIGHT_INTRO_3D_20x9, 22 sn): oyunun kendi 3B karakol haritasında ve kendi
## karakterleriyle çekildi (kentin üstü, yanan cadde, LED maskeli çete, polis aracı, nöbetçiler,
## kızaran projektörler, RESET NIGHT başlığı). Video sessizdir; sesi iki ayrı kanaldan çalar:
## sahibin sabit anonsu (acilis_anonsu.wav, işlemsiz, 0 dB) ve ortam/müzik yatağı.
## Sonunda video, arkasında açılan gerçek 3B karakol menüsüne kararmadan erir.
## ATLA ile ya da ekrana dokunarak her an geçilebilir.
## Anons her bölümde yalnızca bir kez çalar: anons bu videoda sonuna kadar duyulduysa,
## hemen ardından başlayan Bölüm 1 aynı anonsu tekrar çalmaz (Engine meta: rn_anons_heard).

const MENU_SCENE := "res://scenes/ui/MainMenu3D.tscn"
const VIDEO := "res://assets/video/reset_night_intro.ogv"
const BED := "res://assets/audio/intro_bed.ogg"
const ACILIS_ANONSU_PATH := "res://assets/audio/acilis_anonsu.wav"
const LENGTH := 22.0
## Anonsun konuşması 16,4. saniyede biter; buraya kadar izlendiyse anons duyulmuş sayılır.
const ANONS_END := 16.4
const HANDOFF := 1.3
const MOBILE_LOAD := preload("res://scripts/mobile_scene_loader.gd")

var _layer: CanvasLayer
var _back: ColorRect
var _video: VideoStreamPlayer
var _anons: AudioStreamPlayer
var _bed: AudioStreamPlayer
var _skip: Button
var _time := 0.0
var _leaving := false
var _last_video_pos := 0.0
var _stalled_for := 0.0

func _ready() -> void:
	if OS.has_feature("android") and Engine.has_singleton("ResetUpdater"):
		Engine.get_singleton("ResetUpdater").enableLandscapeRotation()
	else:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	_back = ColorRect.new()
	_back.color = Color.BLACK
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_back)
	_video = VideoStreamPlayer.new()
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stream := load(VIDEO) as VideoStream
	if stream != null:
		_video.stream = stream
	_layer.add_child(_video)
	_skip = Button.new()
	_skip.text = "ATLA  ›"
	preload("res://scripts/arayuz.gd").style(_skip, "celik", 22)
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.offset_left = -150
	_skip.offset_right = -20
	_skip.offset_top = 16
	_skip.offset_bottom = 60
	_skip.modulate.a = 1.0
	_skip.pressed.connect(_finish)
	_layer.add_child(_skip)
	_anons = AudioStreamPlayer.new()
	_anons.stream = load(ACILIS_ANONSU_PATH) as AudioStream
	_anons.volume_db = 0.0
	add_child(_anons)
	_bed = AudioStreamPlayer.new()
	_bed.stream = load(BED) as AudioStream
	_bed.volume_db = 0.0
	add_child(_bed)
	Engine.set_meta("rn_anons_heard", false)
	if _video.stream == null:
		call_deferred("_finish")
		return
	# Görüntü ve iki ses kanalı aynı karede başlar.
	_video.play()
	if _anons.stream != null:
		_anons.play()
	if _bed.stream != null:
		_bed.play()

func _process(delta: float) -> void:
	if _leaving:
		return
	_time += delta
	if _time > 1.0 and _skip.modulate.a < 1.0:
		_skip.modulate.a = minf(1.0, _skip.modulate.a + delta * 2.0)
	var pos := _video.stream_position if _video.is_playing() else _time
	if _video.is_playing() and pos <= _last_video_pos + 0.001:
		_stalled_for += delta
	else:
		_stalled_for = 0.0
	_last_video_pos = pos
	# Bazı cihazlarda video çözücü açık kalıp kare üretmiyor. Menüye geçişi kilitleme.
	if pos >= LENGTH - HANDOFF or (not _video.is_playing() and _time > 2.0) or _time > LENGTH + 5.0 or (_time > 4.0 and _stalled_for > 3.0):
		_finish()

func _unhandled_input(event: InputEvent) -> void:
	if _time < 1.0 or _leaving:
		return
	var tap := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if tap or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

## Menüyü (gerçek 3B karakol) videonun altında açar ve videoyu kararmadan eritir.
func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	_skip.disabled = true
	_skip.text = "YÜKLENİYOR…"
	# Video erirken basılanlar alttaki menüye geçmesin (ATLA'ya iki kez basınca MESAJLAR açılıyordu).
	_back.mouse_filter = Control.MOUSE_FILTER_STOP
	var heard := _anons.get_playback_position() >= ANONS_END or (_time >= ANONS_END and not _anons.playing)
	Engine.set_meta("rn_anons_heard", heard)
	if not heard:
		_anons.stop()
	# Son kareyi tut, video çözmeyi bırak ve ağır sahne kaynağını arkada aç.
	_video.paused = true
	await get_tree().process_frame
	var packed := await MOBILE_LOAD.scene(get_tree(), MENU_SCENE)
	if not is_inside_tree():
		return
	if packed == null:
		get_tree().change_scene_to_file(MENU_SCENE)
		return
	_skip.hide()
	var menu := packed.instantiate()
	var tree := get_tree()
	tree.root.add_child(menu)
	tree.current_scene = menu
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_video, "modulate:a", 0.0, HANDOFF)
	tween.tween_property(_back, "modulate:a", 0.0, HANDOFF * 0.6)
	tween.tween_property(_bed, "volume_db", -40.0, HANDOFF + 1.5)
	tween.chain().tween_callback(queue_free)
