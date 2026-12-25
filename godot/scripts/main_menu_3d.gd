extends Control

const GAME_SCENE:= "res://scenes/Main3D.tscn"
const BUILDER = preload("res://scripts/ui_asset_builder.gd")
const ART_SCREEN:= preload("res://scripts/art_screen.gd")
const ITEM_TILE:= preload("res://scripts/item_tile.gd")
const HUMAN_MODEL:= preload("res://scripts/human_model.gd")
const OUTPOST:= preload("res://scripts/menu_outpost.gd")
const HOME:= preload("res://scripts/menu_home.gd")
const ART:= {
	"street": ["res://assets/reference/02-sokak-yakin-dovus.jpg", Vector2(1024, 572)],
	"modes": ["res://assets/reference/03-mod-sahneleri.jpg", Vector2(1024, 572)],
	"characters": ["res://assets/ui/menu/characters.jpg", Vector2(928, 398)],
}

const CHARACTERS:= [
	{"id": "leader", "name": "LİDER", "model": "survivor", "slot": Rect2(51, 62, 92, 63)},
	{"id": "sentinel", "name": "NÖBETÇİ", "model": "defender_f", "slot": Rect2(157, 62, 92, 63)},
	{"id": "vanguard", "name": "ÖNCÜ", "model": "swat", "slot": Rect2(51, 133, 92, 63)},
	{"id": "scout", "name": "İZCİ", "model": "raider_punk_f", "slot": Rect2(157, 133, 92, 63)},
]
const LOCKED_SLOTS:= [Rect2(51, 205, 92, 63), Rect2(157, 205, 92, 63)]
const VERSION_NAME:= "1.28.0-test"
const YEARS:= preload("res://scripts/purge_years.gd")
const YEAR_SCREEN:= preload("res://scripts/year_screen.gd")
const FONTS:= preload("res://scripts/ui_fonts.gd")
const PORT:= 2456
const TEST_RELEASES := "https://github.com/FatihKoc81/RESET-NIGHT/releases"

var _body: VBoxContainer
var _notice: Label
var _join_address: LineEdit
var _lobby_status: Label
var _selected_character:= "leader"
var _chapter := 1
var _selected_side:= "defense"
var _settings:= ConfigFile.new()
var _back_action:= Callable()
var _scroll: ScrollContainer
var _art: Control
var _panel_wrap: CenterContainer
var _panel: PanelContainer
var _version: Label
var _preview_model: Node3D
var _world: SubViewportContainer
var _dim: ColorRect
var _home: Control
var _years: Control
var _year_mode:= "story"
var _name_edit: LineEdit

func _ready() -> void :

	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var builder := BUILDER.new()
	theme = builder.setup_theme()
	builder.free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_settings.load("user://settings.cfg")
	_selected_character = str(_settings.get_value("player", "character", "leader"))
	_selected_side = str(_settings.get_value("player", "side", "defense"))


	var faction_manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(faction_manager):
		if not faction_manager.set_player_side(_selected_side):
			_selected_side = "defense"
			faction_manager.set_player_side(_selected_side)
	else:
		_selected_side = "defense"
	_build_shell()
	_show_home()
	if Engine.has_meta("rn_lobby"):
		Engine.remove_meta("rn_lobby")
		_show_coop()
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()

func _build_shell() -> void :

	_world = SubViewportContainer.new()
	_world.name = "OutpostWorld"
	_world.stretch = true
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	var viewport:= SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	_world.add_child(viewport)
	var outpost:= Node3D.new()
	outpost.set_script(OUTPOST)
	viewport.add_child(outpost)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)



	_art = Control.new()
	_art.set_script(ART_SCREEN)
	_art.name = "MenuArt"
	add_child(_art)
	_art.visible = false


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
	_years.chosen.connect(func(chapter: int): _choose_chapter(chapter, _year_mode))
	_years.back.connect(func(): _show_home())
	_years.resume.connect(func(): _continue_game())


	_panel_wrap = CenterContainer.new()
	_panel_wrap.name = "PanelPage"
	_panel_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel_wrap)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", STORE.panel_skin())
	_panel_wrap.add_child(_panel)

	var scroll:= ScrollContainer.new()
	scroll.name = "MenuScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_panel.add_child(scroll)
	_scroll = scroll

	_body = VBoxContainer.new()
	_body.name = "MenuPage"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)


	_notice = _label("", 15, "#f1d2c8")
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.anchor_left = 0.2
	_notice.anchor_right = 0.8
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.offset_top = -44.0
	_notice.offset_bottom = -12.0
	_notice.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_notice.add_theme_constant_override("shadow_offset_y", 2)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notice)

	_version = _label("v" + VERSION_NAME, 12, "#a9a4a0")
	_version.autowrap_mode = TextServer.AUTOWRAP_OFF
	_version.position = Vector2(14, 8)
	_version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_version)

