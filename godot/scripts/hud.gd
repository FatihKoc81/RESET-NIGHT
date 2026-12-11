extends CanvasLayer
## Oyun içi arayüz: sade üst bilgi, yuvarlak dokunmatik aksiyon düğmeleri, duraklatma menüsü
## (kaydet / yükle / çanta / hassasiyet / ana menü) ve çanta paneli. Sağlık, radar ve mühimmat
## StatusOverlay (hud_overlay.gd) tarafından çizilir.

const TOUCH_FILL := Color(0.04, 0.05, 0.07, 0.42)
const TOUCH_EDGE := Color(1.0, 1.0, 1.0, 0.32)
const ACCENT := Color("#e0453a")

var player: Node
var health_label: Label
var message_label: Label
var ammo_label: Label
var inventory_panel: PanelContainer
var inventory_label: Label
var pause_button: Button
var pause_panel: Control
var sensitivity_slider: HSlider
var broadcast_label: Label
var resume_button: Button
var _last_inventory_text := ""
var _inventory_paused := false
var _touch_buttons: Array[Button] = []
var _touch_layout: Array = []
var _pad_check := 0.0
var _message_time := 0.0
var _root: Control

func _ready() -> void:
    add_to_group("hud")
    player = get_tree().get_first_node_in_group("player")
    _root = Control.new()
    _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter = Control.MOUSE_FILTER_PASS
    _root.process_mode = Node.PROCESS_MODE_ALWAYS
    process_mode = Node.PROCESS_MODE_ALWAYS
    var ui_builder = preload("res://scripts/ui_asset_builder.gd").new()
    _root.theme = ui_builder.setup_theme()
    add_child(_root)
    # Sağlık ve mühimmat StatusOverlay'de; eski etiketler API için gizli tutulur.
    health_label = _label(_root, "SAĞLIK 100", 22)
    health_label.visible = false
    ammo_label = _label(_root, "", 15)
    ammo_label.visible = false
    broadcast_label = _label(_root, "", 12)
    broadcast_label.add_theme_color_override("font_color", Color(0.95, 0.75, 0.45, 0.85))
    var world_clock := get_node_or_null("/root/WorldBroadcast")
    if is_instance_valid(world_clock):
        broadcast_label.text = world_clock.current_status()
        world_clock.broadcast_changed.connect(_on_broadcast_changed)
    message_label = _label(_root, "", 17)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.anchor_left = 0.5
    message_label.anchor_right = 0.5
    message_label.anchor_top = 0.62
    message_label.anchor_bottom = 0.62
    message_label.offset_left = -320.0
    message_label.offset_right = 320.0
    message_label.offset_bottom = 30.0
    # Yuvarlak aksiyon düğmeleri: büyük ATEŞ, çevresinde yay şeklinde diğerleri.
    _make_action("ATEŞ", "fire_shotgun", 0.0, 0.0, 54.0, true)
    _make_action("VUR", "use_bat", 180.0, 150.0, 36.0)
    _make_action("DOLDUR", "reload_shotgun", 212.0, 150.0, 31.0)
    _make_action("MOLOTOF", "throw_molotov", 244.0, 150.0, 33.0)
    _make_action("ARA", "interact", 276.0, 150.0, 33.0)
    _make_action("FENER", "toggle_flashlight", 196.0, 240.0, 27.0)
    _make_action("İLK\nYARDIM", "use_first_aid", 226.0, 240.0, 27.0)
    _build_inventory_panel(_root)
    _build_pause_controls(_root)
    _root.resized.connect(_layout_hud)
    _layout_hud()
    # Oyun sırasında kol tuşları (A = ara) dokunmatik düğmeleri tetiklemesin:
    # yalnız duraklatma ve çanta açıkken odak alınır.
    _disable_focus(_root)
    for button in pause_panel.find_children("*", "Button", true, false):
        (button as Button).focus_mode = Control.FOCUS_ALL
    _update_touch_visibility()

