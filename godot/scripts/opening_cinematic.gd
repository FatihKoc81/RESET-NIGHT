extends Control
## RESET NIGHT: animasyonlu 3B şehir açılışı.
## Önceki sahibin sabit anonsu ve mevcut ses yatağı dosyaları aynen korunur.
## Kapalı test/menü davranışları ve ilk bölümün anons tekrar engeli korunur.
const MENU_SCENE := "res://scenes/ui/MainMenu3D.tscn"
const STREET := preload("res://scripts/city_opening_3d.gd")
const Clock := preload("res://scripts/purge_clock.gd")
const BED := "res://assets/audio/intro_bed.ogg"
const ACILIS_ANONSU_PATH := "res://assets/audio/acilis_anonsu.wav"
const LENGTH := 22.0
const ANONS_END := 16.4
const HANDOFF := 1.3
var _layer: CanvasLayer
var _back: ColorRect
var _world: SubViewportContainer
var _view: SubViewport
var _street: Node3D
var _overlay: Control
var _shade: ColorRect
var _top: Label
var _headline: Label
var _sub: Label
var _clock: Label
var _anons: AudioStreamPlayer
var _bed: AudioStreamPlayer
var _skip: Button
var _time := 0.0
var _leaving := false
var _last_logged_phase := ""

func _ready() -> void:
	get_tree().quit_on_go_back = false
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	_back = ColorRect.new()
	_back.color = Color.BLACK
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_back)
	_world=SubViewportContainer.new()
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.stretch=true
	_world.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_world)
	_view=SubViewport.new()
	_view.name="OpeningCityViewport"
	_view.size=Vector2i(1280,720)
	_view.own_world_3d=true
	_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_view.gui_disable_input=true
	_view.msaa_3d=Viewport.MSAA_DISABLED
	_view.scaling_3d_scale=.85
	_world.add_child(_view)
	_street=Node3D.new()
	_street.set_script(STREET)
	_view.add_child(_street)
	_create_overlay()
	_skip = Button.new()
	_skip.text = "ATLA  ›"
	preload("res://scripts/arayuz.gd").style(_skip, "celik", 22)
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.offset_left = -150
	_skip.offset_right = -20
	_skip.offset_top = 16
	_skip.offset_bottom = 60
	_skip.modulate.a = 0.0
	_skip.pressed.connect(_finish)
	_layer.add_child(_skip)
	_anons=AudioStreamPlayer.new()
	_anons.stream=load(ACILIS_ANONSU_PATH) as AudioStream
	_anons.volume_db=0.0
	add_child(_anons)
	_bed=AudioStreamPlayer.new()
	_bed.stream=load(BED) as AudioStream
	_bed.volume_db=0.0
	add_child(_bed)
	Engine.set_meta("rn_anons_heard",false)
	if _anons.stream!=null: _anons.play()
	if _bed.stream!=null: _bed.play()
	_set_timeline(0.0)

func _label(size:int, color:Color, align:=HORIZONTAL_ALIGNMENT_LEFT, title:=false) -> Label:
	var l:=Label.new()
	l.add_theme_font_override("font",load("res://assets/fonts/Anton-Regular.ttf" if title else "res://assets/fonts/BarlowCondensed-SemiBold.ttf") as Font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",Color(.008,.012,.02,.96))
	l.add_theme_constant_override("outline_size",5 if size>30 else 3)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _create_overlay() -> void:
	_overlay=Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlay)
	_shade=ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color=Color(0,0,0,.0)
	_shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_shade)
	var topbar:=ColorRect.new()
	topbar.color=Color(.018,.023,.031,.81)
	topbar.anchor_right=1
	topbar.offset_bottom=76
	topbar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(topbar)
	var mark:=ColorRect.new()
	mark.color=Color("#bd372f")
	mark.position=Vector2(28,20);mark.size=Vector2(10,37)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(mark)
	_top=_label(23,Color("#f6e5d3"))
	_top.position=Vector2(48,8);_top.size=Vector2(620,62)
	_overlay.add_child(_top)
	_clock=_label(32,Color("#ffffff"),HORIZONTAL_ALIGNMENT_RIGHT,true)
	_clock.anchor_left=1;_clock.anchor_right=1
	_clock.offset_left=-365;_clock.offset_right=-172
	_clock.offset_top=9;_clock.offset_bottom=65
	_overlay.add_child(_clock)
	var lower:=ColorRect.new()
	lower.color=Color(.018,.023,.031,.74)
	lower.anchor_top=1;lower.anchor_bottom=1;lower.anchor_right=1
	lower.offset_top=-126
	lower.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(lower)
	_headline=_label(38,Color("#f8f3e8"))
	_headline.anchor_top=1;_headline.anchor_bottom=1;_headline.anchor_right=1
	_headline.offset_left=35;_headline.offset_right=-35
	_headline.offset_top=-122;_headline.offset_bottom=-64
	_overlay.add_child(_headline)
	_sub=_label(23,Color("#edd2bd"))
	_sub.anchor_top=1;_sub.anchor_bottom=1;_sub.anchor_right=1
	_sub.offset_left=35;_sub.offset_right=-35
	_sub.offset_top=-60;_sub.offset_bottom=-16
	_overlay.add_child(_sub)