func _layout_menu() -> void :
	var view:= get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var panel_w:= clampf(view.x * 0.5, 420.0, 680.0)
	if is_instance_valid(_version):
		_version.position = Vector2(view.x - 90.0, view.y - 22.0)
	if is_instance_valid(_scroll):
		_scroll.custom_minimum_size = Vector2(panel_w, minf(view.y * 0.82, 620.0))


func _use_art(key: String, show_all:= false) -> void :
	var entry: Array = ART[key]
	_art.setup(load(entry[0]) as Texture2D, entry[1], show_all)
	_art.visible = true
	_world.visible = false
	_panel_wrap.visible = false
	_version.visible = false


func _use_panel(key: String, dim:= 0.62) -> void :
	if ART.has(key):
		var entry: Array = ART[key]
		_art.setup(load(entry[0]) as Texture2D, entry[1], false)
		_art.dim = dim
		_art.visible = true
		_world.visible = false
	else:

		_art.visible = false
		_world.visible = true
		_dim.color = Color(0, 0, 0, clampf(dim, 0.0, 0.85))
	_panel_wrap.visible = true
	_version.visible = false

func _label(value: String, font_size: int, color: String) -> Label:
	var label:= Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(color))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _clear_page() -> void :
	for child in _body.get_children():
		child.queue_free()
	_layout_menu()
	_body.add_theme_constant_override("separation", 8)
	_art.clear()
	_preview_model = null
	_notice.text = ""
	_back_action = Callable()
	_home.visible = false
	_years.visible = false
	_use_panel("home")

	call_deferred("_focus_first")

func _focus_first() -> void :
	if _home.visible:
		_home.start_button.grab_focus()
		return
	if _years.visible:
		return
	var root: Control = _body if _panel_wrap.visible else _art
	for child in root.find_children("*", "Control", true, false):
		var control:= child as Control
		if _is_freed_branch(control, root):
			continue
		if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE and not (control is Label) and not (control is Container):
			if control is BaseButton and (control as BaseButton).disabled:
				continue
			control.grab_focus()
			return

func _is_freed_branch(node: Node, root: Node) -> bool:
	while node != null and node != root:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false

func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel") and _back_action.is_valid():
		get_viewport().set_input_as_handled()
		_back_action.call()

func _add_button(caption: String, action: Callable, min_height: int = 54) -> Button:
	return _add_button_to(_body, caption, action, min_height)

func _add_button_to(parent: Control, caption: String, action: Callable, min_height: int = 54) -> Button:
	var button:= Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, min_height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	STORE.style(button, caption.begins_with("GÖREVE BAŞLA") or caption.begins_with("CEPHANELİK"))
	parent.add_child(button)
	return button