func _layout_hud() -> void:
    var view := _root.size
    if view.x <= 0.0 or view.y <= 0.0:
        return
    var margin := clampf(view.x * 0.018, 12.0, 24.0)
    var k := clampf(view.y / 720.0, 0.75, 1.4)
    if is_instance_valid(broadcast_label):
        broadcast_label.position = Vector2(margin + 4, margin)
        broadcast_label.size = Vector2(420, 18)
    if is_instance_valid(pause_button):
        var s := 46.0 * k
        pause_button.size = Vector2(s, s)
        pause_button.position = Vector2(view.x - margin - 150.0 * k - s - 10.0, margin + 4.0)
    if is_instance_valid(inventory_panel):
        inventory_panel.size = Vector2(minf(360.0, view.x * 0.42), minf(340.0, view.y * 0.6))
        inventory_panel.position = Vector2((view.x - inventory_panel.size.x) * 0.5, view.y * 0.16)
    var fire_center := Vector2(view.x - margin - 62.0 * k, view.y - margin - 70.0 * k)
    for i in range(_touch_buttons.size()):
        var button := _touch_buttons[i]
        var spec: Array = _touch_layout[i]
        var radius: float = spec[2] * k
        var center: Vector2 = fire_center + Vector2(cos(deg_to_rad(spec[0])), sin(deg_to_rad(spec[0]))) * spec[1] * k
        button.size = Vector2(radius, radius) * 2.0
        button.position = center - Vector2(radius, radius)
        button.add_theme_font_size_override("font_size", int((15.0 if spec[3] else 11.0) * k))
        for state in ["normal", "hover", "pressed", "focus"]:
            var style := button.get_theme_stylebox(state) as StyleBoxFlat
            if style != null:
                style.set_corner_radius_all(int(radius))

func _on_broadcast_changed(message: String, urgent: bool) -> void:
    if is_instance_valid(broadcast_label):
        broadcast_label.text = message
        broadcast_label.add_theme_color_override("font_color", Color("#ff6b5e") if urgent else Color(0.95, 0.75, 0.45, 0.85))

func _save_game() -> void:
    var saver := get_node_or_null("/root/SaveManager")
    var ok: bool = is_instance_valid(saver) and saver.save_game()
    show_message("Oyun kaydedildi" if ok else "Kayıt yapılamadı")

func _load_game() -> void:
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver) and saver.load_game():
        _refresh_inventory()
        show_message("Kayıt yüklendi")
    else:
        show_message("Kayıt dosyası bulunamadı")

func _on_sensitivity_changed(value: float) -> void:
    var manager := get_node_or_null("/root/MobileInputManager")
    if is_instance_valid(manager):
        manager.set_touch_sensitivity(value)

func _build_inventory_panel(root: Control) -> void:
    inventory_panel = PanelContainer.new()
    inventory_panel.visible = false
    root.add_child(inventory_panel)
    var margin := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 16)
    inventory_panel.add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    margin.add_child(column)
    var title := _label(column, "ÇANTA", 20)
    title.add_theme_color_override("font_color", ACCENT)
    inventory_label = _label(column, "", 15)
    inventory_label.custom_minimum_size = Vector2(300, 110)
    inventory_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _craft_button(column, "Molotof üret  (Kumaş 1 + Alkol 1)", "molotov")
    _craft_button(column, "İlk yardım üret  (Kumaş 2 + Alkol 1)", "first_aid")
    _craft_button(column, "Sopaya diken  (Hurda 2 + Tel 2)", "spiked_bat_upgrade")
    var close := Button.new()
    close.text = "KAPAT"
    close.pressed.connect(_toggle_inventory)
    column.add_child(close)

func _craft_button(parent: Control, title: String, recipe_id: String) -> void:
    var button := Button.new()
    button.text = title
    button.add_theme_font_size_override("font_size", 14)
    button.pressed.connect(_craft.bind(recipe_id))
    parent.add_child(button)

func _craft(recipe_id: String) -> void:
    if is_instance_valid(player) and player.has_method("craft_item"):
        player.craft_item(recipe_id)
    _last_inventory_text = ""
    _refresh_inventory()

func _toggle_inventory() -> void:
    if not is_instance_valid(inventory_panel):
        return
    var opening := not inventory_panel.visible
    inventory_panel.visible = opening
    if opening:
        inventory_panel.move_to_front()
        _last_inventory_text = ""
        _refresh_inventory()
        # Çanta açıkken oyun durur; düğmeler kol/dokunma ile seçilir.
        _inventory_paused = true
        get_tree().paused = true
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        var buttons := inventory_panel.find_children("*", "Button", true, false)
        for button in buttons:
            (button as Button).focus_mode = Control.FOCUS_ALL
        if has_gamepad() and not buttons.is_empty():
            (buttons[0] as Button).grab_focus()
    elif _inventory_paused:
        _inventory_paused = false
        for button in inventory_panel.find_children("*", "Button", true, false):
            (button as Button).focus_mode = Control.FOCUS_NONE
        get_tree().paused = false
        if not _is_touch():
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_inventory() -> void:
    if not is_instance_valid(inventory_label) or not is_instance_valid(player):
        return
    if not is_instance_valid(inventory_panel) or not inventory_panel.visible:
        return
    var bag := player.get_node_or_null("InventoryManager")
    if is_instance_valid(bag):
        var inventory_text: String = bag.get_inventory_text()
        if inventory_text != _last_inventory_text:
            _last_inventory_text = inventory_text
            inventory_label.text = inventory_text

