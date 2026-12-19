extends Control

const GAME_SCENE := "res://scenes/Main3D.tscn"
const BUILDER = preload("res://scripts/ui_asset_builder.gd")
const ART_SCREEN := preload("res://scripts/art_screen.gd")
const ITEM_TILE := preload("res://scripts/item_tile.gd")
const HUMAN_MODEL := preload("res://scripts/human_model.gd")
const ART := {
    "home": ["res://assets/ui/menu/home.jpg", Vector2(934, 438)],
    "sides": ["res://assets/ui/menu/sides.jpg", Vector2(934, 398)],
    "characters": ["res://assets/ui/menu/characters.jpg", Vector2(928, 398)],
}
## Karakter seçimindeki dört açık yuva (görseldeki portreler) ve oyundaki 3B modelleri.
const CHARACTERS := [
    {"id": "leader", "name": "LİDER", "model": "survivor", "slot": Rect2(51, 62, 92, 63)},
    {"id": "sentinel", "name": "NÖBETÇİ", "model": "defender_f", "slot": Rect2(157, 62, 92, 63)},
    {"id": "vanguard", "name": "ÖNCÜ", "model": "swat", "slot": Rect2(51, 133, 92, 63)},
    {"id": "scout", "name": "İZCİ", "model": "raider_punk_f", "slot": Rect2(157, 133, 92, 63)},
]
const LOCKED_SLOTS := [Rect2(51, 205, 92, 63), Rect2(157, 205, 92, 63)]
const VERSION_NAME := "1.9.5"
const FONTS := preload("res://scripts/ui_fonts.gd")
const PORT := 2456
const UPDATE_RELEASE_API := "https://api.github.com/repos/FatihKoc81/RESET-NIGHT/releases/tags/godot-android-latest"
const CURRENT_VERSION_CODE := 33
const UPDATE_FILE := "user://reset-night-update.apk"

var _body: VBoxContainer
var _notice: Label
var _join_address: LineEdit
var _lobby_status: Label
var _selected_character := "leader"
var _selected_side := "defense"
var _update_request: HTTPRequest
var _download_request: HTTPRequest
var _update_button: Button
var _update_asset_url := ""
var _settings := ConfigFile.new()
var _back_action := Callable()
var _scroll: ScrollContainer
var _art: Control
var _panel_wrap: CenterContainer
var _panel: PanelContainer
var _version: Label
var _preview_model: Node3D

func _ready() -> void:
    # The whole app opens and stays in landscape, including the main menu.
    DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
    theme = BUILDER.new().setup_theme()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    get_tree().paused = false
    _settings.load("user://settings.cfg")
    _selected_character = str(_settings.get_value("player", "character", "leader"))
    _selected_side = str(_settings.get_value("player", "side", "defense"))
    _build_shell()
    _update_request = HTTPRequest.new()
    _update_request.timeout = 30.0
    _update_request.request_completed.connect(_on_update_check_completed)
    add_child(_update_request)
    _download_request = HTTPRequest.new()
    _download_request.timeout = 180.0
    _download_request.download_file = UPDATE_FILE
    _download_request.request_completed.connect(_on_update_download_completed)
    add_child(_download_request)
    _show_home()
    get_viewport().size_changed.connect(_layout_menu)
    _layout_menu()

func _build_shell() -> void:
    # Arka plan: sahibin gönderdiği menü görselleri (ana menü, taraf seçimi, karakter seçimi).
    # Görseldeki düğmelerin üstüne gerçek, odaklanabilir düğmeler yerleştirilir.
    _art = Control.new()
    _art.set_script(ART_SCREEN)
    _art.name = "MenuArt"
    add_child(_art)

    # Ayarlar, modlar, ekip lobisi gibi sayfalar karartılmış görselin ortasında bir panelde açılır.
    _panel_wrap = CenterContainer.new()
    _panel_wrap.name = "PanelPage"
    _panel_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _panel_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_panel_wrap)
    _panel = PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.035, 0.045, 0.92)
    style.border_color = Color(0.82, 0.16, 0.16, 0.85)
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 16
    style.content_margin_bottom = 16
    _panel.add_theme_stylebox_override("panel", style)
    _panel_wrap.add_child(_panel)

    var scroll := ScrollContainer.new()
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

    # Bildirimler ekranın altında, her sayfada görünür.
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

    _version = _label("v" + VERSION_NAME, 14, "#d9d4cf")
    _version.autowrap_mode = TextServer.AUTOWRAP_OFF
    _version.position = Vector2(14, 8)
    _version.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_version)