func _add_page_title(value: String) -> void :
	var label:= _label(value, 30, "#f0e8e3")
	FONTS.make_title(label, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(label)

func _show_home() -> void :
	_chapter = YEARS.open_until()
	if NetworkManager.game_mode == "coop":
		NetworkManager.close_session(false)
	_clear_page()
	_panel_wrap.visible = false
	_dim.color = Color(0, 0, 0, 0)
	_home.visible = true
	_version.visible = true
	_home.call("refresh")
	_home.call("set_side", _selected_side, _chapter)


func _on_home_action(id: String) -> void :
	match id:
		"start":
			_show_briefing("solo", _show_home)
		"story":
			_show_chapters("story")
		"attack":
			_set_side("attack")
			_show_briefing("solo", _show_home)
		"defense":
			_set_side("defense")
			_show_briefing("solo", _show_home)
		"coop":
			_show_coop()
		"profile":
			_show_profile()
		"credits", "diamonds", "market":
			_show_market()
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

func _set_side(value: String) -> void :
	_selected_side = value
	_settings.set_value("player", "side", value)
	_settings.save("user://settings.cfg")
	var manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(manager) and not manager.set_player_side(value):
		_selected_side = "defense"
		_settings.set_value("player", "side", _selected_side)
		_settings.save("user://settings.cfg")

func _start_solo() -> void :
	_show_chapters("solo")

func _start_story() -> void :
	_show_chapters("story")


## Bölüm seçimi: her kart bir yılın 20 Temmuz gecesi (year_screen.gd).
func _show_chapters(mode: String) -> void :
	_clear_page()
	_panel_wrap.visible = false
	_dim.color = Color(0, 0, 0, 0)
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
	_show_briefing(mode,_show_chapters.bind(mode))

func _show_briefing(mode: String, back: Callable = Callable()) -> void :
	if not back.is_valid():
		back = _show_home
	_clear_page()
	_use_panel("street", 0.32)
	_scroll.custom_minimum_size.y = minf(452, get_viewport_rect().size.y - 100)
	_body.add_theme_constant_override("separation", 12)
	var defense:= _selected_side == "defense"
	var plan := YEARS.plan(_chapter)
	var accent := "#4aa8ff" if defense else "#ff4a42"
	var title:= _label("%s   •   %s" % [plan.date, plan.name], 30, "#f3ebe4")
	FONTS.make_title(title, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(title)
	var kicker := _label("%d. BÖLÜM   •   %s   •   %s" % [_chapter, YEARS.map_name(_chapter), "SAVUNMA" if defense else "TAARRUZ"], 20, accent)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(kicker)
	_body.add_child(_label(str(plan.news), 19, "#eee8e0"))
	for i in range(3):
		var row:= HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_body.add_child(row)
		var number:= _label("0%d" % (i + 1), 18, "#83caff" if defense else "#ff9587")
		number.custom_minimum_size.x = 28
		row.add_child(number)
		var goal:= _label(_goals(plan, defense)[i], 19, "#e1ebf4")
		goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(goal)
	_body.add_child(_label(_enemy_line(plan), 17, "#f5b04a"))
	_add_button("GÖREVE BAŞLA", func(): _start_map(mode), 78)
	var other:= "attack" if defense else "defense"
	var actions:= HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_body.add_child(actions)
	_add_button_to(actions, "‹   GERİ", back, 56)
	var swap:= _add_button_to(actions, "SAVUNMAYA GEÇ" if not defense else "TAARRUZA GEÇ", func(): _switch_side_brief(other, mode, back), 56)
	swap.size_flags_stretch_ratio = 2.0
	_back_action = back

func _goals(plan: Dictionary, defense: bool) -> Array[String]:
	var waves: int = plan.waves.size()
	var hold := roundi(float(plan.hold))
	if plan.harbor:
		return ["Üç ikmal sandığını bul", "%d panoya güç ver, gelen %d saldırıyı durdur" % [waves, waves], "Feribot kalkana kadar iskeleyi %d saniye tut" % hold]
	var jobs := ""
	if "generator" in plan.tasks.values():
		jobs += "Jeneratörü çalıştır, "
	if "wounded" in plan.tasks.values():
		jobs += "yaralı nöbetçiyi kaldır, " if jobs != "" else "Yaralı nöbetçiyi kaldır, "
	var fight := "%d dalgayı püskürt" % waves if defense else "%d dalgalık karşı saldırıyı kır" % waves
	return ["Karakolun üç ikmal sandığını topla" if defense else "Kapıdan gir, üç ikmal sandığını ele geçir",
		jobs + fight,
		"Komuta noktasını %d saniye, şafağa kadar tut" % hold]

## Bu gece karşına kimler çıkacak.
func _enemy_line(plan: Dictionary) -> String:
	var who: Array[String] = ["sopalı", "tabancalı"]
	for row in [["shields", "kalkanlı"], ["throwers", "molotofçu"], ["snipers", "keskin nişancı"]]:
		if plan[row[0]].max() > 0:
			who.append(row[1])
	var leader := "2 lider" if plan.bosses > 1 else "1 lider"
	return "GELENLER:  %s  ve  %s" % [", ".join(who), leader]

func _switch_side_brief(side: String, mode: String, back: Callable) -> void :
	_set_side(side)
	_show_briefing(mode, back)

func _start_map(mode: String) -> void :

	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(manager):
		manager.close_session(false)
		manager.chapter = _chapter
		manager.game_mode = mode
		manager.player_side = _selected_side
	var error:= get_tree().change_scene_to_file(GAME_SCENE)
	if error != OK:
		_notice.text = "Oyun alanı açılamadı. Hata kodu: %d" % error

func _show_coop() -> void :
	_clear_page()
	_add_page_title("EKİP LOBİSİ")
	_body.add_child(_label("YEREL AĞ: 2–4 telefon aynı Wi-Fi'de. Biri oda kurar, diğerleri IP adresiyle katılır.", 17, "#d4c9c4"))
	_body.add_child(_label("Haritayı ve tarafı oda sahibi seçer. Ekip arkadaşlarınla aynı sürümü kullan.", 16, "#f5c04a"))
	_chapter = 1
	var select := _add_button(_lobby_caption(), Callable(_toggle_lobby_chapter), 48)
	select.name = "MapPicker"
	_add_button("ODA OLUŞTUR", _host_game, 58)
	_join_address = LineEdit.new()
	_join_address.placeholder_text = "Oda sahibinin IP adresi (örn. 192.168.1.10)"
	_join_address.custom_minimum_size.y = 48
	_body.add_child(_join_address)
	_add_button("ODAYA KATIL", _join_game, 54)
	_lobby_status = _label("Henüz bir lobiye bağlanmadın.", 17, "#d4c4bd")
	_body.add_child(_lobby_status)
	_add_button("GÖREVE BAŞLA   /   ODA SAHİBİ", _start_coop, 58)
	_add_button("LOBİDEN AYRIL", _leave_lobby, 46)
	_add_button("←  ANA MENÜ", _show_home, 46)
	_back_action = _show_home
	var manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(manager):
		if not manager.lobby_status_changed.is_connected(_on_lobby_status_changed):
			manager.lobby_status_changed.connect(_on_lobby_status_changed)
		_lobby_status.text = manager.status_text

func _toggle_lobby_chapter() -> void:
	# İki harita ekipte hep açıktı, öyle kalır; sonraki yıllar kazanıldıkça eklenir.
	_chapter = _chapter % maxi(2, YEARS.open_until()) + 1
	_body.get_node("MapPicker").text = _lobby_caption()

func _lobby_caption() -> String:
	return "GECE    /    %s   •   %s    ›" % [YEARS.date_of(_chapter), YEARS.map_name(_chapter)]

func _host_game() -> void :
	var manager:= get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(manager):
		_notice.text = "Ağ yöneticisi yüklenemedi."
		return
	var result: int = manager.host_game(PORT, 3)
	if result == OK:
		_lobby_status.text = manager.status_text
	else:
		_lobby_status.text = "Oda açılamadı. Hata kodu: %d" % result

func _join_game() -> void :
	var manager:= get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(manager):
		_notice.text = "Ağ yöneticisi yüklenemedi."
		return
	var address:= _join_address.text.strip_edges()
	if address.is_empty():
		_lobby_status.text = "Katılmak için oda sahibinin IP adresini yaz."
		return
	var result: int = manager.join_game(address, PORT)
	if result == OK:
		_lobby_status.text = manager.status_text
	else:
		_lobby_status.text = "Bağlantı başlatılamadı. Hata kodu: %d" % result

func _on_lobby_status_changed(message: String) -> void :
	if is_instance_valid(_lobby_status):
		_lobby_status.text = message
		var picker := _body.get_node_or_null("MapPicker") as Button
		if picker:
			picker.disabled = not NetworkManager.is_host and NetworkManager.game_mode == "coop"

func _leave_lobby() -> void :
	var manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(manager):
		manager.close_session()
		_lobby_status.text = manager.status_text

func _start_coop() -> void :
	var manager:= get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(manager) or not manager.is_host:
		_lobby_status.text = "Oyunu yalnızca oda sahibi başlatabilir."
		return
	manager.start_match(_chapter, _selected_side)

func _show_characters() -> void :
	_clear_page()
	_use_art("characters", true)
	_art.hotspot(Rect2(20, 8, 42, 34), "GERİ", _show_home)
	for entry in CHARACTERS:
		var id: String = entry["id"]
		var slot: Rect2 = entry["slot"]
		var frame:= Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box:= StyleBoxFlat.new()
		box.draw_center = false
		var chosen:= id == _selected_character
		box.border_color = Color("#ff3b30") if chosen else Color(0.7, 0.72, 0.75, 0.0)
		box.set_border_width_all(3 if chosen else 0)
		box.set_corner_radius_all(6)
		box.shadow_color = Color(1.0, 0.15, 0.1, 0.55) if chosen else Color(0, 0, 0, 0)
		box.shadow_size = 8 if chosen else 0
		frame.add_theme_stylebox_override("panel", box)
		_art.place(frame, slot.grow(1.0))
		if chosen:
			var check:= _label("✓", 14, "#ffffff")
			check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			check.autowrap_mode = TextServer.AUTOWRAP_OFF
			var dot:= StyleBoxFlat.new()
			dot.bg_color = Color("#e0241c")
			dot.set_corner_radius_all(4)
			check.add_theme_stylebox_override("normal", dot)
			_art.place(check, Rect2(slot.end.x - 22, slot.end.y - 20, 18, 16))
		_art.hotspot(slot, str(entry["name"]), func(): _select_character(id))
	for locked in LOCKED_SLOTS:
		_art.hotspot(locked, "KİLİTLİ", func(): _notice.text = "Bu karakter sonraki bölümlerde açılacak.")
	_build_character_preview()
	_build_equipment_panel()
	_art.hotspot(Rect2(635, 300, 277, 45), "SEÇ & DEVAM ET", _show_home)
	_back_action = _show_home

	call_deferred("_focus_selected_character")

func _focus_selected_character() -> void :
	for child in _art.get_children():
		if child is Button and (child as Button).text == _character_title(_selected_character):
			(child as Button).grab_focus()
			return


func _build_character_preview() -> void :
	var holder:= SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport:= SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	holder.add_child(viewport)
	var env:= WorldEnvironment.new()
	var environment:= Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.45, 0.55)
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	viewport.add_child(env)
	var key:= DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 30, 0)
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.86, 0.7)
	viewport.add_child(key)
	var rim:= DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 200, 0)
	rim.light_energy = 1.4
	rim.light_color = Color(0.5, 0.65, 1.0)
	viewport.add_child(rim)
	var camera:= Camera3D.new()
	camera.fov = 30.0
	camera.position = Vector3(0, 1.0, 4.6)
	camera.rotation_degrees = Vector3(-3, 0, 0)
	viewport.add_child(camera)
	var entry:= _character_entry(_selected_character)
	var model:= Node3D.new()
	model.set_script(HUMAN_MODEL)
	model.set("model", entry["model"])
	model.set("weapon", "shotgun")
	model.rotation.y = PI - 0.35
	viewport.add_child(model)
	_preview_model = model
	_art.place(holder, Rect2(350, 6, 180, 372))
	var name_label:= _label(str(entry["name"]), 30, "#f3ede6")
	FONTS.make_title(name_label, 30)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.place(name_label, Rect2(350, 356, 180, 30))


