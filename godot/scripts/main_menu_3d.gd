extends Control
## Ana menü ve bütün sayfaları. Sayfaların ortak düzeni: solda geri tuşu ve başlık, sağda kredi ve
## elmas, altta içerik. Görünüş arayuz.gd ve menu_parca.gd'den, 3B modeller vitrin.gd'den gelir.

const GAME_SCENE := "res://scenes/Main3D.tscn"
const UI := preload("res://scripts/arayuz.gd")
const PARCA := preload("res://scripts/menu_parca.gd")
const VITRIN := preload("res://scripts/vitrin.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
const OUTPOST := preload("res://scripts/menu_outpost.gd")
const HOME := preload("res://scripts/menu_home.gd")
const YEARS := preload("res://scripts/purge_years.gd")
const YEAR_SCREEN := preload("res://scripts/year_screen.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")
const PORTRAITS := "res://assets/ui/menu/characters.jpg"
const CHARACTERS := [
	{"id": "leader", "name": "LİDER", "model": "survivor", "slot": Rect2(51, 62, 92, 63), "story": "Karakolun komutanı. Her yıl 20 Temmuz'da nöbet onun."},
	{"id": "sentinel", "name": "NÖBETÇİ", "model": "defender_f", "slot": Rect2(157, 62, 92, 63), "story": "Eski polis. Kapıyı kimseye bırakmaz."},
	{"id": "vanguard", "name": "ÖNCÜ", "model": "swat", "slot": Rect2(51, 133, 92, 63), "story": "Özel harekâttan ayrıldı, ekibin önünde yürür."},
	{"id": "scout", "name": "İZCİ", "model": "raider_punk_f", "slot": Rect2(157, 133, 92, 63), "story": "Sokakları ezbere bilir, çeteden kaçıp geldi."},
]
const CARS := [["polis", "POLİS ARACI"], ["devriye", "DEVRİYE KAMYONETİ"], ["polis_suv", "MÜDAHALE ARACI"], ["sedan", "SEDAN"], ["taksi", "TAKSİ"], ["station", "STATION"], ["minivan", "MİNİBÜS"], ["hatchback", "HATCHBACK"]]
const VERSION_NAME := "1.33.2"
const GraphicsQuality := preload("res://scripts/graphics_quality.gd")
const PORT := 2456

var _touch_editor: Control
var _body: VBoxContainer
var _header: HBoxContainer
var _notice: Label
var _notice_left := 0.0
var _join_address: LineEdit
var _lobby_status: Label
var _selected_character := "leader"
var _chapter := 1
var _selected_side := "defense"
var _settings := ConfigFile.new()
var _back_action := Callable()
var _scroll: ScrollContainer
var _panel_wrap: MarginContainer
var _version: Label
var _world: SubViewportContainer
var _world_view: SubViewport
var _world_ready:=false
var _phone_static:=false
var _shade: TextureRect
var _home: Control
var _years: Control
var _year_mode := "story"
var _name_edit: LineEdit
var _focus: Control
var _weapon := ""
var _market_tab := "silah"
var _car := 0
var _last_cancel_ms := -2000
var _last_system_back_ms := -2000
var _entered_at_ms := 0
var _page_back: Button

func _ready() -> void:
	_entered_at_ms = Time.get_ticks_msec()
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	get_tree().quit_on_go_back = false
	_settings.load("user://settings.cfg")
	_selected_character = str(_settings.get_value("player", "character", "leader"))
	_selected_side = str(_settings.get_value("player", "side", "defense"))
	if not NetworkManager.set_player_side(_selected_side):
		_selected_side = "defense"
		NetworkManager.set_player_side(_selected_side)
	_build_shell()
	_show_home()
	if Engine.has_meta("rn_lobby"):
		Engine.remove_meta("rn_lobby")
		_show_coop()
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()

func _build_shell() -> void:
	# The phone GPU fence watchdog failed from the constantly rendered menu
	# backdrop. Keep the original real Godot backdrop as a full-quality image
	# on phones; every interactive foreground element is still live. TV and
	# desktop retain the actual animated 3D outpost. Gameplay remains 3D.
	_phone_static=OS.has_feature("android") and not _is_android_tv()
	_world = SubViewportContainer.new()
	_world.name = "OutpostWorld"
	_world.stretch = true
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	_world_view = SubViewport.new()
	_world_view.own_world_3d = true
	GraphicsQuality.configure_viewport(_world_view, GraphicsQuality.quality())
	_world.add_child(_world_view)
	if _phone_static:
		_world_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_world.hide()
		var poster:=TextureRect.new()
		poster.name="ActualPhoneOutpost"
		poster.texture=load("res://assets/ui/menu/home/phone_menu_actual.png") as Texture2D
		poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		poster.mouse_filter=Control.MOUSE_FILTER_IGNORE
		poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(poster)
		_world_ready=true
		print("RN_MENU_WORLD_READY static_phone=1")
	elif OS.has_feature("android"):
		_world_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		call_deferred("_mount_outpost")
	else:
		_mount_outpost()

	# Sayfaların arkasındaki karartma: ortası biraz açık, kenarları koyu.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.028, 0.03, 0.04, 0.76))
	ramp.set_color(1, Color(0.008, 0.009, 0.012, 0.95))
	var glow := GradientTexture2D.new()
	glow.gradient = ramp
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.35)
	glow.fill_to = Vector2(1.05, 1.0)
	_shade = TextureRect.new()
	_shade.texture = glow
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	_home = Control.new()
	_home.set_script(HOME)
	_home.name = "HomeLayer"
	add_child(_home)
	_home.action.connect(_on_home_action)
	_years = Control.new()
	_years.set_script(YEAR_SCREEN)
	_years.name = "YearLayer"
	add_child(_years)
	_years.visible = false
	_years.chosen.connect(func(chapter: int) -> void: _choose_chapter(chapter, _year_mode))
	_years.back.connect(_show_home)
	_years.resume.connect(_continue_game)
	_years.ship_resume.connect(func()->void: _continue_game(true))

	_panel_wrap = MarginContainer.new()
	_panel_wrap.name = "PanelPage"
	_panel_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel_wrap)
	var page := UI.column(14)
	_panel_wrap.add_child(page)
	_header = UI.line(16)
	_header.custom_minimum_size.y = 58
	page.add_child(_header)
	_scroll = ScrollContainer.new()
	_scroll.name = "MenuScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = 12
	_scroll.clip_contents = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_scroll)
	# Plakaların parıltısı kaydırma kutusunun kenarında kesilmesin.
	var air := MarginContainer.new()
	air.mouse_filter = Control.MOUSE_FILTER_PASS
	air.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	air.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		air.add_theme_constant_override(side, 14)
	_scroll.add_child(air)
	_body = UI.column(14)
	_body.name = "MenuPage"
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	air.add_child(_body)

	_notice = UI.text("", 20, Color("#ffe2c4"), false, HORIZONTAL_ALIGNMENT_CENTER, false)
	_notice.add_theme_stylebox_override("normal", UI.pill(26, 10))
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = -74.0
	_notice.offset_bottom = -26.0
	_notice.visible = false
	add_child(_notice)

	_version = UI.text("v" + VERSION_NAME, 13, Color("#a9a4a0"), false, HORIZONTAL_ALIGNMENT_RIGHT, false)
	_version.add_theme_font_size_override("font_size", 13)
	add_child(_version)

func _process(delta: float) -> void:
	if _notice_left > 0.0:
		_notice_left -= delta
		_notice.modulate.a = clampf(_notice_left * 3.0, 0.0, 1.0)
		if _notice_left <= 0.0:
			_notice.visible = false

## Altta kısa süre görünen bilgi satırı.
func _say(message: String) -> void:
	_notice.text = message
	_notice.visible = message != ""
	_notice.modulate.a = 1.0
	_notice_left = 4.5
	_notice.move_to_front()

func _layout_menu() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	# Kamera deliği ve yuvarlak köşe payı.
	var left := 34.0
	var right := 34.0
	var window := Vector2(DisplayServer.window_get_size())
	if DisplayServer.is_touchscreen_available() and window.x > 0.0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		left += clampf(safe.position.x / window.x * view.x, 0.0, 64.0)
		right += clampf((window.x - safe.end.x) / window.x * view.x, 0.0, 64.0)
	if is_instance_valid(_panel_wrap):
		_panel_wrap.add_theme_constant_override("margin_left", int(left))
		_panel_wrap.add_theme_constant_override("margin_right", int(right))
		_panel_wrap.add_theme_constant_override("margin_top", 18)
		_panel_wrap.add_theme_constant_override("margin_bottom", 8)
	if is_instance_valid(_version):
		_version.position = Vector2(view.x - 110.0, view.y - 22.0)
		_version.size = Vector2(100, 18)