func _layout_menu() -> void:
    var view := get_viewport_rect().size
    if view.x <= 0.0 or view.y <= 0.0:
        return
    var panel_w := clampf(view.x * 0.5, 420.0, 680.0)
    if is_instance_valid(_scroll):
        _scroll.custom_minimum_size = Vector2(panel_w, minf(view.y * 0.82, 620.0))

## Görseli tam ekran (düğmeler görselin üstünde) gösterir.
func _use_art(key: String, show_all := false) -> void:
    var entry: Array = ART[key]
    _art.setup(load(entry[0]) as Texture2D, entry[1], show_all)
    _panel_wrap.visible = false
    _version.visible = key == "home"

## Karartılmış görselin üstünde panel sayfası.
func _use_panel(key: String, dim := 0.78) -> void:
    var entry: Array = ART[key]
    _art.setup(load(entry[0]) as Texture2D, entry[1], false)
    _art.dim = dim
    _panel_wrap.visible = true
    _version.visible = false

func _label(value: String, font_size: int, color: String) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(color))
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return label

func _clear_page() -> void:
    for child in _body.get_children():
        child.queue_free()
    _art.clear()
    _preview_model = null
    _notice.text = ""
    _back_action = Callable()
    _use_panel("home")
    # Kol / klavye: her sayfada ilk düğme odak alır, B (ui_cancel) bir geri gider.
    call_deferred("_focus_first")

func _focus_first() -> void:
    var root: Control = _body if _panel_wrap.visible else _art
    for child in root.find_children("*", "Control", true, false):
        var control := child as Control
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

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") and _back_action.is_valid():
        get_viewport().set_input_as_handled()
        _back_action.call()

func _add_button(caption: String, action: Callable, min_height: int = 54) -> Button:
    return _add_button_to(_body, caption, action, min_height)

func _add_button_to(parent: Control, caption: String, action: Callable, min_height: int = 54) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, min_height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.pressed.connect(action)
    parent.add_child(button)
    return button

func _add_page_title(value: String) -> void:
    var label := _label(value, 30, "#f0e8e3")
    FONTS.make_title(label, 30)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _body.add_child(label)

func _show_home() -> void:
    _clear_page()
    _use_art("home")
    # Bölgeler sahibin gönderdiği ana menü görselindeki düğmelerin yerleridir (934x438 ölçeğinde).
    _art.hotspot(Rect2(55, 150, 293, 38), "OYNA  /  TARAFINI SEÇ", _show_sides)
    _art.hotspot(Rect2(52, 195, 280, 37), "KARAKTER SEÇİMİ", _show_characters)
    _art.hotspot(Rect2(50, 238, 270, 37), "EŞYALAR  /  ENVANTER", _show_inventory)
    _art.hotspot(Rect2(46, 282, 259, 37), "AYARLAR", _show_settings)
    _art.hotspot(Rect2(42, 325, 253, 37), "LİDERLİK TABLOSU", _show_leaderboard)
    _art.hotspot(Rect2(35, 372, 245, 38), "ÇIKIŞ", _exit_game)
    _art.hotspot(Rect2(760, 10, 42, 42), "KAYITLI OYUNA DEVAM ET", _continue_game)
    _art.hotspot(Rect2(813, 10, 42, 42), "LİDERLİK TABLOSU", _show_leaderboard)
    _art.hotspot(Rect2(867, 10, 42, 42), "AYARLAR", _show_settings)
    var records := ConfigFile.new()
    records.load("user://records.cfg")
    if bool(records.get_value("records", "chapter1_done", false)):
        var badge := _label("BÖLÜM 1 ✓", 12, "#ffd9d2")
        badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        badge.autowrap_mode = TextServer.AUTOWRAP_OFF
        badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _art.place(badge, Rect2(270, 150, 64, 38))

