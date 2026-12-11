extends Control

const GAME_SCENE := "res://scenes/Main3D.tscn"
const BUILDER = preload("res://scripts/ui_asset_builder.gd")
const BACKDROP = preload("res://scripts/menu_backdrop.gd")
const PORT := 2456
const UPDATE_RELEASE_API := "https://api.github.com/repos/FatihKoc81/RESET-NIGHT/releases/tags/godot-android-latest"
const CURRENT_VERSION_CODE := 28
const UPDATE_FILE := "user://reset-night-update.apk"

var _body: VBoxContainer
var _notice: Label
var _content: VBoxContainer
var _brand_panel: VBoxContainer
var _page_panel: VBoxContainer
var _hero_art: TextureRect
var _hero_fallback: Label
var _continue_button: Button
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
var _backdrop: Node3D
var _scroll: ScrollContainer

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
    # Canlı 3B arka plan: gece sokağı, seçili karakter ve maskeli çete.
    var background := SubViewportContainer.new()
    background.name = "Backdrop3D"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.stretch = true
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    var viewport := SubViewport.new()
    viewport.msaa_3d = Viewport.MSAA_2X
    background.add_child(viewport)
    _backdrop = Node3D.new()
    _backdrop.set_script(BACKDROP)
    _backdrop.set("character", _selected_character)
    viewport.add_child(_backdrop)

    # Soldan sağa koyulaşan perde: menü okunur, sahne sağda görünür.
    var shade := TextureRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    shade.stretch_mode = TextureRect.STRETCH_SCALE
    var grad := Gradient.new()
    grad.set_color(0, Color(0.02, 0.02, 0.03, 0.94))
    grad.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
    grad.add_point(0.45, Color(0.02, 0.02, 0.03, 0.78))
    var tex := GradientTexture2D.new()
    tex.gradient = grad
    tex.width = 256
    tex.height = 4
    shade.texture = tex
    add_child(shade)

    var scroll := ScrollContainer.new()
    scroll.name = "MenuScroll"
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll.offset_left = 26
    scroll.offset_top = 16
    scroll.offset_right = -26
    scroll.offset_bottom = -16
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.follow_focus = true
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    add_child(scroll)
    _scroll = scroll

    _content = VBoxContainer.new()
    _content.name = "MenuContentLandscape"
    _content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _content.add_theme_constant_override("separation", 10)
    scroll.add_child(_content)

    # Large, centered title artwork at the top of the landscape home screen.
    _brand_panel = VBoxContainer.new()
    _brand_panel.name = "CenteredBrandPanel"
    _brand_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _brand_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _brand_panel.size_flags_stretch_ratio = 1.08
    _brand_panel.alignment = BoxContainer.ALIGNMENT_CENTER
    _brand_panel.add_theme_constant_override("separation", 5)
    _content.add_child(_brand_panel)

    _hero_art = TextureRect.new()
    _hero_art.name = "ResetNightTitleArtwork"
    _hero_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _hero_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _hero_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var artwork_b64 := FileAccess.get_file_as_string("res://assets/reset_night_title.webp.b64").strip_edges()
    var artwork_loaded := false
    if not artwork_b64.is_empty():
        var artwork := Image.new()
        var artwork_error := artwork.load_webp_from_buffer(Marshalls.base64_to_raw(artwork_b64))
        if artwork_error == OK and artwork.get_width() > 0 and artwork.get_height() > 0:
            _hero_art.texture = ImageTexture.create_from_image(artwork)
            artwork_loaded = true
    _hero_art.visible = artwork_loaded

    _hero_fallback = _label("RESET NIGHT", 54, "#d9c4b2")
    _hero_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hero_fallback.add_theme_color_override("font_shadow_color", Color("#8b2028"))
    _hero_fallback.add_theme_constant_override("shadow_offset_x", 2)
    _hero_fallback.add_theme_constant_override("shadow_offset_y", 3)
    _hero_fallback.visible = not artwork_loaded

    var hero_center := CenterContainer.new()
    hero_center.name = "CenteredLogo"
    hero_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hero_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
    hero_center.add_child(_hero_art)
    hero_center.add_child(_hero_fallback)
    _brand_panel.add_child(hero_center)

    var subtitle := _label("GECE ÇÖKTÜ. HAYATTA KAL.", 16, "#d4c4bd")
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _brand_panel.add_child(subtitle)

    var divider := HSeparator.new()
    divider.add_theme_color_override("font_color", Color("#3b2529"))
    _content.add_child(divider)

    # Symmetrical two-column navigation beneath the centered logo.
    _page_panel = VBoxContainer.new()
    _page_panel.name = "SymmetricNavigationPanel"
    _page_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _page_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _page_panel.size_flags_stretch_ratio = 0.92
    _page_panel.alignment = BoxContainer.ALIGNMENT_CENTER
    _page_panel.add_theme_constant_override("separation", 7)
    _content.add_child(_page_panel)

    _body = VBoxContainer.new()
    _body.name = "MenuPage"
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _body.alignment = BoxContainer.ALIGNMENT_CENTER
    _body.add_theme_constant_override("separation", 8)
    _page_panel.add_child(_body)

    _notice = _label("", 12, "#e1b8ad")
    _notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _page_panel.add_child(_notice)

    var footer := _label("RESET NIGHT  •  SURVIVAL EXPERIENCE", 9, "#6e6868")
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _content.add_child(footer)