func _build_equipment_panel() -> void :
	var cover:= Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box:= StyleBoxFlat.new()
	box.bg_color = Color(0.045, 0.047, 0.055, 1.0)
	box.set_corner_radius_all(4)
	cover.add_theme_stylebox_override("panel", box)
	_art.place(cover, Rect2(646, 62, 258, 222))
	var tiles:= [
		["bat", "Çivili sopa", "", Rect2(650, 66, 124, 60)],
		["shotgun", "Pompalı", "2/20", Rect2(778, 66, 122, 60)],
		["medkit", "İlk yardım", "x1", Rect2(650, 130, 81, 58)],
		["molotov", "Molotof", "x2", Rect2(735, 130, 81, 58)],
		["flashlight", "Fener", "", Rect2(820, 130, 80, 58)],
	]
	for t in tiles:
		var tile:= Control.new()
		tile.set_script(ITEM_TILE)
		tile.set("icon", t[0])
		tile.set("caption", t[1])
		tile.set("count", t[2])
		_art.place(tile, t[3])
	var stats:= [["Can", 100, Color("#4fbf5a")], ["Dayanıklılık", 100, Color("#3aa8e0")], ["Hız", 100, Color("#3aa8e0")]]
	for i in range(stats.size()):
		var row:= _label("%s" % stats[i][0], 18, "#f0ece6")
		row.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.place(row, Rect2(656, 196 + i * 29, 150, 16))
		var value:= _label(str(stats[i][1]), 18, "#f0ece6")
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.place(value, Rect2(840, 196 + i * 29, 58, 16))
		var bar:= ColorRect.new()
		bar.color = stats[i][2]
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.place(bar, Rect2(656, 214 + i * 29, 240.0 * float(stats[i][1]) / 100.0, 3))