func _check_for_updates() -> void:
    if not is_instance_valid(_update_request) or _update_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
        _notice.text = "Güncelleme kontrolü zaten sürüyor."
        return
    _update_button.disabled = true
    _update_button.text = "GÜNCELLEME KONTROL EDİLİYOR..."
    _notice.text = "Sunucu sürümü kontrol ediliyor."
    var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: RESET-NIGHT-Android"])
    var error := _update_request.request(UPDATE_RELEASE_API, headers)
    if error != OK:
        _finish_update_check("Güncelleme sunucusuna bağlanılamadı.")

func _on_update_check_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
        _finish_update_check("Güncelleme kontrolü başarısız. İnternet bağlantını kontrol et.")
        return
    var release = JSON.parse_string(body.get_string_from_utf8())
    if not release is Dictionary:
        _finish_update_check("Sunucudan geçerli sürüm bilgisi alınamadı.")
        return
    var version_text := str(release.get("body", ""))
    var version_regex := RegEx.new()
    version_regex.compile("Version\\s+([0-9.]+)\\s*\\(([0-9]+)\\)")
    var version_match := version_regex.search(version_text)
    if version_match == null:
        _finish_update_check("Sürüm bilgisi eksik; güvenlik için indirme başlatılmadı.")
        return
    var remote_code := int(version_match.get_string(2))
    if remote_code <= CURRENT_VERSION_CODE:
        _finish_update_check("Uygulama güncel. (Sürüm %s)" % version_match.get_string(1))
        return
    var assets: Array = release.get("assets", [])
    for asset in assets:
        if str(asset.get("name", "")) == "RESET-NIGHT-GODOT-Android.apk":
            _update_asset_url = str(asset.get("browser_download_url", ""))
            break
    if _update_asset_url.is_empty():
        _finish_update_check("Yeni sürüm bulundu ancak APK dosyası henüz yayınlanmamış.")
        return
    _update_button.text = "GÜNCELLEME İNDİRİLİYOR..."
    _notice.text = "Yeni sürüm %s bulundu. İndiriliyor..." % version_match.get_string(1)
    var error := _download_request.request(_update_asset_url)
    if error != OK:
        _finish_update_check("Güncelleme indirmesi başlatılamadı.")

func _on_update_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not FileAccess.file_exists(UPDATE_FILE):
        _finish_update_check("APK indirilemedi. Daha sonra tekrar deneyebilirsin.")
        return
    _notice.text = "İndirme tamamlandı. Android güvenlik kısıtlamaları nedeniyle APK'yı dosya yöneticisinden manuel kurman gerekebilir."
    _update_button.text = "YÜKLEME BAŞLATILIYOR..."
    # NOT: OS.shell_open(file://) Android 10+ üzerinde kısıtlıdır. 
    # Gerçek cihaz testi yapılmamıştır; sistem paket yükleyicisi için 'android.intent.action.VIEW' 
    # gereklidir. Godot 4.3'te bu, özel bir Android eklentisi (Plugin) gerektirir.
    # Güvenli sınır: Dosya yolunu kullanıcıya bildir.
    OS.shell_open(ProjectSettings.globalize_path(UPDATE_FILE).get_base_dir())
    _update_button.disabled = false
    _update_button.text = "GÜNCELLEMEYİ TEKRAR KONTROL ET"

func _finish_update_check(message: String) -> void:
    _notice.text = message
    if is_instance_valid(_update_button):
        _update_button.disabled = false
        _update_button.text = "GÜNCELLEMEYİ TEKRAR KONTROL ET"