func _layout_menu() -> void:
    var view := get_viewport_rect().size
    if view.x <= 0.0 or view.y <= 0.0:
        return
    # Menü sol yarıda; sağ yarıda 3B sahne görünür.
    var panel_w := clampf(view.x * 0.46, 380.0, 760.0)
    if is_instance_valid(_scroll):
        _scroll.offset_right = -(view.x - panel_w - 26.0)
    if is_instance_valid(_content):
        _content.custom_minimum_size = Vector2(panel_w - 26.0, maxf(380.0, view.y - 32.0))
    if is_instance_valid(_hero_art):
        var logo_height := clampf(view.y * 0.3, 140.0, 300.0)
        _hero_art.custom_minimum_size = Vector2(panel_w - 40.0, logo_height)
        _hero_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if is_instance_valid(_hero_fallback):
            _hero_fallback.custom_minimum_size = Vector2(panel_w - 40.0, 110.0)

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
    _notice.text = ""
    _back_action = Callable()
    # Kol / klavye: her sayfada ilk düğme odak alır, B (ui_cancel) bir geri gider.
    call_deferred("_focus_first")

func _focus_first() -> void:
    for child in _body.find_children("*", "Control", true, false):
        var control := child as Control
        if _is_freed_branch(control):
            continue
        if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE and not (control is Label) and not (control is Container):
            if control is BaseButton and (control as BaseButton).disabled:
                continue
            control.grab_focus()
            return

func _is_freed_branch(node: Node) -> bool:
    while node != null and node != _body:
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
    var label := _label(value, 22, "#f0e8e3")
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _body.add_child(label)