func _set_timeline(t:float) -> void:
	_time=clampf(t,0.0,LENGTH)
	_street.seek(_time)
	var phase:String=_street.phase
	_top.text="RESET NIGHT   /   KURGUSAL ŞEHİR YAYINI"
	_shade.color=Color(0,0,0,0.0)
	match phase:
		"LIFE":
			_clock.text=Clock.before_start(6)
			_headline.text="AKŞAMIN SON SAKİN DAKİKALARI"
			_sub.text="Mahallede dükkanlar açık. Sokaklar hâlâ hareketli."
		"CLOSING":
			_clock.text=Clock.before_start(2 if _time<6.0 else 1)
			_headline.text="ŞEHİR KEPENKLERİNİ KAPATIYOR"
			_sub.text="Işıklar sönüyor. Alışveriş bitiyor. Son insanlar evlerine dönüyor."
		"NIGHT":
			_clock.text=Clock.START_LABEL
			_top.text="RESET NIGHT   /   KURGUSAL ACİL DURUM YAYINI"
			_headline.text="ARINMA GECESİ BAŞLADI"
			_sub.text="Sokaklar boşaldı. Normal hayat %s’ye kadar durdu." % Clock.END_LABEL
			_shade.color=Color(.07,.008,.012,.045)
		"DAWN":
			_clock.text="YARIN"
			_headline.text="ŞAFAKTA HAYAT YENİDEN BAŞLAYACAK"
			_sub.text="Sabah %s • Işıklar ve kepenkler yeniden açılacak." % Clock.END_LABEL
			_shade.color=Color(.97,.65,.34,.045)
		_:
			_clock.text=Clock.START_LABEL
			_headline.text="RESET NIGHT   •   BÖLÜM 1"
			_sub.text="%s • Şafakta şehir tekrar uyanacak." % Clock.WINDOW_LABEL
			_shade.color=Color(.01,.014,.02,.20)

	# Native test evidence derives from the actual on-screen label and live phase.
	if _last_logged_phase!=phase:
		_last_logged_phase=phase
		print("RN_OPENING phase=%s clock=%s" % [phase,_clock.text])

func _process(delta:float) -> void:
	if _leaving: return
	_set_timeline(_time+delta)
	if _time>1.0 and _skip.modulate.a<1.0:
		_skip.modulate.a=minf(1.0,_skip.modulate.a+delta*2.0)
	if _time>=LENGTH-HANDOFF:
		_finish()

func _unhandled_input(event:InputEvent) -> void:
	if _time<1.0 or _leaving: return
	var tap:=event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if tap or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not _leaving and get_tree().current_scene==self:
		_finish()

func _finish() -> void:
	if _leaving: return
	_leaving=true
	_skip.visible=false
	_back.mouse_filter=Control.MOUSE_FILTER_STOP
	var heard:=_anons.get_playback_position()>=ANONS_END or (_time>=ANONS_END and not _anons.playing)
	Engine.set_meta("rn_anons_heard",heard)
	if not heard: _anons.stop()
	var packed:=load(MENU_SCENE) as PackedScene
	if packed==null:
		get_tree().change_scene_to_file(MENU_SCENE)
		return
	var menu:=packed.instantiate()
	var tree:=get_tree()
	tree.root.add_child(menu)
	tree.current_scene=menu
	var tween:=create_tween()
	tween.set_parallel(true)
	tween.tween_property(_world,"modulate:a",0.0,HANDOFF)
	tween.tween_property(_overlay,"modulate:a",0.0,HANDOFF)
	tween.tween_property(_back,"modulate:a",0.0,HANDOFF*.60)
	tween.tween_property(_bed,"volume_db",-40.0,HANDOFF+1.5)
	tween.chain().tween_callback(queue_free)