func _show_sides() -> void:
    _clear_page()
    _use_art("sides")
    _art.hotspot(Rect2(165, 55, 290, 285), "SAVUNMA  •  Bölgeyi koru, üsleri savun", func(): _select_side("defense"))
    _art.hotspot(Rect2(480, 55, 298, 285), "TAARRUZ  •  Hedeflere ilerle, alanları ele geçir", func(): _select_side("attack"))
    _art.place(_back_button(_show_home), Rect2(12, 10, 120, 38))
    _back_action = _show_home

func _back_button(action: Callable) -> Button:
    var button := Button.new()
    button.text = "‹  GERİ"
    button.add_theme_font_size_override("font_size", 22)
    button.pressed.connect(action)
    return button

func _select_side(value: String) -> void:
    _selected_side = value
    _settings.set_value("player", "side", value)
    _settings.save("user://settings.cfg")
    var manager := get_node_or_null("/root/NetworkManager")
    if is_instance_valid(manager):
        manager.player_side = value
    _show_modes()

func _show_modes() -> void:
    _clear_page()
    _use_panel("sides", 0.6)
    var side_title := "SAVUNMA" if _selected_side == "defense" else "TAARRUZ"
    _add_page_title(side_title + "  •  OYUN MODU")
    _add_button("SOLO  •  BÖLÜM 1: İLK GECE\nSandıkları bul • 3 dalgayı püskürt • Şafağa kadar dayan", _start_solo, 76)
    _add_button("EKİP\n2–4 kişilik • Çevrimiçi / Yerel ağ", _show_coop, 76)
    _add_button("HİKÂYE & GÖREV\nBölüm 1: İlk Gece  •  Bölüm 2 yakında", _start_story, 76)
    _add_button("‹  TARAF SEÇİMİNE DÖN", _show_sides, 46)
    _back_action = _show_sides

func _start_solo() -> void:
    _start_map("solo")

func _start_story() -> void:
    _start_map("story")

func _start_map(mode: String) -> void:
    # Switch the whole game to immersive landscape before entering the 3D world.
    DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
    var manager := get_node_or_null("/root/NetworkManager")
    if is_instance_valid(manager):
        manager.game_mode = mode
        manager.player_side = _selected_side
        if mode != "coop":
            manager.close_session()
    var error := get_tree().change_scene_to_file(GAME_SCENE)
    if error != OK:
        _notice.text = "Oyun alanı açılamadı. Hata kodu: %d" % error

func _show_coop() -> void:
    _clear_page()
    _add_page_title("EKİP LOBİSİ")
    _body.add_child(_label("2–4 oyuncu • Aynı Wi-Fi / LAN veya yönlendirilebilir IP", 17, "#c4b9b4"))
    _add_button("ODA OLUŞTUR (HOST)", _host_game, 58)
    _join_address = LineEdit.new()
    _join_address.placeholder_text = "Oda sahibinin IP adresi (örn. 192.168.1.10)"
    _join_address.custom_minimum_size.y = 48
    _body.add_child(_join_address)
    _add_button("ODAYA KATIL", _join_game, 54)
    _lobby_status = _label("Henüz bir lobiye bağlanmadın.", 17, "#d4c4bd")
    _body.add_child(_lobby_status)
    _add_button("OYUNU BAŞLAT (HOST)", _start_coop, 58)
    _add_button("LOBİDEN AYRIL", _leave_lobby, 46)
    _add_button("←  MODLARA DÖN", _show_modes, 46)
    _back_action = _show_modes
    var manager := get_node_or_null("/root/NetworkManager")
    if is_instance_valid(manager):
        if not manager.lobby_status_changed.is_connected(_on_lobby_status_changed):
            manager.lobby_status_changed.connect(_on_lobby_status_changed)
        _lobby_status.text = manager.status_text

func _host_game() -> void:
    var manager := get_node_or_null("/root/NetworkManager")
    if not is_instance_valid(manager):
        _notice.text = "Ağ yöneticisi yüklenemedi."
        return
    var result: int = manager.host_game(PORT, 3)
    if result == OK:
        _lobby_status.text = manager.status_text
    else:
        _lobby_status.text = "Oda açılamadı. Hata kodu: %d" % result