func _show_home() -> void:
    _clear_page()

    var play_button := _add_button("OYNA  /  TARAFINI SEÇ", _show_sides, 66)
    play_button.add_theme_font_size_override("font_size", 22)

    var grid := GridContainer.new()
    grid.name = "SymmetricHomeButtonGrid"
    grid.columns = 1
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 9)
    _body.add_child(grid)

    _add_button_to(grid, "KARAKTER SEÇİMİ  /  EŞYALAR", _show_characters, 54)
    _add_button_to(grid, "AYARLAR", _show_settings, 54)
    _add_button_to(grid, "LİDERLİK TABLOSU", _show_leaderboard, 54)
    _continue_button = _add_button_to(grid, "KAYITLI OYUNA DEVAM ET", _continue_game, 54)
    _continue_button.disabled = not FileAccess.file_exists("user://save_game.dat")

    var records := ConfigFile.new()
    records.load("user://records.cfg")
    if bool(records.get_value("records", "chapter1_done", false)):
        play_button.text = "OYNA  /  TARAFINI SEÇ   •   BÖLÜM 1 ✓"
    var exit_button := _add_button("ÇIKIŞ", _exit_game, 54)
    exit_button.add_theme_font_size_override("font_size", 17)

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
    _add_page_title("TARAFINI SEÇ")
    _body.add_child(_label("Bu gece hangi taraftasın? Karşındaki düşmanlar zombiler değil, acımasız insan çeteleri.", 14, "#c4b9b4"))
    _add_button("🛡  SAVUNMA\nGüvenli bölgeleri koru • Barikat kur • İnsan saldırganlara karşı koy", func(): _select_side("defense"), 88)
    _add_button("⚔  SALDIRI\nAcımasız insan çetesine katıl • Savunma hatlarını aş • Bölgeyi ele geçir", func(): _select_side("attack"), 88)
    _add_button("←  ANA MENÜ", _show_home, 46)
    _back_action = _show_home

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
    var side_title := "SAVUNMA TARAFI" if _selected_side == "defense" else "SALDIRI TARAFI"
    _add_page_title(side_title + " • OYUN MODLARI")
    _body.add_child(_label("Seçilen taraf: " + ("Savunma" if _selected_side == "defense" else "Saldırı"), 14, "#d4c4bd"))
    _add_button("💀  SOLO  •  BÖLÜM 1: İLK GECE\nSandıkları bul • 3 dalgayı püskürt • Şafağa kadar dayan", _start_solo, 76)
    _add_button("👥  EKİP\n2–4 kişilik • Çevrimiçi / Yerel ağ", _show_coop, 76)
    _add_button("📜  HİKÂYE & GÖREV\nBölüm 1: İlk Gece  •  Bölüm 2 yakında", _start_story, 76)
    _add_button("←  TARAF SEÇİMİNE DÖN", _show_sides, 46)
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
    _body.add_child(_label("2–4 oyuncu • Aynı Wi-Fi / LAN veya yönlendirilebilir IP", 13, "#c4b9b4"))
    _add_button("ODA OLUŞTUR (HOST)", _host_game, 58)
    _join_address = LineEdit.new()
    _join_address.placeholder_text = "Oda sahibinin IP adresi (örn. 192.168.1.10)"
    _join_address.custom_minimum_size.y = 48
    _body.add_child(_join_address)
    _add_button("ODAYA KATIL", _join_game, 54)
    _lobby_status = _label("Henüz bir lobiye bağlanmadın.", 13, "#d4c4bd")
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
    _add_page_title("KARAKTER SEÇİMİ / EŞYALAR")
    _body.add_child(_label("Aktif karakter: " + _character_title(_selected_character), 16, "#e6d8cf"))
    _add_button("🧥  LİDER / DERİ CEKET", func(): _select_character("leader"))
    _add_button("🪖  ÖNCÜ / TAKTİK EKİPMAN", func(): _select_character("vanguard"))
    _body.add_child(_label("Eşya ve envanter yönetimi oyun içinde açılır. Karakterler ve şehir gerçekçi 3B modellerdir (CC0 Quaternius).", 13, "#c4b9b4"))
    _add_button("←  ANA MENÜ", _show_home, 46)
    _back_action = _show_home

func _select_character(value: String) -> void:
    _selected_character = value
    if is_instance_valid(_backdrop) and _backdrop.get("character") != value:
        _backdrop.set("character", value)
        if _backdrop.has_method("refresh_hero"):
            _backdrop.refresh_hero()
    _settings.set_value("player", "character", value)
    _settings.save("user://settings.cfg")
    _show_characters()

func _character_title(value: String) -> String:
    return "Lider" if value == "leader" else "Öncü"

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
    _body.add_child(_label("Grafik profili: Mobil uyumlu GL Compatibility (Godot proje ayarı).", 12, "#c4b9b4"))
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
    _body.add_child(_label("Çevrimiçi skor tablosu için sunucu/API henüz yapılandırılmadı. Bu ekran hazır; gerçek sıralama servisi bağlandığında skorlar burada gösterilecek.", 14, "#c4b9b4"))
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