## Boş sayfa açar; yalnız ana ekranda arkadaki 3B sahne canlı kalır, sayfalarda son karesi durur.
func _clear_page() -> void:
	if is_instance_valid(_touch_editor):
		_touch_editor.hide()
		_touch_editor.queue_free()
		_touch_editor = null
	for child in _body.get_children() + _header.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	_layout_menu()
	_scroll.scroll_vertical = 0
	_notice.visible = false
	_back_action = Callable()
	_focus = null
	_home.visible = false
	_years.visible = false
	_version.visible = false
	_panel_wrap.visible = true
	_shade.visible = true
	_world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if _phone_static else SubViewport.UPDATE_ONCE
	call_deferred("_focus_first")

## Sayfa başlığı: geri tuşu, başlık, alt yazı ve isteğe göre kredi/elmas.
func _page(title: String, subtitle := "", back := Callable(), money := true) -> void:
	_clear_page()
	if not back.is_valid():
		back = _show_home
	_back_action = back
	var button := Button.new()
	button.text = "GERİ"
	button.name = "pageBack"
	_page_back = button
	button.custom_minimum_size = Vector2(128, 54)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(back)
	UI.style(button)
	UI.set_icon(button, "geri", 22)
	_header.add_child(button)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(16, 40)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.draw.connect(func() -> void: mark.draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(16, 0), Vector2(8, 40), Vector2(0, 40)]), Color("#e23a2b")))
	_header.add_child(mark)
	var names := UI.column(-6)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_child(names)
	names.add_child(UI.text(title, 32, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false))
	if subtitle != "":
		names.add_child(UI.text(subtitle, 17, UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	if money:
		_money("jeton", PlayerProfile.credits, UI.GOLD)
		_money("elmas", PlayerProfile.diamonds, Color("#8fd0ff"))

func _money(icon: String, value: int, color: Color) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.pill(16, 6))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := UI.line(10)
	box.add_child(line)
	line.add_child(UI.picture(UI.icon(icon), Vector2(28, 28), color))
	line.add_child(UI.text(PlayerProfile.format_number(value), 24, UI.INK, false, HORIZONTAL_ALIGNMENT_RIGHT, false))
	_header.add_child(box)

func _focus_first() -> void:
	if _home.visible:
		_home.start_button.grab_focus()
		return
	if _years.visible:
		return
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()
		return
	for root in [_body, _header]:
		for child in root.find_children("*", "BaseButton", true, false):
			var button := child as BaseButton
			if button.is_visible_in_tree() and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
				button.grab_focus()
				return

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _back_action.is_valid():
		get_viewport().set_input_as_handled()
		_request_back(false)

## Android can deliver a single remote Back as both Escape and a window
## notification. Suppress the duplicate so Settings -> Home does not turn
## into a second Home -> exit.
func _request_back(system_back: bool) -> void:
	get_tree().quit_on_go_back = false
	var now := Time.get_ticks_msec()
	if OS.has_feature("android"):
		if system_back:
			if now - _entered_at_ms < 650 or now - _last_system_back_ms < 650 or now - _last_cancel_ms < 650:
				_last_system_back_ms = now
				return
			_last_system_back_ms = now
		else:
			if now - _last_system_back_ms < 650:
				return
			_last_cancel_ms = now
	if _back_action.is_valid():
		_back_action.call()
	elif system_back:
		get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_request_back(true)

## Düğme: kind "kizil", "altin" ya da "celik".
func _button(parent: Control, caption: String, action: Callable, kind := "celik", box := Vector2(0, 54), icon := "") -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = box
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if box.x <= 0.0 else Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	UI.style(button, kind)
	if icon != "":
		UI.set_icon(button, icon, int(clampf(box.y * 0.44, 20, 34)))
	parent.add_child(button)
	return button

func _section(parent: Control, caption: String) -> void:
	parent.add_child(PARCA.Baslik.new(caption))


func _mount_outpost() -> void:
	if OS.has_feature("android"):
		await get_tree().process_frame
		await get_tree().process_frame
	if not is_instance_valid(_world_view): return
	var outpost := Node3D.new()
	outpost.set_script(OUTPOST)
	outpost.presentation_ready.connect(func():
		_world_ready=true
		_world_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if _home==null or _home.visible else SubViewport.UPDATE_ONCE
	)
	_world_view.add_child(outpost)

func _show_home() -> void:
	if LocalGamepad.joining:
		LocalGamepad.stop()
	_chapter = YEARS.open_until()
	if NetworkManager.game_mode == "coop":
		NetworkManager.close_session(false)
	_clear_page()
	_panel_wrap.visible = false
	_shade.visible = false
	_world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if _world_ready and not _phone_static else SubViewport.UPDATE_DISABLED
	_home.visible = true
	_version.visible = true
	_home.call("refresh")
	_home.call("set_side", _selected_side, _chapter)

func _on_home_action(id: String) -> void:
	match id:
		"start":
			_show_briefing("solo", _show_home)
		"story":
			_show_chapters("story")
		"attack", "defense":
			_set_side(id)
			_show_briefing("solo", _show_home)
		"coop":
			_show_coop()
		"profile":
			_show_profile()
		"credits", "diamonds", "market":
			_show_market("takas" if id == "diamonds" else "silah")
		"messages":
			_show_messages()
		"settings":
			_show_settings()
		"weapons":
			_show_weapons()
		"equipment":
			_show_equipment()
		"character":
			_show_characters()
		"garage":
			_show_garage()
		"missions":
			_show_missions()
		"achievements":
			_show_achievements()
		"ranking":
			_show_leaderboard()
		"event":
			_show_event()
		"rewards":
			_show_rewards()

func _set_side(value: String) -> void:
	_selected_side = value if NetworkManager.set_player_side(value) else "defense"
	_settings.set_value("player", "side", _selected_side)
	_settings.save("user://settings.cfg")

# ------------------------------------------------------------------ yıl seçimi ve brifing

## Bölüm seçimi: her kart bir yılın 20 Temmuz gecesi (year_screen.gd).
func _show_chapters(mode: String) -> void:
	_clear_page()
	_panel_wrap.visible = false
	_year_mode = mode
	_years.visible = true
	_years.refresh(_saved_chapter())
	_back_action = _show_home

func _saved_chapter() -> int:
	if not FileAccess.file_exists("user://save_game.dat"):
		return 0
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://save_game.dat"))
	return maxi(1, int(data.get("chapter", 1))) if data is Dictionary else 0

func _choose_chapter(year: int, mode: String) -> void:
	_chapter = year
	_show_briefing(mode, _show_chapters.bind(mode))

func _show_briefing(mode: String, back: Callable = Callable()) -> void:
	if not back.is_valid():
		back = _show_home
	var defense := _selected_side == "defense"
	var plan := YEARS.plan(_chapter)
	_page("GÖREV BRİFİNGİ", "%s   •   %s" % [plan.date, YEARS.map_name(_chapter)], back)
	var row := UI.line(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var poster := PARCA.Afis.new()
	poster.plan = plan
	poster.chapter = _chapter
	poster.map_name = YEARS.map_name(_chapter)
	poster.picture = _years._picture(_chapter)
	poster.custom_minimum_size = Vector2(420, 380)
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.size_flags_vertical = Control.SIZE_EXPAND_FILL
	poster.size_flags_stretch_ratio = 0.86
	row.add_child(poster)
	var side := UI.column(12)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(side)

	var sides := UI.line(12)
	side.add_child(sides)
	for entry in [["defense", "SAVUNMA", "kalkan"], ["attack", "TAARRUZ", "nisan"]]:
		var id: String = entry[0]
		var pick := _button(sides, entry[1], func() -> void: _switch_side_brief(id, mode, back), "celik", Vector2(0, 54), entry[2])
		pick.toggle_mode = true
		pick.button_pressed = _selected_side == id
		UI.style(pick, "celik", 23)
		pick.add_theme_color_override("font_color", UI.SOFT)

	var aims := UI.make_card("", 20, 12)
	aims.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(aims)
	var goals := _goals(plan, defense)
	# Az hedefte satırlar büyür, kutu boş durmaz.
	var roomy := goals.size() <= 3
	var list := UI.column(18 if roomy else 8)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	aims.add_child(list)
	_section(list, "3 YILDIZ   /   ZAFER + %%50 CAN + %d İMHA" % YEARS.star_target(plan))
	for i in range(goals.size()):
		var goal := UI.line(14)
		list.add_child(goal)
		goal.add_child(UI.Rozet.new("", str(i + 1), not defense, 48.0 if roomy else 40.0))
		var words := UI.text(goals[i], 25 if roomy else 21)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		goal.add_child(words)

	var foes := UI.make_card("", 16, 8)
	side.add_child(foes)
	var crowd := UI.line(8)
	foes.add_child(crowd)
	for foe in _enemies(plan):
		var chip := UI.column(0)
		chip.alignment = BoxContainer.ALIGNMENT_CENTER
		crowd.add_child(chip)
		var badge := UI.Rozet.new(foe[0], "", foe[0] == "tac", 48.0)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.renk = Color("#ffd9cf") if foe[0] == "tac" else Color("#e8e4df")
		chip.add_child(badge)
		chip.add_child(UI.text(foe[1], 16, UI.GOLD if foe[0] == "tac" else UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false))

	var last := UI.line(14)
	side.add_child(last)
	var arms := Button.new()
	arms.custom_minimum_size = Vector2(230, 78)
	arms.pressed.connect(func() -> void: _show_weapons("", func() -> void: _show_briefing(mode, back)))
	UI.style(arms)
	last.add_child(arms)
	var guns := UI.line(4)
	guns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	guns.offset_left = 14
	guns.offset_right = -14
	guns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arms.add_child(guns)
	for id in [PlayerProfile.loadout.primary, PlayerProfile.loadout.weapon]:
		var part := UI.column(-2)
		part.alignment = BoxContainer.ALIGNMENT_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		guns.add_child(part)
		var view := UI.picture(UI.gun_icon(str(ARSENAL.gun(id).model)), Vector2(90, 34))
		part.add_child(view)
		part.add_child(UI.text(str(ARSENAL.gun(id).short), 15, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false))
	var start := _button(last, "GÖREVE BAŞLA", func() -> void: _start_map(mode), "kizil", Vector2(0, 78), "oynat")
	UI.style(start, "kizil", 31)
	_focus = start

func _goals(plan: Dictionary, defense: bool) -> Array[String]:
	var waves: int = plan.waves.size()
	var hold := roundi(float(plan.hold))
	if plan.get("ship",false):
		return ["Kabin, restoran ve güvertede ikmal ara", "%d dalgayı atlat" % waves, "Atriyumu %d saniye koru" % hold]
	if plan.harbor:
		return ["Üç ikmal sandığını bul", "%d panoya güç ver, gelen %d saldırıyı durdur" % [waves, waves], "Feribot kalkana kadar iskeleyi %d saniye tut" % hold]
	if plan.chapter == 1:
		return ["Üç sandığın her birinde 2 sn bekle", "Siper al ve %d dalgayı püskürt" % waves, "Komuta noktasını %d saniye tut" % hold]
	var jobs := ""
	if "generator" in plan.tasks.values():
		jobs += "Jeneratörü çalıştır, "
	if "wounded" in plan.tasks.values():
		jobs += "yaralı nöbetçiyi kaldır, " if jobs != "" else "Yaralı nöbetçiyi kaldır, "
	var fight := "%d dalgayı püskürt" % waves if defense else "%d dalgalık karşı saldırıyı kır" % waves
	return ["Karakolun üç ikmal sandığını topla" if defense else "Kapıdan gir, üç ikmal sandığını ele geçir",
		jobs + fight,
		"Komuta noktasını %d saniye, şafağa kadar tut" % hold]

## Bu gece karşına kimler çıkacak: [simge, ad].
func _enemies(plan: Dictionary) -> Array:
	var who := [["sopa", "SOPALI"], ["nisan", "TABANCALI"]]
	for row in [["shields", "kalkan", "KALKANLI"], ["throwers", "molotof", "MOLOTOFÇU"], ["snipers", "durbun", "NİŞANCI"]]:
		if plan[row[0]].max() > 0:
			who.append([row[1], row[2]])
	who.append(["tac", "2 LİDER" if plan.bosses > 1 else "1 LİDER"])
	return who

func _switch_side_brief(side: String, mode: String, back: Callable) -> void:
	_set_side(side)
	_show_briefing(mode, back)

var _gamepad_status: Label
var _gamepad_continue: Button

func _show_gamepad_plus() -> void:
	LocalGamepad.begin_join()
	_page("Gamepad Plus", "Aynı cihazda yan yana oynayın.", _show_settings)
	var card := UI.make_card("", 26, 18)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(card)
	var box := UI.column(18)
	card.add_child(box)
	box.add_child(UI.text("İki ayrı oyun kolunu bağlayın", 30, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UI.text("Her oyuncu sırayla bir tuşa bassın veya analog kolunu kısa süre yana itin.
USB / Bluetooth ile bağlanan iki ayrı kol gerekir.", 24, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	_gamepad_status = UI.text("", 22, UI.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_gamepad_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_gamepad_status)
	_gamepad_continue = _button(box, "DEVAM ET", _gamepad_briefing, "kizil", Vector2(0, 70), "oynat")
	_focus = _gamepad_continue
	if not LocalGamepad.seats_changed.is_connected(_refresh_gamepad_plus):
		LocalGamepad.seats_changed.connect(_refresh_gamepad_plus)
	_refresh_gamepad_plus()

func _refresh_gamepad_plus() -> void:
	if not is_instance_valid(_gamepad_status) or not is_instance_valid(_gamepad_continue):
		return
	_gamepad_status.text = "OYUNCU 1  •  %s
OYUNCU 2  •  %s
%s" % [LocalGamepad.seat_name(1), LocalGamepad.seat_name(2), LocalGamepad.diagnostic_text()]
	_gamepad_continue.disabled = LocalGamepad.ready_count() != 2

func _gamepad_briefing() -> void:
	if LocalGamepad.ready_count() == 2:
		_show_briefing("local_gamepad", _show_gamepad_plus)

func _start_map(mode: String) -> void:
	if mode == "local_gamepad" and not LocalGamepad.activate():
		_say("İki ayrı oyun kolunu bağla, sırayla tuşa bas veya analog kolunu it.")
		_show_gamepad_plus()
		return
	if mode != "local_gamepad" and LocalGamepad.joining:
		LocalGamepad.stop()
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	NetworkManager.close_session(false)
	NetworkManager.chapter = _chapter
	NetworkManager.game_mode = mode
	NetworkManager.player_side = _selected_side
	var cover := PARCA.Yukleme.new()
	cover.plan = YEARS.plan(_chapter)
	cover.map_name = YEARS.map_name(_chapter)
	cover.picture = _years._picture(_chapter)
	add_child(cover)
	for i in range(3):
		await get_tree().process_frame
	var error := get_tree().change_scene_to_file(GAME_SCENE)
	if error != OK:
		cover.queue_free()
		_say("Oyun alanı açılamadı. Hata kodu: %d" % error)

# ------------------------------------------------------------------ ekip

func _show_coop() -> void:
	_page("EKİP LOBİSİ", "2–4 oyuncu • İnternet üzerinden özel oda. Herkeste aynı sürüm olmalı.")
	_chapter = 1
	var row := UI.line(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var host := UI.make_card("", 24, 18)
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(host)
	var left := UI.column(14)
	host.add_child(left)
	_section(left, "ODA KUR")
	left.add_child(PARCA.words("Geceyi ve tarafı sen seç", "Arkadaşların özel oda kodunla internetten katılır.", 23, 18))
	var select := _button(left, _lobby_caption(), _toggle_lobby_chapter, "celik", Vector2(0, 58), "takvim")
	select.name = "MapPicker"
	var sides := UI.line(12)
	left.add_child(sides)
	for entry in [["defense", "SAVUNMA", "kalkan"], ["attack", "TAARRUZ", "nisan"]]:
		var id: String = entry[0]
		var pick := _button(sides, entry[1], func() -> void: _lobby_side(id), "celik", Vector2(0, 54), entry[2])
		pick.name = "Taraf_" + id
		pick.toggle_mode = true
		pick.button_pressed = _selected_side == id
		UI.style(pick, "celik", 21)
	_focus = _button(left, "ODA OLUŞTUR", _host_game, "kizil", Vector2(0, 72), "ag")
	var guest := UI.make_card("", 24, 18)
	guest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(guest)
	var right := UI.column(14)
	guest.add_child(right)
	_section(right, "ODAYA KATIL")
	right.add_child(PARCA.words("Arkadaşının özel oda kodunu yaz", "Oda kodu sadece davet ettiğin arkadaşlarınla paylaşılır.", 23, 18))
	_join_address = LineEdit.new()
	_join_address.placeholder_text = "10 karakterli oda kodu"
	_join_address.custom_minimum_size.y = 58
	_join_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	right.add_child(_join_address)
	_button(right, "ODAYA KATIL", _join_game, "celik", Vector2(0, 62), "ileri")
	var state := UI.make_card("", 20, 12)
	_body.add_child(state)
	var foot := UI.line(16)
	state.add_child(foot)
	foot.add_child(UI.Rozet.new("ag", "", false, 48.0))
	_lobby_status = UI.text(NetworkManager.status_text, 20)
	_lobby_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_lobby_status)
	_button(foot, "LOBİDEN AYRIL", _leave_lobby, "celik", Vector2(210, 60), "cikis")
	_button(foot, "GÖREVE BAŞLA", _start_coop, "kizil", Vector2(330, 66), "oynat")
	if not NetworkManager.lobby_status_changed.is_connected(_on_lobby_status_changed):
		NetworkManager.lobby_status_changed.connect(_on_lobby_status_changed)

func _lobby_side(id: String) -> void:
	_set_side(id)
	for side in ["defense", "attack"]:
		var pick := _body.find_child("Taraf_" + side, true, false) as Button
		if pick != null:
			pick.set_pressed_no_signal(side == _selected_side)

func _toggle_lobby_chapter() -> void:
	# İki harita ekipte hep açıktı, öyle kalır; sonraki yıllar kazanıldıkça eklenir.
	_chapter = _chapter % maxi(2, YEARS.open_until()) + 1
	(_body.find_child("MapPicker", true, false) as Button).text = _lobby_caption()

func _lobby_caption() -> String:
	return "%s   •   %s   ›" % [YEARS.date_of(_chapter), YEARS.map_name(_chapter)]

func _host_game() -> void:
	var result: int = NetworkManager.host_game(PORT, 3)
	_lobby_status.text = NetworkManager.status_text

func _join_game() -> void:
	var address := _join_address.text.strip_edges()
	if address.is_empty():
		_lobby_status.text = "Katılmak için özel oda kodunu yaz."
		return
	var result: int = NetworkManager.join_game(address, PORT)
	_lobby_status.text = NetworkManager.status_text

func _on_lobby_status_changed(message: String) -> void:
	if is_instance_valid(_lobby_status):
		_lobby_status.text = message
		var picker := _body.find_child("MapPicker", true, false) as Button
		if picker != null:
			picker.disabled = not NetworkManager.is_host and NetworkManager.game_mode == "coop"

func _leave_lobby() -> void:
	NetworkManager.close_session()
	_lobby_status.text = NetworkManager.status_text

func _start_coop() -> void:
	if not NetworkManager.is_host:
		_lobby_status.text = "Oyunu yalnızca oda sahibi başlatabilir."
		return
	NetworkManager.start_match(_chapter, _selected_side)

# ------------------------------------------------------------------ silahlar, ekipman, karakter, garaj

var _weapons_back := Callable()

func _show_weapons(selected := "", back := Callable()) -> void:
	if selected == "":
		selected = str(PlayerProfile.loadout.primary)
		_weapons_back = back
	_weapon = selected
	_page("SİLAHLAR", "Bir ana silah, bir ikinci silah ve sopa taşırsın", _weapons_back)
	var row := UI.line(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 330
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	row.add_child(scroll)
	var list := UI.column(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id in PlayerProfile.GEAR:
		if PlayerProfile.GEAR[id][0] in ["primary", "weapon"]:
			_weapon_card(list, id)
	_weapon_card(list, "bat")

	var stage := Control.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_stretch_ratio = 1.5
	stage.custom_minimum_size.x = 300
	row.add_child(stage)
	var show := VITRIN.new()
	show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(show)
	var bat := selected == "bat"
	var data := ARSENAL.gun(selected)
	var item: Array = PlayerProfile.GEAR.get(selected, ["melee", "Çivili sopa", "Yakın dövüş • sessiz • kalkan kırar", 0, 0])
	show.gun("bat" if bat else str(data.model))
	var name := UI.text("ÇİVİLİ SOPA" if bat else str(data.name), 38, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER, false)
	name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	name.offset_bottom = 54
	stage.add_child(name)
	var note := UI.text(str(item[2]), 20, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.offset_top = 54
	note.offset_bottom = 82
	stage.add_child(note)

	var card := UI.make_card("", 22, 18)
	card.custom_minimum_size.x = 350
	row.add_child(card)
	var info := UI.column(13)
	card.add_child(info)
	_section(info, "ÖZELLİKLER")
	if bat:
		var hit := roundi(30.0 * (1.0 + 0.15 * PlayerProfile.upgrade_level("bat")))
		info.add_child(PARCA.meter("HASAR", 0.62 + 0.09 * PlayerProfile.upgrade_level("bat"), str(hit)))
		info.add_child(PARCA.meter("HIZ", 0.55, "orta", "altin"))
		info.add_child(PARCA.meter("MENZİL", 0.05, "2 m", "mavi"))
	else:
		var total := float(data.damage) * int(data.pellets)
		var rate := 60.0 / float(data.interval)
		var spare: int = int(data.reserve) + (int(data.mag) if ARSENAL.is_primary(selected) else 8) * PlayerProfile.upgrade_level("ammo")
		info.add_child(PARCA.meter("HASAR", sqrt(total / 125.0), "%s%s" % [str(snappedf(float(data.damage), 0.5)).trim_suffix(".0"), " x %d" % int(data.pellets) if int(data.pellets) > 1 else ""]))
		info.add_child(PARCA.meter("ATIŞ HIZI", sqrt(rate / 860.0), "%d / dk" % roundi(rate), "altin"))
		info.add_child(PARCA.meter("İSABET", clampf(1.0 - float(data.spread) * 11.0, 0.12, 1.0), "%d" % roundi(clampf(1.0 - float(data.spread) * 11.0, 0.12, 1.0) * 100.0), "yesil"))
		info.add_child(PARCA.meter("MENZİL", float(data.range) / 90.0, "%d m" % int(data.range), "mavi"))
		var ammo := UI.line(10)
		info.add_child(ammo)
		ammo.add_child(PARCA.fact("sarjor", str(data.mag), "şarjör"))
		ammo.add_child(PARCA.fact("ates", str(spare), "yedek"))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	if bat:
		_upgrade(info, "bat", func() -> void: _show_weapons("bat"))
	else:
		_focus = _gear_button(info, selected, func() -> void: _show_weapons(selected), Vector2(0, 66))

func _weapon_card(parent: Control, id: String) -> void:
	var bat := id == "bat"
	var item: Array = PlayerProfile.GEAR.get(id, ["melee", "Çivili sopa", "", 0, 0])
	var card := PARCA.Secim.new(Vector2(320, 62), id == _weapon, func() -> void: _show_weapons(id))
	card.text = str(item[1])
	parent.add_child(card)
	card.body.add_child(UI.picture(UI.gun_icon("sopa" if bat else str(ARSENAL.gun(id).model)), Vector2(108, 42), Color("#e9e5e0")))
	var kinds := {"primary": "ANA SİLAH", "weapon": "İKİNCİ SİLAH", "melee": "YAKIN DÖVÜŞ"}
	var words := PARCA.words(str(item[1]), kinds[item[0]], 20, 15)
	card.body.add_child(words)
	var worn: bool = bat or str(PlayerProfile.loadout.get(item[0], "")) == id
	if worn:
		card.body.add_child(UI.picture(UI.icon("onay"), Vector2(24, 24), UI.GREEN))
	elif not PlayerProfile.owned.has(id):
		card.body.add_child(UI.picture(UI.icon("kilit"), Vector2(24, 24), UI.GOLD))

## KUŞAN, KUŞANILDI ya da fiyatıyla AL.
func _gear_button(parent: Control, id: String, after: Callable, box := Vector2(0, 54)) -> Button:
	var item: Array = PlayerProfile.GEAR[id]
	var owned: bool = PlayerProfile.owned.has(id)
	var worn: bool = str(PlayerProfile.loadout.get(item[0], "")) == id
	var price := int(item[3])
	var button := _button(parent, "KUŞANILDI" if worn else ("KUŞAN" if owned else "%s   AL" % PlayerProfile.format_number(price)),
		func() -> void: _wear(id, after), "celik" if owned else "altin", box, "onay" if worn else ("degistir" if owned else "jeton"))
	button.disabled = worn or (not owned and PlayerProfile.credits < price)
	return button

func _wear(id: String, after: Callable) -> void:
	var fresh: bool = not PlayerProfile.owned.has(id)
	var done: bool = PlayerProfile.equip_item(id)
	after.call()
	var name := str(PlayerProfile.GEAR[id][1])
	_say(("%s alındı ve kuşanıldı." if fresh else "%s kuşanıldı.") % name if done else "Yetersiz kredi.")

## Geliştirme kartı: simge, ad, seviye çubuğu, fiyat.
func _upgrade(parent: Control, id: String, after: Callable) -> void:
	var info: Dictionary = PlayerProfile.UPGRADES[id]
	var level: int = PlayerProfile.upgrade_level(id)
	var cost: int = PlayerProfile.upgrade_cost(id)
	var card := UI.make_card("", 16, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var box := UI.column(9)
	card.add_child(box)
	var head := UI.line(12)
	box.add_child(head)
	var icons := {"armor": "yelek", "medkit": "ilkyardim", "molotov": "molotof", "ammo": "ates", "bat": "sopa"}
	head.add_child(UI.Rozet.new(icons.get(id, "arti"), "", false, 54.0))
	head.add_child(PARCA.words(str(info["name"]), str(info["desc"]), 20, 16))
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(room)
	box.add_child(UI.Cubuk.new(float(level) / float(info["max"]), "altin", 12.0, int(info["max"])))
	var button := _button(box, "EN ÜST SEVİYE" if cost < 0 else "%s   GELİŞTİR" % PlayerProfile.format_number(cost),
		func() -> void: _buy(id, after), "altin", Vector2(0, 50), "onay" if cost < 0 else "jeton")
	button.disabled = cost < 0 or PlayerProfile.credits < cost

func _buy(id: String, after: Callable) -> void:
	var message: String = PlayerProfile.buy_upgrade(id)
	after.call()
	_say(message)

func _stage(parent: Control, ratio := 1.0) -> VITRIN:
	var show := VITRIN.new()
	show.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show.size_flags_vertical = Control.SIZE_EXPAND_FILL
	show.size_flags_stretch_ratio = ratio
	show.custom_minimum_size.x = 240
	parent.add_child(show)
	return show

func _show_equipment() -> void:
	_page("EKİPMAN", "Göreve bunlarla başlarsın")
	var row := UI.line(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var show := _stage(row, 0.42)
	show.person(str(_character_entry(_selected_character)["model"]), str(ARSENAL.gun(PlayerProfile.loadout.primary).model), str(PlayerProfile.loadout.outfit))
	var side := UI.column(12)
	row.add_child(side)
	var facts := UI.line(10)
	side.add_child(facts)
	facts.add_child(PARCA.fact("kalp", str(100 + 20 * PlayerProfile.upgrade_level("armor")), "can", UI.GREEN))
	facts.add_child(PARCA.fact("ilkyardim", str(1 + PlayerProfile.upgrade_level("medkit")), "ilk yardım"))
	facts.add_child(PARCA.fact("molotof", str(3 + PlayerProfile.upgrade_level("molotov")), "molotof"))
	facts.add_child(PARCA.fact("fener", "1", "el feneri"))
	_section(side, "KIYAFET")
	var clothes := UI.line(12)
	side.add_child(clothes)
	for id in PlayerProfile.GEAR:
		if PlayerProfile.GEAR[id][0] == "outfit":
			_outfit(clothes, id, _show_equipment)
	_section(side, "GELİŞTİRME")
	var upgrades := UI.line(12)
	upgrades.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(upgrades)
	for id in ["armor", "medkit", "molotov"]:
		_upgrade(upgrades, id, _show_equipment)

func _outfit(parent: Control, id: String, after: Callable) -> void:
	var item: Array = PlayerProfile.GEAR[id]
	var worn: bool = PlayerProfile.loadout.outfit == id
	var card := UI.make_card("secili" if worn else "", 16, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var box := UI.column(9)
	card.add_child(box)
	var head := UI.line(12)
	box.add_child(head)
	var badge := UI.Rozet.new("yelek", "", false, 54.0)
	badge.renk = {"forest": Color("#9bc983"), "night": Color("#8fa9e8")}.get(id, Color("#d8d2ca"))
	head.add_child(badge)
	head.add_child(PARCA.words(str(item[1]), str(item[2]), 20, 16))
	_gear_button(box, id, after, Vector2(0, 50))

func _show_characters() -> void:
	_page("KARAKTER", "Parmağınla çevirebilirsin")
	var row := UI.line(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(grid)
	var sheet: Texture2D = load(PORTRAITS)
	for entry in CHARACTERS:
		var id: String = entry["id"]
		var card := PARCA.Secim.new(Vector2(212, 190), id == _selected_character, func() -> void: _select_character(id))
		card.text = str(entry["name"])
		grid.add_child(card)
		var box := UI.column(6)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		card.body.add_child(box)
		var face := AtlasTexture.new()
		face.atlas = sheet
		var slot: Rect2 = entry["slot"]
		face.region = Rect2(slot.position * 2.0, slot.size * 2.0).grow(-3.0)
		box.add_child(UI.picture(face, Vector2(178, 120)))
		var line := UI.line(8)
		box.add_child(line)
		var name := UI.text(str(entry["name"]), 22, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name)
		if id == _selected_character:
			line.add_child(UI.picture(UI.icon("onay"), Vector2(24, 24), UI.GREEN))
			_focus = card
	var chosen := _character_entry(_selected_character)
	var show := _stage(row, 1.0)
	show.person(str(chosen["model"]), str(ARSENAL.gun(PlayerProfile.loadout.primary).model), str(PlayerProfile.loadout.outfit))
	var panel := UI.make_card("", 24, 20)
	panel.custom_minimum_size.x = 360
	row.add_child(panel)
	var info := UI.column(12)
	panel.add_child(info)
	info.add_child(UI.text(str(chosen["name"]), 40, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false))
	info.add_child(UI.text(str(chosen["story"]), 20, UI.SOFT))
	_section(info, "ÜSTÜNDEKİLER")
	for id in [PlayerProfile.loadout.primary, PlayerProfile.loadout.weapon]:
		var line := UI.line(14)
		info.add_child(line)
		line.add_child(UI.picture(UI.gun_icon(str(ARSENAL.gun(id).model)), Vector2(104, 40), Color("#e9e5e0")))
		line.add_child(UI.text(str(PlayerProfile.GEAR[id][1]), 20, UI.INK, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	var facts := UI.line(10)
	info.add_child(facts)
	facts.add_child(PARCA.fact("kalp", str(100 + 20 * PlayerProfile.upgrade_level("armor")), "can", UI.GREEN))
	facts.add_child(PARCA.fact("yelek", str(PlayerProfile.GEAR[PlayerProfile.loadout.outfit][1]).split(" ")[0], "kıyafet"))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	var pair := UI.line(12)
	info.add_child(pair)
	_button(pair, "SİLAH", func() -> void: _show_weapons("", _show_characters), "celik", Vector2(0, 54), "ates")
	_button(pair, "EKİPMAN", _show_equipment, "celik", Vector2(0, 54), "yelek")
	_button(info, "SEÇ VE DEVAM ET", _show_home, "kizil", Vector2(0, 70), "onay")

func _select_character(value: String) -> void:
	_selected_character = value
	_settings.set_value("player", "character", value)
	_settings.save("user://settings.cfg")
	_show_characters()

func _character_entry(value: String) -> Dictionary:
	for entry in CHARACTERS:
		if entry["id"] == value:
			return entry
	return CHARACTERS[0]

func _show_garage() -> void:
	_page("GARAJ", "Gecenin araçları. Oyunda siper olurlar, sürülmezler.")
	var row := UI.line(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var prev := _button(row, "", func() -> void: _turn_garage(-1), "celik", Vector2(76, 96), "geri")
	var stage := UI.column(0)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(stage)
	var show := _stage(stage)
	show.car(str(CARS[_car][0]))
	stage.add_child(UI.text(str(CARS[_car][1]), 40, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER, false))
	stage.add_child(UI.text("%d / %d" % [_car + 1, CARS.size()], 19, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false))
	_focus = _button(row, "", func() -> void: _turn_garage(1), "celik", Vector2(76, 96), "ileri")
	prev.focus_neighbor_right = prev.get_path_to(_focus)

func _turn_garage(step: int) -> void:
	_car = posmod(_car + step, CARS.size())
	_show_garage()

# ------------------------------------------------------------------ market

func _show_market(tab := "") -> void:
	if tab != "":
		_market_tab = tab
	_page("MARKET", "Her şey oyunda kazanılan krediyle alınır, gerçek para yok")
	var tabs := UI.line(12)
	_body.add_child(tabs)
	for entry in [["silah", "SİLAHLAR", "ates"], ["kiyafet", "KIYAFETLER", "yelek"], ["gelistir", "GELİŞTİRME", "arti"], ["takas", "TAKAS", "elmas"]]:
		var id: String = entry[0]
		var pick := _button(tabs, entry[1], func() -> void: _show_market(id), "celik", Vector2(0, 54), entry[2])
		pick.toggle_mode = true
		pick.button_pressed = id == _market_tab
		UI.style(pick, "celik", 21)
	var again := func() -> void: _show_market()
	if _market_tab == "gelistir":
		var grid := _grid(3)
		for id in PlayerProfile.UPGRADES:
			_upgrade(grid, id, again)
	elif _market_tab == "takas":
		var card := UI.make_card("", 30, 26)
		_body.add_child(card)
		var line := UI.line(26)
		card.add_child(line)
		line.add_child(UI.picture(UI.icon("elmas"), Vector2(96, 96), Color("#8fd0ff")))
		line.add_child(UI.picture(UI.icon("ileri"), Vector2(44, 44), UI.SOFT))
		line.add_child(UI.picture(UI.icon("jeton"), Vector2(96, 96), UI.GOLD))
		var words := PARCA.words("100 elmas = 2.000 kredi", "Elması başarımlardan ve seviye atlayınca kazanırsın.", 30, 19)
		line.add_child(words)
		var swap := _button(line, "ÇEVİR", _exchange, "altin", Vector2(240, 74), "degistir")
		swap.disabled = PlayerProfile.diamonds < 100
	else:
		var grid := _grid(3)
		for id in PlayerProfile.GEAR:
			var item: Array = PlayerProfile.GEAR[id]
			if (_market_tab == "kiyafet") != (item[0] == "outfit"):
				continue
			if item[0] == "outfit":
				_outfit(grid, id, again)
				continue
			var worn: bool = PlayerProfile.loadout[item[0]] == id
			var card := UI.make_card("secili" if worn else "", 18, 14)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(card)
			var box := UI.column(8)
			card.add_child(box)
			box.add_child(UI.picture(UI.gun_icon(str(ARSENAL.gun(id).model)), Vector2(200, 76), Color("#efeae4")))
			box.add_child(PARCA.words(str(item[1]), str(item[2]), 23, 17))
			_gear_button(box, id, again, Vector2(0, 52))

func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_body.add_child(grid)
	return grid

func _exchange() -> void:
	var message: String = PlayerProfile.exchange_diamonds()
	_show_market()
	_say(message)

# ------------------------------------------------------------------ ayarlar

func _show_settings() -> void:
	if LocalGamepad.joining:
		LocalGamepad.stop()
	_page("AYARLAR", "Sürüm " + VERSION_NAME, _show_home, false)
	var row := UI.line(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var left := UI.make_card("", 24, 18)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	row.add_child(left)
	var box := UI.column(12)
	left.add_child(box)
	_section(box, "GRAFİK")
	_graphics_options(box)
	_section(box, "SES")
	_slider(box, "ses", "Genel ses", 0.0, 1.0, float(_settings.get_value("audio", "master", 0.8)), _set_master_volume)
	_slider(box, "muzik", "Müzik", 0.0, 1.0, float(_settings.get_value("audio", "music", 0.8)), _set_music_volume)
	_section(box, "KONTROL")
	_slider(box, "parmak", "Kamera hassasiyeti", 0.4, 3.0, MobileInputManager.touch_sensitivity / 0.005, _set_touch_sensitivity)
	_switch(box, "parmak", "Oyun kolu: dikey ekseni ters çevir", "Normalde yukarı itince yukarı bakar", MobileInputManager.invert_pad_vertical, func(on: bool) -> void: MobileInputManager.set_option("invert_pad_vertical", on))
	_switch(box, "titresim", "Titreşim", "Ateş ederken ve vurulunca telefon titrer", MobileInputManager.vibration, func(on: bool) -> void: MobileInputManager.set_option("vibration", on))
	_switch(box, "oto", "Otomatik ateş", "Nişan düşmanın üstündeyken kendisi ateş eder", MobileInputManager.auto_fire, func(on: bool) -> void: MobileInputManager.set_option("auto_fire", on))
	var right := UI.make_card("", 24, 18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var tools := UI.column(12)
	right.add_child(tools)
	_section(tools, "OYUN")
	var gamepad := _button(tools, "Gamepad Plus", _show_gamepad_plus, "celik", Vector2(0, 58), "oynat")
	gamepad.name = "gamepadPlus"
	gamepad.tooltip_text = "Aynı cihazda iki ayrı oyun koluyla birlikte oyna."
	_button(tools, "NİŞAN VE HAREKET", _show_controls, "celik", Vector2(0, 52), "nisan")
	_button(tools, "KAYITLI OYUNA DEVAM ET", _continue_game, "celik", Vector2(0, 58), "oynat")
	_button(tools, "GİZLİLİK POLİTİKASI", _open_privacy_policy, "celik", Vector2(0, 58), "ileri")
	_button(tools, "GÜNCELLEMELERİ DENETLE", _check_for_updates, "celik", Vector2(0, 58), "ileri")
	# Yalnız test sürümünde: sahip ileri yılları kazanmadan da deneyebilsin.
	if VERSION_NAME.ends_with("-test"):
		_button(tools, "BÜTÜN YILLARI AÇ  (TEST)", _open_all_years, "celik", Vector2(0, 58), "kilit")
	_button(tools, "EMEĞİ GEÇENLER", _show_credits, "celik", Vector2(0, 58), "yildiz")
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tools.add_child(gap)
	_button(tools, "OYUNDAN ÇIK", _exit_game, "kizil", Vector2(0, 58), "cikis")

func _show_controls() -> void:
	_page("NİŞAN VE HAREKET", "Bu ayarlar cihazına kaydedilir.", _show_settings, false)
	var row := UI.line(18)
	_body.add_child(row)
	var cols := []
	for i in 2:
		var panel := UI.make_card("", 24, 22)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panel)
		var col := UI.column(20)
		panel.add_child(col)
		cols.append(col)
	var m := MobileInputManager
	_section(cols[0], "HASSAS NİŞAN")
	_slider(cols[0], "nisan", "Nişan hassasiyeti", 0.25, 2.0, m.aim_scale, func(v: float) -> void: m.set_scale("aim_scale", v))
	_switch(cols[0], "oto", "Nişan yardımı", "Serbest atışta yakındaki görünür hedefe yönel.", m.assist, func(v: bool) -> void: m.set_option("assist", v))
	_switch(cols[0], "parmak", "Jiroskop", "Nişan alırken telefonu eğ. Sensör gerekir.", m.gyro_aim, func(v: bool) -> void: m.set_option("gyro_aim", v))
	_slider(cols[0], "parmak", "Jiroskop hızı", 0.25, 2.0, m.gyro_scale, func(v: float) -> void: m.set_scale("gyro_scale", v))
	_section(cols[1], "EKRAN VE HAREKET")
	_switch(cols[1], "kos", "Görünmez joystick", "Yalnızca parmağın ekrandayken göster.", m.floating_stick, func(v: bool) -> void: m.set_option("floating_stick", v))
	_switch(cols[1], "ates", "Soldaki ateş tuşu", "İkinci ateş tuşunu göster.", m.left_trigger, func(v: bool) -> void: m.set_option("left_trigger", v))
	_switch(cols[1], "titresim", "Kamera hareketini azalt", "Sarsıntıyı ve koşu sırasında açının değişimini azalt.", m.low_motion, func(v: bool) -> void: m.set_option("low_motion", v))
	_switch(cols[1], "nisan", "Birinci şahıs kamera", "Tek oyunculu eski yıllarda ayrıca FPS görüşü. Gemi zaten FPS.", GraphicsQuality.first_person(), func(v: bool) -> void: GraphicsQuality.save_first_person(v))
	var tools := UI.line(10)
	cols[1].add_child(tools)
	_button(tools, "TUŞ DÜZENİ", _show_editor, "kizil", Vector2(0, 58), "parmak")
	_button(tools, "AYARLARA DÖN", _show_settings, "celik", Vector2(0, 58), "geri")

func _show_editor() -> void:
	_clear_page()
	_panel_wrap.visible = false
	_back_action = _show_controls
	var editor := preload("res://scripts/tus_editor.gd").new()
	_touch_editor = editor
	editor.name = "TusEditor"
	editor.finished.connect(_show_controls)
	add_child(editor)

func _graphics_options(parent: Control) -> void:
	var choices := UI.line(8)
	parent.add_child(choices)
	var current := GraphicsQuality.quality()
	var selection := UI.text("Seçili: " + GraphicsQuality.NAMES[current], 19, UI.GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, false)
	selection.name = "graphicsSelection"
	var buttons: Array[Button] = []
	for i in range(GraphicsQuality.NAMES.size()):
		var button := Button.new()
		button.name = "graphicsQuality%d" % i
		button.text = GraphicsQuality.NAMES[i]
		button.custom_minimum_size = Vector2(0, 52)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = ["Akıcılık ve düşük donanım yükü", "Dengeli görüntü", "Daha net görüntü ve ayrıntı"][i]
		UI.style(button, "altin" if i == current else "celik")
		choices.add_child(button)
		buttons.append(button)
		button.pressed.connect(func() -> void:
			if not GraphicsQuality.save_quality(i):
				_say("Grafik ayarı kaydedilemedi.")
				return
			for j in range(buttons.size()):
				UI.style(buttons[j], "altin" if i == j else "celik")
			selection.text = "Seçili: " + GraphicsQuality.NAMES[i]
			buttons[i].grab_focus()
			if is_instance_valid(_page_back):
				_page_back.focus_neighbor_bottom = _page_back.get_path_to(buttons[i])
			GraphicsQuality.configure_viewport(_world_view, i)
			_world_view.render_target_update_mode = SubViewport.UPDATE_DISABLED if _phone_static else SubViewport.UPDATE_ONCE
		)
	# Android TV's focus search differs from desktop. Do not let it infer
	# an adjacent quality button when the user presses UP for GERİ.
	for j in range(buttons.size()):
		var quality_button := buttons[j]
		if is_instance_valid(_page_back):
			quality_button.focus_neighbor_top = quality_button.get_path_to(_page_back)
		if j > 0:
			quality_button.focus_neighbor_left = quality_button.get_path_to(buttons[j - 1])
		if j < buttons.size() - 1:
			quality_button.focus_neighbor_right = quality_button.get_path_to(buttons[j + 1])
	parent.add_child(selection)
	_focus = buttons[current]
	if is_instance_valid(_page_back):
		_page_back.focus_neighbor_bottom = _page_back.get_path_to(_focus)

func _slider(parent: Control, icon: String, caption: String, low: float, high: float, value: float, action: Callable) -> void:
	var line := UI.line(16)
	parent.add_child(line)
	line.add_child(UI.Rozet.new(icon, "", false, 48.0))
	var name := UI.text(caption, 20, UI.INK, false, HORIZONTAL_ALIGNMENT_LEFT, false)
	name.custom_minimum_size.x = 176
	line.add_child(name)
	var bar := UI.slider(low, high, 0.05, value)
	line.add_child(bar)
	var shown := UI.text("%d" % roundi(value * 100.0), 21, UI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT, false)
	shown.custom_minimum_size.x = 48
	line.add_child(shown)
	bar.value_changed.connect(func(now: float) -> void:
		shown.text = "%d" % roundi(now * 100.0)
		action.call(now))

func _switch(parent: Control, icon: String, caption: String, desc: String, value: bool, action: Callable) -> void:
	var line := UI.line(16)
	parent.add_child(line)
	line.add_child(UI.Rozet.new(icon, "", false, 48.0))
	line.add_child(PARCA.words(caption, desc, 20, 16))
	var toggle := UI.Salter.new(value)
	toggle.toggled.connect(action)
	line.add_child(toggle)

func _show_credits() -> void:
	_page("EMEĞİ GEÇENLER", "", _show_settings, false)
	var card := UI.make_card("", 30, 24)
	_body.add_child(card)
	card.add_child(UI.text("Yazı tipleri: Anton ve Barlow Condensed (SIL Open Font License).\nMenü görselleri oyun sahibinin tasarımından; düğme, pencere ve simgeler oyun için çizildi.\nİnsanlar: Microsoft Rocketbox (MIT), DanlyVostok ve SpatialNeglect (CC BY 4.0). Hareketler: Mesh2Motion (CC0).\nSilahlar: r4m, wburton, Stein Games, Vintar, Kendrick Russell (CC BY 4.0) ve Microsoft Rocketbox (MIT). Sesler: Freesound ve Kenney (CC0).\nAraçlar: Comrade1280 (CC BY 4.0). Çevre binaları: Daniel Zhabotinsky (CC BY 4.0).\nKaplama ve eşyalar: Poly Haven ve ambientCG (CC0). Modeller oyun için uyarlandı.\nCC BY 4.0: creativecommons.org/licenses/by/4.0", 20, Color("#ded7d0")))

func _open_all_years() -> void:
	YEARS.open_all()
	_show_chapters("story")

func _set_master_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.0001)))
	_settings.set_value("audio", "master", value)
	_settings.save("user://settings.cfg")

func _set_music_volume(value: float) -> void:
	_settings.set_value("audio", "music", value)
	_settings.save("user://settings.cfg")
	var music: GDScript = load("res://scripts/muzik.gd")
	music.ensure_bus()
	music.set_level(value)

func _set_touch_sensitivity(value: float) -> void:
	_settings.set_value("controls", "touch_sensitivity", value)
	_settings.save("user://settings.cfg")
	MobileInputManager.set_touch_sensitivity(0.005 * value)

func _continue_game(ship: bool = false) -> void:
	if not SaveManager.resume(ship):
		_say("Geçerli bir tek oyunculu kayıt bulunamadı.")

func _exit_game() -> void:
	get_tree().quit()

# ------------------------------------------------------------------ profil, sıralama

func _show_profile() -> void:
	var p := PlayerProfile
	_page("PROFİL", "Seviye %d" % p.level)
	var row := UI.line(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var show := _stage(row, 0.45)
	show.person(str(_character_entry(_selected_character)["model"]), str(ARSENAL.gun(p.loadout.primary).model), str(p.loadout.outfit))
	var side := UI.column(16)
	row.add_child(side)
	var id_card := UI.make_card("", 24, 18)
	side.add_child(id_card)
	var top := UI.column(12)
	id_card.add_child(top)
	_section(top, "OYUNCU ADI")
	var line := UI.line(12)
	top.add_child(line)
	_name_edit = LineEdit.new()
	_name_edit.text = p.player_name
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size.y = 56
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_name_edit)
	_focus = _button(line, "KAYDET", _save_name, "celik", Vector2(180, 56), "kalem")
	var level := UI.line(14)
	top.add_child(level)
	level.add_child(UI.Rozet.new("", str(p.level), true, 56.0))
	var bar := UI.column(6)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	level.add_child(bar)
	bar.add_child(UI.text("%d / %d XP" % [p.xp, p.xp_to_next()], 19, UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	bar.add_child(UI.Cubuk.new(p.xp_ratio(), "altin", 16.0))
	_section(side, "TOPLAM")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	side.add_child(grid)
	for entry in [["kafa", "kills", "etkisiz düşman"], ["yildiz", "wins", "atlatılan gece"], ["simsek", "waves", "püskürtülen dalga"], ["sandik", "crates", "açılan sandık"], ["konum", "games", "oynanan görev"], ["elmas", "", "başarım"]]:
		var value: int = p.stat(entry[1]) if entry[1] != "" else p.achievements_claimed.size()
		grid.add_child(PARCA.fact(entry[0], p.format_number(value), entry[2]))

func _save_name() -> void:
	PlayerProfile.rename(_name_edit.text)
	_say("Ad kaydedildi.")

func _show_leaderboard() -> void:
	_page("SIRALAMA", "Bu telefondaki rekorların")
	var records := ConfigFile.new()
	records.load("user://records.cfg")
	for chapter in range(1, YEARS.open_until(records) + 1):
		var plan := YEARS.plan(chapter)
		var done := YEARS.is_done(chapter, records)
		var card := UI.make_card("", 18, 10)
		_body.add_child(card)
		var line := UI.line(18)
		card.add_child(line)
		line.add_child(UI.Rozet.new("", str(chapter), done, 50.0))
		line.add_child(UI.picture(_years._picture(chapter), Vector2(112, 62)))
		line.add_child(PARCA.words(str(plan.name), "%s   •   %s" % [plan.date, YEARS.map_name(chapter)], 23, 17))
		var stars := UI.line(4)
		stars.size_flags_horizontal = Control.SIZE_SHRINK_END
		line.add_child(stars)
		for i in range(3):
			stars.add_child(UI.picture(UI.icon("yildiz"), Vector2(30, 30), UI.GOLD if i < YEARS.stars_of(chapter, records) else Color(1, 1, 1, 0.16)))
		var best := UI.text(PlayerProfile.format_number(YEARS.best_of(chapter, records)), 32, UI.INK if done else UI.FAINT, true, HORIZONTAL_ALIGNMENT_RIGHT, false)
		best.custom_minimum_size.x = 150
		line.add_child(best)
	_body.add_child(UI.text("Çevrimiçi sıralama yok; başka oyuncuların skorları görünmez.", 17, UI.FAINT, false, HORIZONTAL_ALIGNMENT_CENTER))

# ------------------------------------------------------------------ mesajlar, görevler, ödüller

func _show_messages() -> void:
	_page("MESAJLAR")
	if PlayerProfile.messages.is_empty():
		_body.add_child(UI.text("Mesaj yok.", 22, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	for m in PlayerProfile.messages:
		var fresh := not bool(m.get("read", false))
		var card := UI.make_card("secili" if fresh else "", 20, 14)
		_body.add_child(card)
		var line := UI.line(18)
		card.add_child(line)
		line.add_child(UI.Rozet.new("mektup", "", fresh, 52.0))
		line.add_child(PARCA.words(str(m.get("title", "")), str(m.get("body", "")), 23, 18))
		line.add_child(UI.text(str(m.get("date", "")), 17, UI.FAINT, false, HORIZONTAL_ALIGNMENT_RIGHT, false))
	PlayerProfile.mark_all_read()

## Ödüllü satır: simge, ad, ilerleme, ödül ve AL düğmesi.
func _prize(parent: Control, icon: String, title: String, desc: String, value: int, goal: int, prize: Array, claimed: bool, action: Callable) -> void:
	var done := value >= goal
	var card := UI.make_card("kapali" if claimed else ("secili" if done else ""), 18, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var line := UI.line(16)
	card.add_child(line)
	line.add_child(UI.Rozet.new(icon, "", done and not claimed, 56.0))
	var middle := PARCA.words(title, desc, 22, 17, UI.FAINT if claimed else UI.INK)
	line.add_child(middle)
	var progress := UI.line(10)
	middle.add_child(progress)
	progress.add_child(UI.Cubuk.new(float(mini(value, goal)) / float(goal), "yesil" if done else "altin", 12.0))
	progress.add_child(UI.text("%d / %d" % [mini(value, goal), goal], 17, UI.SOFT, false, HORIZONTAL_ALIGNMENT_RIGHT, false))
	var gifts := UI.column(0)
	gifts.size_flags_horizontal = Control.SIZE_SHRINK_END
	gifts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(gifts)
	for gift in prize:
		var part := UI.line(6)
		gifts.add_child(part)
		part.add_child(UI.picture(UI.icon(gift[0]), Vector2(22, 22), gift[2]))
		part.add_child(UI.text(gift[1], 19, UI.INK, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	var button := _button(line, "ALINDI" if claimed else ("AL" if done else "SÜRÜYOR"), action, "altin" if done and not claimed else "celik", Vector2(138, 54), "onay" if claimed else "")
	button.disabled = claimed or not done
	if done and not claimed and _focus == null:
		_focus = button

func _show_missions() -> void:
	_page("GÜNLÜK GÖREVLER", "Her gün yenilenir")
	var icons := {"kills": "kafa", "crates": "sandik", "waves": "simsek"}
	for m in PlayerProfile.DAILY:
		var id: String = m["id"]
		_prize(_body, icons.get(id, "yildiz"), str(m["text"]), "", PlayerProfile.daily_value(id), int(m["goal"]),
			[["jeton", PlayerProfile.format_number(int(m["credits"])), UI.GOLD], ["simsek", "%d XP" % int(m["xp"]), UI.BLUE]], PlayerProfile.daily_claimed.has(id), func() -> void: _claim(PlayerProfile.claim_daily(id), _show_missions))
		(_body.get_child(-1) as Control).custom_minimum_size.y = 140

func _show_achievements() -> void:
	_page("BAŞARIMLAR", "Elmasın kaynağı")
	var grid := _grid(2)
	var icons := {"kills": "kafa", "crates": "sandik", "wins": "yildiz", "both_sides": "kalkan", "games": "kupa"}
	for a in PlayerProfile.ACHIEVEMENTS:
		var id: String = a["id"]
		_prize(grid, icons.get(a["stat"], "kupa"), str(a["text"]), str(a["desc"]), PlayerProfile.stat(str(a["stat"])), int(a["goal"]),
			[["elmas", str(int(a["diamonds"])), Color("#8fd0ff")]], PlayerProfile.achievements_claimed.has(id), func() -> void: _claim(PlayerProfile.claim_achievement(id), _show_achievements))

func _claim(message: String, page: Callable) -> void:
	page.call()
	_say(message)

func _show_event() -> void:
	_page("KARAKOL HAFTASI", "Geceyi iki taraftan da kazan")
	var row := UI.line(18)
	_body.add_child(row)
	for entry in [["defense", "SAVUNMA", "Karakolu şafağa kadar tut", "kalkan", "win_defense"], ["attack", "TAARRUZ", "Karakolu çeteden geri al", "nisan", "win_attack"]]:
		var won: bool = PlayerProfile.stat(entry[4]) > 0
		var card := UI.make_card("secili" if won else "", 24, 20)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var box := UI.column(14)
		card.add_child(box)
		var head := UI.line(16)
		box.add_child(head)
		head.add_child(UI.Rozet.new(entry[3], "", entry[0] == "attack", 72.0))
		head.add_child(PARCA.words(entry[1], entry[2], 32, 19))
		var state := UI.line(10)
		box.add_child(state)
		state.add_child(UI.picture(UI.icon("onay" if won else "saat"), Vector2(26, 26), UI.GREEN if won else UI.SOFT))
		state.add_child(UI.text("Kazanıldı" if won else "Henüz kazanılmadı", 20, UI.GREEN if won else UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false))
		var side: String = entry[0]
		_button(box, "OYNA", func() -> void: _switch_side_brief(side, "solo", _show_event), "celik" if won else "kizil", Vector2(0, 66), "oynat")
	var gift := UI.make_card("", 24, 16)
	_body.add_child(gift)
	var line := UI.line(18)
	gift.add_child(line)
	line.add_child(UI.picture(UI.icon("elmas"), Vector2(60, 60), Color("#8fd0ff")))
	line.add_child(PARCA.words("80 elmas", "İki tarafı da kazanınca \"İki Cephe\" başarımından alınır", 26, 18))
	_button(line, "BAŞARIMLAR", _show_achievements, "altin", Vector2(230, 60), "kupa")

func _show_rewards() -> void:
	_page("GÜNLÜK ÖDÜL", "Her gün gel, seri bozulmasın")
	var p := PlayerProfile
	var ready: bool = p.reward_available()
	var next: int = p.next_reward_index() if ready else p.reward_streak % p.DAILY_REWARD.size()
	var row := UI.line(12)
	_body.add_child(row)
	for i in p.DAILY_REWARD.size():
		var taken := i < next
		var today := i == next and ready
		var card := UI.make_card("secili" if today else ("kapali" if taken else ""), 10, 16)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		card.custom_minimum_size.y = 290
		var box := UI.column(16)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(box)
		box.add_child(UI.text("GÜN %d" % (i + 1), 22, UI.GOLD if today else UI.SOFT, true, HORIZONTAL_ALIGNMENT_CENTER, false))
		var last := i == p.DAILY_REWARD.size() - 1
		box.add_child(UI.picture(UI.icon("onay" if taken else ("elmas" if last else "jeton")), Vector2(96, 96), UI.GREEN if taken else (Color("#8fd0ff") if last else UI.GOLD)))
		box.add_child(UI.text(p.format_number(int(p.DAILY_REWARD[i])), 30, UI.INK, false, HORIZONTAL_ALIGNMENT_CENTER, false))
		box.add_child(UI.text("+25 elmas" if last else "kredi", 19, Color("#8fd0ff") if last else UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false))
	var foot := UI.column(12)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(foot)
	foot.add_child(UI.text("Gün %d ödülü hazır" % (next + 1) if ready else "Bugünün ödülü alındı, yarın yine gel", 22, UI.GOLD if ready else UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER))
	var button := _button(foot, "ÖDÜLÜ AL" if ready else "ALINDI", func() -> void: _claim(PlayerProfile.claim_reward(), _show_rewards), "altin", Vector2(420, 76), "jeton" if ready else "onay")
	UI.style(button, "altin", 28)
	button.disabled = not ready
	_focus = button

func _is_android_tv() -> bool:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return false
	var runtime = Engine.get_singleton("AndroidRuntime")
	var context = runtime.getApplicationContext()
	if context == null:
		return false
	var manager = context.getPackageManager()
	return manager != null and bool(manager.hasSystemFeature("android.software.leanback"))

func _open_privacy_policy() -> void:
	if _is_android_tv():
		_show_tv_privacy_page()
	else:
		OS.shell_open("https://fk-game-gizlilik.bluechipmunk4.chatgpt.site/reset-night/")

func _show_tv_privacy_page(index := 0) -> void:
	var parts := [["Kapsam","RESET NIGHT Google Play sürümü. Yerel profil, ayarlar, oyun kayıtları ve ilerleme cihazda saklanır."],["Anonim kullanım sayımı","İzin verirseniz uygulama açıkken dakikada bir, bu kuruluma özel rastgele bir kimlik, uygulamanın adı ve sunucu saati Google Firebase üzerinde ayrı bir veritabanına gönderilir. Ad, e-posta, telefon, Google hesabı, reklam kimliği, cihaz kimliği, konum veya oyun içeriği gönderilmez. Sahteciliği önlemek için Google IP adresini ve cihaz bütünlük bilgisini işleyebilir; bunlar sayım kaydında saklanmaz."],["Veri ve silme","Oyun kayıtlarını Android ayarlarından silebilirsiniz. Sayım ilk açılışta size sorulur, izin vermezseniz hiçbir şey gönderilmez. Panel son 7 günü gösterir; daha eski kayıtlar düzenli temizlenir. Sayımı Ayarlar bölümündeki Anonim kullanım sayımı satırından kapatabilirsiniz; kapatınca kendi kaydınız ve anonim sayım hesabınız silinir. Bu veriler satılmaz ve paylaşılmaz."],["İletişim","Gizlilik: fatihkoc7@gmail.com. Parola ya da erişim belirteci göndermeyin."]]
	index = clampi(index, 0, parts.size() - 1)
	_page("GİZLİLİK POLİTİKASI", "RESET NIGHT • %d/%d" % [index+1, parts.size()], _show_settings, false)
	var card := UI.make_card("", 24, 18)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(card)
	var box := UI.column(18)
	card.add_child(box)
	box.add_child(UI.text(str(parts[index][0]), 28, UI.GOLD, true))
	box.add_child(UI.text(str(parts[index][1]), 23, UI.INK))
	var nav := UI.line(18)
	box.add_child(nav)
	if index > 0:
		_button(nav, "ÖNCEKİ", _show_tv_privacy_page.bind(index-1), "celik", Vector2(160, 54), "geri")
	if index + 1 < parts.size():
		_focus = _button(nav, "SONRAKİ", _show_tv_privacy_page.bind(index+1), "celik", Vector2(160, 54), "ileri")
	else:
		_focus = _button(nav, "AYARLARA DÖN", _show_settings, "celik", Vector2(180, 54), "geri")

func _check_for_updates() -> void:
	if _is_android_tv():
		var result := OS.shell_open("market://details?id=com.fatihkoc.resetnight.godot3d")
		if result != OK:
			_say("Google Play mağazasından RESET NIGHT güncellemelerini denetleyebilirsiniz.")
		return
	OS.shell_open("https://play.google.com/store/apps/details?id=com.fatihkoc.resetnight.godot3d")