func _label(parent: Control, text_value: String, font_size: int) -> Label:
    var label := Label.new()
    label.text = text_value
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.82))
    label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    label.add_theme_constant_override("outline_size", 4)
    parent.add_child(label)
    return label

func _circle_style(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = fill
    s.border_color = edge
    s.set_border_width_all(width)
    s.set_corner_radius_all(40)
    s.anti_aliasing = true
    s.content_margin_left = 0
    s.content_margin_right = 0
    return s

## angle/dist: ATEŞ düğmesinin merkezine göre kutupsal konum (derece, piksel @720p).
func _make_action(title: String, method_name: String, angle: float, dist: float, radius: float, primary := false) -> void:
    var button := Button.new()
    button.text = title
    var edge := Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85) if primary else TOUCH_EDGE
    button.add_theme_stylebox_override("normal", _circle_style(TOUCH_FILL, edge, 3 if primary else 2))
    button.add_theme_stylebox_override("hover", _circle_style(TOUCH_FILL, edge, 3 if primary else 2))
    button.add_theme_stylebox_override("focus", _circle_style(TOUCH_FILL, edge, 3 if primary else 2))
    button.add_theme_stylebox_override("pressed", _circle_style(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.55), Color.WHITE, 3))
    button.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
    button.pressed.connect(_call_player.bind(method_name))
    _root.add_child(button)
    _touch_buttons.append(button)
    _touch_layout.append([angle, dist, radius, primary])

func _call_player(method_name: String) -> void:
    if is_instance_valid(player) and player.has_method(method_name):
        player.call(method_name)

func set_health(value: float, _maximum: float) -> void:
    if is_instance_valid(health_label):
        health_label.text = "SAĞLIK %d" % int(value)

func show_message(value: String) -> void:
    if is_instance_valid(message_label):
        message_label.text = value
        message_label.modulate.a = 1.0
        _message_time = 2.2

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if is_instance_valid(inventory_panel) and inventory_panel.visible:
            _toggle_inventory()
            get_viewport().set_input_as_handled()
        elif is_instance_valid(pause_panel) and not pause_panel.visible:
            toggle_pause()
            get_viewport().set_input_as_handled()

func _disable_focus(node: Node) -> void:
    for child in node.get_children():
        if child is Control:
            (child as Control).focus_mode = Control.FOCUS_NONE
        _disable_focus(child)

func has_gamepad() -> bool:
    var manager := get_node_or_null("/root/MobileInputManager")
    return is_instance_valid(manager) and manager.has_method("has_gamepad") and manager.has_gamepad()

func _is_touch() -> bool:
    return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

## Dokunmatik düğmeler yalnız dokunmatik ekranda ve kol bağlı değilken görünür.
func _update_touch_visibility() -> void:
    var show_touch := _is_touch() and not has_gamepad() and not _cinematic()
    for button in _touch_buttons:
        if is_instance_valid(button):
            button.visible = show_touch
    var joystick := get_node_or_null("MobileControls") as CanvasItem
    if joystick != null:
        joystick.visible = show_touch
    if is_instance_valid(pause_button):
        pause_button.visible = not _cinematic()

func _cinematic() -> bool:
    var director := get_tree().get_first_node_in_group("director")
    return is_instance_valid(director) and bool(director.get("intro_active"))

func _process(delta: float) -> void:
    _pad_check -= delta
    if _pad_check <= 0.0:
        _pad_check = 0.25
        _update_touch_visibility()
    var overlay := get_node_or_null("StatusOverlay") as CanvasItem
    if overlay != null:
        overlay.visible = not _cinematic()
    if broadcast_label != null:
        broadcast_label.visible = not _cinematic()
    if _message_time > 0.0:
        _message_time -= delta
        if _message_time < 0.5 and is_instance_valid(message_label):
            message_label.modulate.a = clampf(_message_time / 0.5, 0.0, 1.0)
    var director := get_tree().get_first_node_in_group("director")
    var ended := is_instance_valid(director) and bool(director.get("finished"))
    if ended:
        return
    if Input.is_action_just_pressed("pause_game"):
        if _inventory_paused:
            _toggle_inventory()
        else:
            toggle_pause()
    elif Input.is_action_just_pressed("ui_cancel"):
        if is_instance_valid(pause_panel) and pause_panel.visible:
            toggle_pause()
        elif _inventory_paused:
            _toggle_inventory()
    if Input.is_action_just_pressed("toggle_inventory") and is_instance_valid(inventory_panel) and not (is_instance_valid(pause_panel) and pause_panel.visible):
        _toggle_inventory()
    if is_instance_valid(inventory_panel) and inventory_panel.visible:
        _refresh_inventory()
    if not is_instance_valid(player):
        player = get_tree().get_first_node_in_group("player")