func _join_game() -> void:
    var manager := get_node_or_null("/root/NetworkManager")
    if not is_instance_valid(manager):
        _notice.text = "Ağ yöneticisi yüklenemedi."
        return
    var address := _join_address.text.strip_edges()
    if address.is_empty():
        _lobby_status.text = "Katılmak için oda sahibinin IP adresini yaz."
        return
    var result: int = manager.join_game(address, PORT)
    if result == OK:
        _lobby_status.text = manager.status_text
    else:
        _lobby_status.text = "Bağlantı başlatılamadı. Hata kodu: %d" % result

func _on_lobby_status_changed(message: String) -> void:
    if is_instance_valid(_lobby_status):
        _lobby_status.text = message

func _leave_lobby() -> void:
    var manager := get_node_or_null("/root/NetworkManager")
    if is_instance_valid(manager):
        manager.close_session()
        _lobby_status.text = manager.status_text

func _start_coop() -> void:
    var manager := get_node_or_null("/root/NetworkManager")
    if not is_instance_valid(manager) or not manager.is_host:
        _lobby_status.text = "Oyunu yalnızca oda sahibi başlatabilir."
        return
    manager.game_mode = "coop"
    _start_map("coop")

func _show_characters() -> void:
    _clear_page()
    _use_art("characters", true)
    _art.hotspot(Rect2(20, 8, 42, 34), "GERİ", _show_home)
    for entry in CHARACTERS:
        var id: String = entry["id"]
        var slot: Rect2 = entry["slot"]
        var frame := Panel.new()
        frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var box := StyleBoxFlat.new()
        box.draw_center = false
        var chosen := id == _selected_character
        box.border_color = Color("#ff3b30") if chosen else Color(0.7, 0.72, 0.75, 0.0)
        box.set_border_width_all(3 if chosen else 0)
        box.set_corner_radius_all(6)
        box.shadow_color = Color(1.0, 0.15, 0.1, 0.55) if chosen else Color(0, 0, 0, 0)
        box.shadow_size = 8 if chosen else 0
        frame.add_theme_stylebox_override("panel", box)
        _art.place(frame, slot.grow(1.0))
        if chosen:
            var check := _label("✓", 14, "#ffffff")
            check.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
            check.autowrap_mode = TextServer.AUTOWRAP_OFF
            var dot := StyleBoxFlat.new()
            dot.bg_color = Color("#e0241c")
            dot.set_corner_radius_all(4)
            check.add_theme_stylebox_override("normal", dot)
            _art.place(check, Rect2(slot.end.x - 22, slot.end.y - 20, 18, 16))
        _art.hotspot(slot, str(entry["name"]), func(): _select_character(id))
    for locked in LOCKED_SLOTS:
        _art.hotspot(locked, "KİLİTLİ", func(): _notice.text = "Bu karakter sonraki bölümlerde açılacak.")
    _build_character_preview()
    _build_equipment_panel()
    _art.hotspot(Rect2(635, 300, 277, 45), "SEÇ & DEVAM ET", _show_sides)
    _back_action = _show_home
    # Kol ile ilk odak seçili karakterde olsun.
    call_deferred("_focus_selected_character")

func _focus_selected_character() -> void:
    for child in _art.get_children():
        if child is Button and (child as Button).text == _character_title(_selected_character):
            (child as Button).grab_focus()
            return