func _select_character(value: String) -> void :
	_selected_character = value
	_settings.set_value("player", "character", value)
	_settings.save("user://settings.cfg")
	_show_characters()

func _character_entry(value: String) -> Dictionary:
	for entry in CHARACTERS:
		if entry["id"] == value:
			return entry
	return CHARACTERS[0]

func _character_title(value: String) -> String:
	return str(_character_entry(value)["name"])

func _show_settings() -> void :
	_clear_page()
	_add_page_title("AYARLAR")
	_body.add_child(_label("SES", 15, "#e6d8cf"))
	var volume:= HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = float(_settings.get_value("audio", "master", 0.8))
	volume.value_changed.connect(_set_master_volume)
	_body.add_child(volume)
	_body.add_child(_label("DOKUNMATİK HASSASİYET", 15, "#e6d8cf"))
	var sensitivity:= HSlider.new()
	sensitivity.min_value = 0.5
	sensitivity.max_value = 2.0
	sensitivity.step = 0.05
	sensitivity.value = float(_settings.get_value("controls", "touch_sensitivity", 1.0))
	sensitivity.value_changed.connect(_set_touch_sensitivity)
	_body.add_child(sensitivity)
	_body.add_child(_label("Grafik profili: Mobil uyumlu GL Compatibility (Godot proje ayarı).", 16, "#c4b9b4"))
	_add_page_title("UYGULAMA")
	_add_button("KAYITLI OYUNA DEVAM ET", _continue_game, 54)
	_add_button("GITHUB  •  TEST SÜRÜMLERİ", func(): OS.shell_open(TEST_RELEASES), 60)
	# Yalnız test sürümünde: sahip ileri yılları kazanmadan da deneyebilsin.
	if VERSION_NAME.ends_with("-test"):
		_add_button("TEST   •   BÜTÜN YILLARI AÇ", _open_all_years, 54)
	_add_page_title("EMEĞİ GEÇENLER")
	_body.add_child(_label("Yazı tipleri: Anton ve Barlow Condensed (SIL Open Font License).\nMenü görselleri oyun sahibinin tasarımından.\nİnsanlar: Microsoft Rocketbox (MIT), DanlyVostok ve SpatialNeglect (CC BY 4.0). Hareketler: Mesh2Motion (CC0).\nSilahlar: r4m, wburton, Stein Games, Vintar (CC BY 4.0) ve Microsoft Rocketbox (MIT). Sesler: Freesound ve Kenney (CC0).\nAraçlar: Comrade1280 (CC BY 4.0). Çevre binaları: Daniel Zhabotinsky (CC BY 4.0).\nKaplama ve eşyalar: Poly Haven ve ambientCG (CC0). Modeller oyun için uyarlandı.\nCC BY 4.0: creativecommons.org/licenses/by/4.0", 15, "#c4b9b4"))
	_add_button("OYUNDAN ÇIK", _exit_game, 50)
	_add_button("←  ANA MENÜ", _show_home, 64)
	_back_action = _show_home

