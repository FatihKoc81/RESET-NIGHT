extends Control
## Real 3D 19:00 city cinematic, pre-rendered frame-by-frame from
## city_opening_3d.gd. Video playback avoids heavy live rendering on Android.
## The owner's existing announcement and bed remain separate, byte-identical
## and start on the same frame; the first chapter replay gate is preserved.
const MENU_SCENE := "res://scenes/ui/MainMenu3D.tscn"
const VIDEO := "res://assets/video/reset_night_city_19.ogv"
const PHONE_VIDEO := "res://assets/video/reset_night_city_19_phone.ogv"
const BED := "res://assets/audio/intro_bed.ogg"
const ACILIS_ANONSU_PATH := "res://assets/audio/acilis_anonsu.wav"
const Clock := preload("res://scripts/purge_clock.gd")
const LENGTH := 22.0
const ANONS_END := 16.95
const HANDOFF := 1.3
const PLAYBACK_TIMEOUT := 28.0
var _layer: CanvasLayer
var _back: ColorRect
var _video: VideoStreamPlayer
var _anons: AudioStreamPlayer
var _bed: AudioStreamPlayer
var _skip: Button
var _time:=0.0
var _previous_physics_steps:=8
var _rendition:="master"
var _loading: Label
var _started_ms:=0
var _leaving:=false
var _last_logged_phase:=""
var _video_started:=false
# Real-time progress, measured from actual video timestamp rather than scene delta.
var _last_video_pos:=0.0
var _max_video_drift:=0.0

func _ready()->void:
	get_tree().quit_on_go_back=false
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_layer=CanvasLayer.new()
	_layer.layer=20
	add_child(_layer)
	_back=ColorRect.new()
	_back.color=Color.BLACK
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_back)
	# Native 20:9 phones fill the display; 16:9 TVs retain all overlay text.
	var frame:=AspectRatioContainer.new()
	frame.ratio=20.0/9.0
	frame.stretch_mode=AspectRatioContainer.STRETCH_FIT
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(frame)
	_video=VideoStreamPlayer.new()
	_video.expand=true
	_video.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# TV and desktop keep the original 1280×576 master. Native phones decode
	# the same original 24fps frames at 960×432 to reduce texture bandwidth.
	var path:=VIDEO
	if OS.has_feature("android") and Engine.has_singleton("ResetUpdater"):
		if not Engine.get_singleton("ResetUpdater").isTelevision():
			path=PHONE_VIDEO
			_rendition="phone"
	_video.stream=load(path) as VideoStream
	frame.add_child(_video)
	_skip=Button.new()
	_skip.text="ATLA  ›"
	preload("res://scripts/arayuz.gd").style(_skip,"celik",22)
	_skip.anchor_left=1.0
	_skip.anchor_right=1.0
	_skip.offset_left=-150
	_skip.offset_right=-20
	_skip.offset_top=16
	_skip.offset_bottom=60
	_skip.modulate.a=0.0
	_skip.pressed.connect(func():_finish("skip"))
	_layer.add_child(_skip)
	_skip.focus_mode=Control.FOCUS_ALL
	_skip.grab_focus()
	_anons=AudioStreamPlayer.new()
	_anons.stream=load(ACILIS_ANONSU_PATH) as AudioStream
	_anons.volume_db=0.0
	add_child(_anons)
	_bed=AudioStreamPlayer.new()
	_bed.stream=load(BED) as AudioStream
	_bed.volume_db=0.0
	add_child(_bed)
	Engine.set_meta("rn_anons_heard",false)
	# Godot limits large frame delta via max physics steps by default; there is
	# no gameplay physics during the video. Preserve wall/media clock even on
	# a slow frame, then restore the normal gameplay setting at the handoff.
	_previous_physics_steps=Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame=32
	_started_ms=Time.get_ticks_msec()
	if _video.stream==null:
		call_deferred("_finish","stream_missing")
		return
	# Same-frame start of pre-rendered animation and the two original audio channels.
	_video.play()
	if _anons.stream!=null: _anons.play()
	if _bed.stream!=null: _bed.play()
	_video_started=true
	print("RN_CINEMATIC START source=godot_render_19 length=22.0 audio=original rendition="+_rendition)