## Ortadaki karakter: seçilen 3B model, şeffaf arka planlı küçük bir sahnede.
func _build_character_preview() -> void:
    var holder := SubViewportContainer.new()
    holder.stretch = true
    holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var viewport := SubViewport.new()
    viewport.transparent_bg = true
    viewport.own_world_3d = true
    viewport.msaa_3d = Viewport.MSAA_2X
    holder.add_child(viewport)
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_CLEAR_COLOR
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.42, 0.45, 0.55)
    environment.ambient_light_energy = 0.9
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.environment = environment
    viewport.add_child(env)
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-28, 30, 0)
    key.light_energy = 1.1
    key.light_color = Color(1.0, 0.86, 0.7)
    viewport.add_child(key)
    var rim := DirectionalLight3D.new()
    rim.rotation_degrees = Vector3(-10, 200, 0)
    rim.light_energy = 1.4
    rim.light_color = Color(0.5, 0.65, 1.0)
    viewport.add_child(rim)
    var camera := Camera3D.new()
    camera.fov = 30.0
    camera.position = Vector3(0, 1.0, 4.6)
    camera.rotation_degrees = Vector3(-3, 0, 0)
    viewport.add_child(camera)
    var entry := _character_entry(_selected_character)
    var model := Node3D.new()
    model.set_script(HUMAN_MODEL)
    model.set("model", entry["model"])
    model.set("weapon", "shotgun")
    model.rotation.y = PI - 0.35
    viewport.add_child(model)
    _preview_model = model
    _art.place(holder, Rect2(350, 6, 180, 372))
    var name_label := _label(str(entry["name"]), 30, "#f3ede6")
    FONTS.make_title(name_label, 30)
    name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _art.place(name_label, Rect2(350, 356, 180, 30))

## Sağdaki EKİPMAN / YÜK kutusu: görseldeki örnek silahlar yerine oyundaki gerçek başlangıç ekipmanı.
func _build_equipment_panel() -> void:
    var cover := Panel.new()
    cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.045, 0.047, 0.055, 1.0)
    box.set_corner_radius_all(4)
    cover.add_theme_stylebox_override("panel", box)
    _art.place(cover, Rect2(646, 62, 258, 222))
    var tiles := [
        ["bat", "Çivili sopa", "", Rect2(650, 66, 124, 60)],
        ["shotgun", "Pompalı", "2/20", Rect2(778, 66, 122, 60)],
        ["medkit", "İlk yardım", "x1", Rect2(650, 130, 81, 58)],
        ["molotov", "Molotof", "x2", Rect2(735, 130, 81, 58)],
        ["flashlight", "Fener", "", Rect2(820, 130, 80, 58)],
    ]
    for t in tiles:
        var tile := Control.new()
        tile.set_script(ITEM_TILE)
        tile.set("icon", t[0])
        tile.set("caption", t[1])
        tile.set("count", t[2])
        _art.place(tile, t[3])
    var stats := [["Can", 100, Color("#4fbf5a")], ["Dayanıklılık", 100, Color("#3aa8e0")], ["Hız", 100, Color("#3aa8e0")]]
    for i in range(stats.size()):
        var row := _label("%s" % stats[i][0], 18, "#f0ece6")
        row.autowrap_mode = TextServer.AUTOWRAP_OFF
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _art.place(row, Rect2(656, 196 + i * 29, 150, 16))
        var value := _label(str(stats[i][1]), 18, "#f0ece6")
        value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        value.autowrap_mode = TextServer.AUTOWRAP_OFF
        value.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _art.place(value, Rect2(840, 196 + i * 29, 58, 16))
        var bar := ColorRect.new()
        bar.color = stats[i][2]
        bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _art.place(bar, Rect2(656, 214 + i * 29, 240.0 * float(stats[i][1]) / 100.0, 3))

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

func _character_title(value: String) -> String:
    return str(_character_entry(value)["name"])