func _open_all_years() -> void :
	YEARS.open_all()
	_show_chapters("story")

func _set_master_volume(value: float) -> void :
	var bus:= AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.0001)))
	_settings.set_value("audio", "master", value)
	_settings.save("user://settings.cfg")

func _set_touch_sensitivity(value: float) -> void :
	_settings.set_value("controls", "touch_sensitivity", value)
	_settings.save("user://settings.cfg")
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input) and mobile_input.has_method("set_touch_sensitivity"):
		mobile_input.set_touch_sensitivity(0.005 * value)

func _show_leaderboard() -> void :
	_clear_page()
	_add_page_title("LİDERLİK TABLOSU")
	var records:= ConfigFile.new()
	records.load("user://records.cfg")
	_body.add_child(_label("BU TELEFONDAKİ REKORUN", 19, "#f5c04a"))
	for chapter in range(1, YEARS.open_until(records) + 1):
		_body.add_child(_label("%s  •  %s     %d    %s" % [YEARS.date_of(chapter), YEARS.plan(chapter).name, YEARS.best_of(chapter, records), "✓" if YEARS.is_done(chapter, records) else ""], 20, "#f0ece6"))
	var p:= _profile()
	if p != null:
		_body.add_child(_label("%s  •  Seviye %d  •  %d düşman  •  %d zafer" % [p.player_name, p.level, p.stat("kills"), p.stat("wins")], 18, "#e6ded6"))
	_body.add_child(_label("Çevrimiçi sıralama için sunucu henüz bağlanmadı; bağlandığında diğer oyuncuların skorları da burada görünecek.", 16, "#c4b9b4"))
	_add_button("←  ANA MENÜ", _show_home, 46)
	_back_action = _show_home

func _continue_game() -> void:
	if not SaveManager.resume():
		_notice.text = "Geçerli bir tek oyunculu kayıt bulunamadı."

func _exit_game() -> void :
	get_tree().quit()




func _profile() -> Node:
	return get_node_or_null("/root/PlayerProfile")

func _money_line() -> Label:
	var p:= _profile()
	var text:= "KREDİ  %s     •     ELMAS  %s" % [p.format_number(p.credits), p.format_number(p.diamonds)] if p != null else ""
	var label:= _label(text, 19, "#f5c04a")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(label)
	return label


func _row(text: String, caption: String, action: Callable, enabled:= true) -> Button:
	var row:= HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label:= _label(text, 17, "#ece6df")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button:= Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(170, 50)
	button.disabled = not enabled
	button.pressed.connect(action)
	STORE.style(button)
	row.add_child(button)
	_body.add_child(row)
	return button