func toggle_inventory() -> void:
    _toggle_inventory()

func _open_inventory_from_pause() -> void:
    toggle_pause()
    _toggle_inventory()

func _build_pause_controls(root: Control) -> void:
    pause_button = Button.new()
    pause_button.text = "II"
    pause_button.add_theme_stylebox_override("normal", _circle_style(TOUCH_FILL, TOUCH_EDGE, 2))
    pause_button.add_theme_stylebox_override("hover", _circle_style(TOUCH_FILL, Color.WHITE, 2))
    pause_button.add_theme_stylebox_override("pressed", _circle_style(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.5), Color.WHITE, 2))
    pause_button.add_theme_font_size_override("font_size", 16)
    pause_button.pressed.connect(toggle_pause)
    root.add_child(pause_button)

    pause_panel = Control.new()
    pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
    pause_panel.visible = false
    root.add_child(pause_panel)

    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.0, 0.0, 0.0, 0.72)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_panel.add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_panel.add_child(center)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 28)
    center.add_child(row)

    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(300, 0)
    column.add_theme_constant_override("separation", 10)
    row.add_child(column)

    var heading := Label.new()
    heading.text = "DURAKLATILDI"
    heading.add_theme_font_size_override("font_size", 30)
    heading.add_theme_color_override("font_color", ACCENT)
    column.add_child(heading)

    resume_button = _menu_button(column, "OYUNA DEVAM ET", toggle_pause)
    _menu_button(column, "ÇANTA", _open_inventory_from_pause)
    _menu_button(column, "KAYDET", _save_game)
    _menu_button(column, "YÜKLE", _load_game)
    var title := Label.new()
    title.text = "KAMERA HASSASİYETİ"
    title.add_theme_font_size_override("font_size", 13)
    title.add_theme_color_override("font_color", Color(0.8, 0.76, 0.7))
    column.add_child(title)
    sensitivity_slider = HSlider.new()
    sensitivity_slider.min_value = 0.001
    sensitivity_slider.max_value = 0.015
    sensitivity_slider.step = 0.001
    sensitivity_slider.value = 0.005
    var manager := get_node_or_null("/root/MobileInputManager")
    if is_instance_valid(manager):
        sensitivity_slider.value = manager.touch_sensitivity
    sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
    column.add_child(sensitivity_slider)
    _menu_button(column, "ANA MENÜ", _return_to_menu)

    var help := Label.new()
    help.text = "KOL\nSol çubuk: yürü  •  L3: koş\nSağ çubuk: bak\nX / LT: sopa  •  RT: pompalı\nB: doldur  •  RB: molotof\nA: sandık ara  •  Y: çanta\n▼: ilk yardım  •  ▲ / LB: fener\nSTART: duraklat\n\nKLAVYE\nWASD: yürü  •  Shift: koş\nF: ateş  •  Boşluk: sopa  •  R: doldur\nQ: molotof  •  E: ara  •  H: ilk yardım\nL: fener  •  I: çanta  •  ESC: duraklat"
    help.add_theme_font_size_override("font_size", 13)
    help.add_theme_color_override("font_color", Color(0.78, 0.74, 0.7))
    help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(help)

func _menu_button(parent: Control, caption: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size.y = 50
    button.pressed.connect(action)
    parent.add_child(button)
    return button

func toggle_pause() -> void:
    if not is_instance_valid(pause_panel):
        return
    var opening := not pause_panel.visible
    pause_panel.visible = opening
    get_tree().paused = opening
    if opening:
        pause_panel.move_to_front()
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        if is_instance_valid(resume_button):
            resume_button.grab_focus()
    else:
        if not _is_touch():
            Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        var focused := get_viewport().gui_get_focus_owner()
        if focused != null:
            focused.release_focus()

func _return_to_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