## Eşyalar / envanter: oyuna hangi ekipmanla başlandığı ve sokakta neler bulunabileceği.
func _show_inventory() -> void:
    _clear_page()
    _add_page_title("EŞYALAR  /  ENVANTER")
    _body.add_child(_label("BAŞLANGIÇ EKİPMANI", 19, "#f5c04a"))
    _body.add_child(_label("• Çivili sopa: yakın dövüş, dayanıklılığı biterse yumrukla devam edersin.\n• Pompalı tüfek: 2 fişek şarjörde, 20 yedek.\n• İlk yardım kiti x1  •  Molotof x2  •  El feneri", 18, "#e6ded6"))
    _body.add_child(_label("SOKAKTA BULUNANLAR", 19, "#f5c04a"))
    _body.add_child(_label("Sandıklar ve düşenler: kartuş, ilk yardım, molotof, tahta, hurda metal, dikenli tel, kumaş, alkol.", 18, "#e6ded6"))
    _body.add_child(_label("ÜRETİM (oyun içinde çantadan)", 19, "#f5c04a"))
    _body.add_child(_label("• Molotof: kumaş + alkol\n• İlk yardım: 2 kumaş + alkol\n• Dikenli tel tuzağı: hurda metal + dikenli tel\n• Sopa takviyesi: 2 hurda metal + 2 dikenli tel", 18, "#e6ded6"))
    _add_button("‹  ANA MENÜ", _show_home, 48)
    _back_action = _show_home

func _show_settings() -> void:
    _clear_page()
    _add_page_title("AYARLAR")
    _body.add_child(_label("SES", 15, "#e6d8cf"))
    var volume := HSlider.new()
    volume.min_value = 0.0
    volume.max_value = 1.0
    volume.step = 0.05
    volume.value = float(_settings.get_value("audio", "master", 0.8))
    volume.value_changed.connect(_set_master_volume)
    _body.add_child(volume)
    _body.add_child(_label("DOKUNMATİK HASSASİYET", 15, "#e6d8cf"))
    var sensitivity := HSlider.new()
    sensitivity.min_value = 0.5
    sensitivity.max_value = 2.0
    sensitivity.step = 0.05
    sensitivity.value = float(_settings.get_value("controls", "touch_sensitivity", 1.0))
    sensitivity.value_changed.connect(_set_touch_sensitivity)
    _body.add_child(sensitivity)
    _body.add_child(_label("Grafik profili: Mobil uyumlu GL Compatibility (Godot proje ayarı).", 16, "#c4b9b4"))
    _add_page_title("UYGULAMA")
    _update_button = _add_button("⬇  GÜNCELLEMEYİ KONTROL ET", _check_for_updates, 72)
    _add_button("←  ANA MENÜ", _show_home, 64)
    _back_action = _show_home

func _set_master_volume(value: float) -> void:
    var bus := AudioServer.get_bus_index("Master")
    if bus >= 0:
        AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.0001)))
    _settings.set_value("audio", "master", value)
    _settings.save("user://settings.cfg")

func _set_touch_sensitivity(value: float) -> void:
    _settings.set_value("controls", "touch_sensitivity", value)
    _settings.save("user://settings.cfg")
    var mobile_input := get_node_or_null("/root/MobileInputManager")
    if is_instance_valid(mobile_input) and mobile_input.has_method("set_touch_sensitivity"):
        mobile_input.set_touch_sensitivity(0.005 * value)

func _show_leaderboard() -> void:
    _clear_page()
    _add_page_title("LİDERLİK TABLOSU")
    var records := ConfigFile.new()
    records.load("user://records.cfg")
    var best := int(records.get_value("records", "best_score", 0))
    var done := bool(records.get_value("records", "chapter1_done", false))
    _body.add_child(_label("BU TELEFONDAKİ REKORUN", 19, "#f5c04a"))
    _body.add_child(_label("En yüksek skor: %d\nBölüm 1 — İlk Gece: %s" % [best, "tamamlandı ✓" if done else "henüz tamamlanmadı"], 20, "#f0ece6"))
    _body.add_child(_label("Çevrimiçi sıralama için sunucu henüz bağlanmadı; bağlandığında diğer oyuncuların skorları da burada görünecek.", 16, "#c4b9b4"))
    _add_button("←  ANA MENÜ", _show_home, 46)
    _back_action = _show_home

func _continue_game() -> void:
    _start_map("solo")
    await get_tree().process_frame
    await get_tree().process_frame
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver):
        saver.load_game()

func _exit_game() -> void:
    get_tree().quit()