func _home_button() -> void :
	_add_button("‹  ANA MENÜ", _show_home, 46)
	_back_action = _show_home

func _show_profile() -> void :
	_clear_page()
	var p:= _profile()
	_add_page_title("PROFİL")
	_body.add_child(_label("Oyuncu adı", 16, "#c4b9b4"))
	_name_edit = LineEdit.new()
	_name_edit.text = p.player_name
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size.y = 48
	_body.add_child(_name_edit)
	_add_button("ADI KAYDET", func(): _save_name(), 50)
	_body.add_child(_label("Seviye %d   •   %d / %d XP" % [p.level, p.xp, p.xp_to_next()], 19, "#f5c04a"))
	_money_line()
	_body.add_child(_label("Toplam: %d düşman  •  %d sandık  •  %d dalga  •  %d görev  •  %d zafer" % [p.stat("kills"), p.stat("crates"), p.stat("waves"), p.stat("games"), p.stat("wins")], 17, "#e6ded6"))
	_home_button()

func _save_name() -> void :
	_profile().rename(_name_edit.text)
	_notice.text = "Ad kaydedildi."

func _upgrade_rows(page: String) -> void :
	var p:= _profile()
	for id in p.UPGRADES:
		var info: Dictionary = p.UPGRADES[id]
		if page != "" and info["page"] != page:
			continue
		var lvl: int = p.upgrade_level(id)
		var cost: int = p.upgrade_cost(id)
		var text:= "%s  (seviye %d/%d)\n%s" % [info["name"], lvl, int(info["max"]), info["desc"]]
		var caption:= "EN ÜST" if cost < 0 else "AL  %s" % p.format_number(cost)
		_row(text, caption, func(): _buy(id, page), cost >= 0)

func _buy(id: String, page: String) -> void :
	var message: String = _profile().buy_upgrade(id)
	match page:
		"weapons":
			_show_weapons()
		"equipment":
			_show_equipment()
		_:
			_show_market()
	_notice.text = message

func _show_market() -> void :
	_clear_page()
	_add_page_title("MARKET")
	_money_line()
	_body.add_child(_label("Her şey oyunda kazanılan kredilerle alınır; gerçek para yok. Alınanlar bir sonraki görevde etkili olur.", 15, "#c4b9b4"))
	_add_button("CEPHANELİK   /   SİLAH VE KIYAFET AL", _show_store)
	_upgrade_rows("")
	_row("Elmas takası\n100 elmas = 2.000 kredi", "ÇEVİR", func(): _exchange(), true)
	_home_button()

func _exchange() -> void :
	var message: String = _profile().exchange_diamonds()
	_show_market()
	_notice.text = message

func _show_weapons() -> void :
	_clear_page()
	_add_page_title("SİLAHLAR")
	_money_line()
	var p:= _profile()
	_body.add_child(_label("ÇİVİLİ SOPA  •  yakın dövüş  •  hasar %d" % roundi(30.0 * (1.0 + 0.15 * p.upgrade_level("bat"))), 18, "#ece6df"))
	_body.add_child(_label("POMPALI TÜFEK  •  4 fişeklik şarjör  •  yedek %d" % (24 + 8 * p.upgrade_level("ammo")), 18, "#ece6df"))
	_add_button("CEPHANELİK   /   SİLAHLAR", _show_store)
	_upgrade_rows("weapons")
	_home_button()

func _show_equipment() -> void :
	_clear_page()
	_add_page_title("EKİPMAN")
	_money_line()
	var p:= _profile()
	_body.add_child(_label("GÖREVE BAŞLARKEN:  can %d  •  ilk yardım %d  •  molotof %d  •  el feneri" % [100 + 20 * p.upgrade_level("armor"), 1 + p.upgrade_level("medkit"), 3 + p.upgrade_level("molotov")], 18, "#f5c04a"))
	_add_button("CEPHANELİK   /   KIYAFETLER", _show_store)
	_upgrade_rows("equipment")
	_body.add_child(_label("Sahada: sandıklardan fişek, ilk yardım, molotof, tahta, hurda metal, dikenli tel, kumaş ve alkol çıkar. Çantadan molotof, ilk yardım ve tuzak üretebilirsin.", 15, "#c4b9b4"))
	_home_button()

func _show_garage() -> void :
	_clear_page()
	_add_page_title("GARAJ")
	_body.add_child(_label("Arınma gecelerinde araç kullanılmıyor. Karakoldaki askerî kamyonlar sahnenin parçası.", 18, "#ece6df"))
	_body.add_child(_label("Sürülebilir araçlar sonraki bölümlerle gelecek; geldiğinde burada seçilip geliştirilecek.", 16, "#c4b9b4"))
	_home_button()