func _phase_at(position:float)->void:
	var phase:="LIFE"
	var label:=Clock.before_start(6)
	if position>=19.1:
		phase="TITLE";label=Clock.START_LABEL
	elif position>=16.5:
		phase="DAWN";label="YARIN"
	elif position>=8.7:
		phase="NIGHT";label=Clock.START_LABEL
	elif position>=3.1:
		phase="CLOSING";label=Clock.before_start(2 if position<6.0 else 1)
	if _last_logged_phase!=phase:
		_last_logged_phase=phase
		print("RN_OPENING phase=%s clock=%s source=actual_video pos=%.3f" % [phase,label,position])

func _process(delta:float)->void:
	if _leaving:return
	_time=float(Time.get_ticks_msec()-_started_ms)/1000.0
	if _time>1.0 and _skip.modulate.a<1.0:
		_skip.modulate.a=minf(1.0,_skip.modulate.a+delta*2.0)
	var pos:=_video.stream_position
	_last_video_pos=maxf(_last_video_pos,pos)
	# Log real media position and track actual sync drift (during playback only).
	if _video.is_playing():
		_phase_at(pos)
		if _time>1.5:
			_max_video_drift=maxf(_max_video_drift,absf(_time-pos))
	if _last_video_pos>=LENGTH-HANDOFF:
		_finish("natural")
	elif _time>=PLAYBACK_TIMEOUT:
		_finish("timeout")
	elif _video_started and not _video.is_playing() and _time>2.0:
		_finish("stream_ended")

func _unhandled_input(event:InputEvent)->void:
	if _time<1.0 or _leaving:return
	var tap:=event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if tap or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish("skip")

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not _leaving and get_tree().current_scene==self:
		call_deferred("_finish","skip")

func _finish(reason:="skip")->void:
	if _leaving:return
	_leaving=true
	_skip.visible=false
	# Input cannot fall through to menu during the fade.
	_back.mouse_filter=Control.MOUSE_FILTER_STOP
	var audio_length:=_anons.stream.get_length() if _anons.stream!=null else ANONS_END
	var audio_position:=_anons.get_playback_position()
	var heard:=audio_position>=audio_length-.12 or (_time>=audio_length and not _anons.playing)
	Engine.set_meta("rn_anons_heard",heard)
	if not heard:_anons.stop()
	print("RN_CINEMATIC END reason=%s elapsed=%.3f video=%.3f max_drift=%.3f heard=%d" % [reason,_time,_last_video_pos,_max_video_drift,int(heard)])
	# Stop decoder and release both audio channels BEFORE creating the expensive
	# 3D menu. The old overlap was capable of stalling a low-powered phone.
	Engine.max_physics_steps_per_frame=_previous_physics_steps
	var fade:=create_tween()
	var fade_time:=HANDOFF if reason=="natural" else .22
	fade.set_parallel(true)
	fade.tween_property(_video,"modulate:a",0.0,fade_time)
	fade.tween_property(_bed,"volume_db",-40.0,fade_time)
	await fade.finished
	_video.stop()
	_video.stream=null
	_anons.stop()
	_bed.stop()
	_anons.stream=null
	_bed.stream=null
	_video.queue_free()
	_anons.queue_free()
	_bed.queue_free()
	_loading=Label.new()
	_loading.text="HAZIRLANIYOR…"
	_loading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_loading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_loading.add_theme_font_override("font",preload("res://scripts/ui_fonts.gd").title())
	_loading.add_theme_font_size_override("font_size",28)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_loading)
	await get_tree().process_frame
	await get_tree().process_frame
	print("RN_CINEMATIC MEDIA_RELEASED before_menu=1")
	# Load the menu resource off the main thread. The loading overlay stays
	# responsive while the actual menu scene is read; never leave the media
	# decoder running under a second 3D scene.
	var err:=ResourceLoader.load_threaded_request(MENU_SCENE,"PackedScene",true)
	var status:=ResourceLoader.load_threaded_get_status(MENU_SCENE)
	if err==OK or status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		while status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status=ResourceLoader.load_threaded_get_status(MENU_SCENE)
	var packed:PackedScene
	if status==ResourceLoader.THREAD_LOAD_LOADED:
		packed=ResourceLoader.load_threaded_get(MENU_SCENE) as PackedScene
	else:
		packed=load(MENU_SCENE) as PackedScene
	if packed==null:
		get_tree().change_scene_to_file(MENU_SCENE)
		return
	var menu:=packed.instantiate()
	var tree:=get_tree()
	tree.root.add_child(menu)
	tree.current_scene=menu
	print("RN_CINEMATIC MENU_MOUNTED after_media=1")
	queue_free()