func _show_messages() -> void :
	_clear_page()
	_add_page_title("MESAJLAR")
	var p:= _profile()
	if p.messages.is_empty():
		_body.add_child(_label("Mesaj yok.", 18, "#c4b9b4"))
	for m in p.messages:
		var head:= _label(("●  " if not bool(m.get("read", false)) else "") + str(m.get("title", "")) + "   " + str(m.get("date", "")), 18, "#f5c04a")
		_body.add_child(head)
		_body.add_child(_label(str(m.get("body", "")), 16, "#e6ded6"))
	p.mark_all_read()
	_home_button()

func _show_missions() -> void :
	_clear_page()
	_add_page_title("GÜNLÜK GÖREVLER")
	var p:= _profile()
	_body.add_child(_label("Her gün yenilenir. İlerleme bitirdiğin görevlerden sayılır.", 15, "#c4b9b4"))
	for m in p.DAILY:
		var id: String = m["id"]
		var value: int = mini(p.daily_value(id), int(m["goal"]))
		var claimed: bool = p.daily_claimed.has(id)
		var done:= value >= int(m["goal"])
		var text:= "%s   (%d/%d)\nÖdül: %s kredi + %d XP" % [m["text"], value, int(m["goal"]), p.format_number(int(m["credits"])), int(m["xp"])]
		_row(text, "ALINDI" if claimed else ("AL" if done else "DEVAM"), func(): _claim_mission(id), done and not claimed)
	_home_button()

func _claim_mission(id: String) -> void :
	var message: String = _profile().claim_daily(id)
	_show_missions()
	_notice.text = message

func _show_achievements() -> void :
	_clear_page()
	_add_page_title("BAŞARIMLAR")
	var p:= _profile()
	for a in p.ACHIEVEMENTS:
		var id: String = a["id"]
		var done: bool = p.achievement_done(a)
		var claimed: bool = p.achievements_claimed.has(id)
		var text:= "%s%s\n%s  •  %d elmas" % ["✓ " if done else "", a["text"], a["desc"], int(a["diamonds"])]
		_row(text, "ALINDI" if claimed else ("AL" if done else "KİLİTLİ"), func(): _claim_achievement(id), done and not claimed)
	_home_button()

func _claim_achievement(id: String) -> void :
	var message: String = _profile().claim_achievement(id)
	_show_achievements()
	_notice.text = message

func _show_event() -> void :
	_clear_page()
	_add_page_title("ETKİNLİK: KARAKOL HAFTASI")
	_body.add_child(_label("Karakol gecesini iki taraftan da bitir: SAVUNMA ile karakolu şafağa kadar tut, TAARRUZ ile kontrol noktasını al.", 18, "#ece6df"))
	var p:= _profile()
	_body.add_child(_label("SAVUNMA zaferi: %s\nTAARRUZ zaferi: %s" % ["✓" if p.stat("win_defense") > 0 else "henüz yok", "✓" if p.stat("win_attack") > 0 else "henüz yok"], 18, "#f5c04a"))
	_body.add_child(_label("Ödül: \"İki Cephe\" başarımı ile 80 elmas (Başarımlar sayfasından alınır).", 16, "#c4b9b4"))
	_home_button()

func _show_rewards() -> void :
	_clear_page()
	_add_page_title("GÜNLÜK ÖDÜL")
	var p:= _profile()
	var next: int = p.next_reward_index()
	var line:= ""
	for i in p.DAILY_REWARD.size():
		line += "Gün %d: %s%s\n" % [i + 1, p.format_number(int(p.DAILY_REWARD[i])), " + 25 elmas" if i == p.DAILY_REWARD.size() - 1 else ""]
	_body.add_child(_label(line.strip_edges(), 17, "#e6ded6"))
	var available: bool = p.reward_available()
	_body.add_child(_label(("Bugün: Gün %d ödülü hazır." % (next + 1)) if available else "Bugünün ödülü alındı. Seri bozulmasın diye yarın tekrar gel.", 18, "#f5c04a"))
	var b:= _add_button("ÖDÜLÜ AL", func(): _claim_reward(), 56)
	b.disabled = not available
	_home_button()

func _claim_reward() -> void :
	var message: String = _profile().claim_reward()
	_show_rewards()
	_notice.text = message

const STORE:= preload("res://scripts/field_store.gd")

func _show_store() -> void :
	_clear_page()
	var shop:= STORE.new()
	shop.closed.connect(_show_market)
	_body.add_child(shop)
	_back_action = _show_market
