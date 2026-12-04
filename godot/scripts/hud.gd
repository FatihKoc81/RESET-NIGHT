extends CanvasLayer

var player: Node
var health_label: Label
var message_label: Label
var ammo_label: Label
var inventory_panel: PanelContainer
var inventory_label: Label
var inventory_button: Button
var save_button: Button
var load_button: Button
var settings_button: Button
var settings_panel: PanelContainer
var pause_button: Button
var pause_panel: Control
var sensitivity_slider: HSlider
var broadcast_label: Label
var _last_inventory_text := ""
var _last_ammo_text := ""
var resume_button: Button
var _inventory_paused := false
var _touch_buttons: Array[Button] = []
var _pad_check := 0.0

func _ready() -> void:
    add_to_group("hud")
    player = get_tree().get_first_node_in_group("player")
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    root.process_mode = Node.PROCESS_MODE_ALWAYS
    process_mode = Node.PROCESS_MODE_ALWAYS
    var ui_builder = preload("res://scripts/ui_asset_builder.gd").new()
    root.theme = ui_builder.setup_theme()
    add_child(root)
    # Health, stamina and ammunition are drawn by StatusOverlay; avoid duplicate labels.
    health_label = _label(root, "SAĞLIK 100", Vector2.ZERO, Vector2.ZERO, 22)
    health_label.visible = false
    ammo_label = _label(root, "POMPALI 2 / 20  •  MOLOTOF 3", Vector2.ZERO, Vector2.ZERO, 15)
    ammo_label.visible = false
    broadcast_label = _label(root, "NORMAL HAYAT", Vector2(22, 22), Vector2(520, 28), 16)
    broadcast_label.add_theme_color_override("font_color", Color("#f2c078"))
    var world_clock := get_node_or_null("/root/WorldBroadcast")
    if is_instance_valid(world_clock):
        broadcast_label.text = world_clock.current_status()
        world_clock.broadcast_changed.connect(_on_broadcast_changed)
    message_label = _label(root, "RESET NIGHT", Vector2(0, 18), Vector2(600, 48), 20)
    message_label.anchor_left = 0.5
    message_label.anchor_right = 0.5
    message_label.position.x = -300
    _make_action(root, "VUR", Vector2(-250, -145), "use_bat")
    _make_action(root, "MOLOTOF", Vector2(-155, -145), "throw_molotov")
    _make_action(root, "ATEŞ", Vector2(-250, -65), "fire_shotgun")
    _make_action(root, "DOLDUR", Vector2(-155, -65), "reload_shotgun")
    _make_action(root, "FENER", Vector2(-60, -65), "toggle_flashlight")
    _make_action(root, "ARA (E)", Vector2(-250, -225), "interact")
    _make_action(root, "İLK YARDIM", Vector2(-155, -225), "use_first_aid")
    _build_inventory_panel(root)
    _build_save_controls(root)
    _build_settings_controls(root)
    _build_pause_controls(root)
    root.resized.connect(_layout_hud.bind(root))
    _layout_hud(root)
    # Oyun sırasında kol tuşları (A = ara) dokunmatik düğmeleri tetiklemesin:
    # yalnız duraklatma ve çanta açıkken odak alınır.
    _disable_focus(root)
    for button in pause_panel.find_children("*", "Button", true, false):
        (button as Button).focus_mode = Control.FOCUS_ALL
    _update_touch_visibility()

func _layout_hud(root: Control) -> void:
    var view := root.size
    if view.x <= 0.0 or view.y <= 0.0:
        return
    var margin := clampf(view.x * 0.018, 12.0, 24.0)
    var compact := view.x < 900.0
    var action_w := clampf(view.x * 0.066, 68.0, 88.0)
    var action_h := clampf(view.y * 0.105, 48.0, 62.0)
    var action_gap := clampf(view.x * 0.009, 6.0, 12.0)
    var action_start_x := view.x - margin - 3.0 * action_w - 2.0 * action_gap
    var action_start_y := view.y - margin - 3.0 * action_h - 2.0 * action_gap
    if is_instance_valid(broadcast_label):
        broadcast_label.position = Vector2(margin, margin + 18)
        broadcast_label.size = Vector2(minf(520.0, view.x * 0.43), 30)
    if is_instance_valid(message_label):
        message_label.position = Vector2(view.x * 0.5 - minf(300.0, view.x * 0.22), margin)
        message_label.size.x = minf(600.0, view.x * 0.44)
    if is_instance_valid(save_button):
        save_button.position = Vector2(margin, margin + 116)
        save_button.size = Vector2(104, 42)
    if is_instance_valid(load_button):
        load_button.position = Vector2(margin + 112, margin + 116)
        load_button.size = Vector2(104, 42)
    if is_instance_valid(settings_button):
        settings_button.position = Vector2(margin, margin + 164)
        settings_button.size = Vector2(104, 42)
    if is_instance_valid(pause_button):
        pause_button.position = Vector2(view.x - margin - 112, margin)
        pause_button.size = Vector2(112, 42)
    if is_instance_valid(inventory_button):
        inventory_button.position = Vector2(margin + 112, margin + 164)
        inventory_button.size = Vector2(120, 42)
    if is_instance_valid(inventory_panel):
        inventory_panel.position = Vector2(margin, margin + 212)
        inventory_panel.size = Vector2(minf(330.0, view.x * 0.42), minf(300.0, view.y * 0.48))
    if is_instance_valid(settings_panel):
        settings_panel.position = Vector2(margin, margin + 212)
        settings_panel.size = Vector2(minf(300.0, view.x * 0.38), minf(150.0, view.y * 0.32))
    var action_names := ["ARA (E)", "İLK YARDIM", "VUR", "MOLOTOF", "ATEŞ", "DOLDUR", "FENER"]
    var action_index := 0
    for child in root.get_children():
        if child is Button and action_names.has(child.text):
            var col := action_index % 3
            var row := int(action_index / 3)
            child.size = Vector2(action_w, action_h)
            child.position = Vector2(action_start_x + col * (action_w + action_gap), action_start_y + row * (action_h + action_gap))
            child.add_theme_font_size_override("font_size", 11 if compact else 13)
            action_index += 1

func _on_broadcast_changed(message: String, urgent: bool) -> void:
    if is_instance_valid(broadcast_label):
        broadcast_label.text = message
        broadcast_label.add_theme_color_override("font_color", Color("#ff5b55") if urgent else Color("#f2c078"))

func _build_save_controls(root: Control) -> void:
    save_button = Button.new()
    save_button.text = "KAYDET"
    save_button.position = Vector2(22, 455)
    save_button.size = Vector2(118, 44)
    save_button.pressed.connect(_save_game)
    root.add_child(save_button)
    load_button = Button.new()
    load_button.text = "YÜKLE"
    load_button.position = Vector2(148, 455)
    load_button.size = Vector2(118, 44)
    load_button.pressed.connect(_load_game)
    root.add_child(load_button)

func _save_game() -> void:
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver) and saver.save_game():
        if is_instance_valid(player):
            player._notify("Oyun kaydedildi")
    else:
        if is_instance_valid(player):
            player._notify("Kayıt yapılamadı")

func _load_game() -> void:
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver) and saver.load_game():
        _refresh_inventory()
    elif is_instance_valid(player):
        player._notify("Kayıt dosyası bulunamadı")


func _build_settings_controls(root: Control) -> void:
    settings_button = Button.new()
    settings_button.text = "AYARLAR"
    settings_button.position = Vector2(22, 160)
    settings_button.size = Vector2(118, 44)
    settings_button.pressed.connect(_toggle_settings)
    root.add_child(settings_button)
    settings_panel = PanelContainer.new()
    settings_panel.position = Vector2(22, 212)
    settings_panel.size = Vector2(280, 100)
    settings_panel.visible = false
    root.add_child(settings_panel)
    var column := VBoxContainer.new()
    settings_panel.add_child(column)
    var title := Label.new()
    title.text = "KAMERA HASSASİYETİ"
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

func _toggle_settings() -> void:
    if not is_instance_valid(settings_panel):
        return
    var opening := not settings_panel.visible
    settings_panel.visible = opening
    if opening and is_instance_valid(inventory_panel):
        inventory_panel.visible = false
        settings_panel.move_to_front()

func _on_sensitivity_changed(value: float) -> void:
    var manager := get_node_or_null("/root/MobileInputManager")
    if is_instance_valid(manager):
        manager.set_touch_sensitivity(value)

func _build_inventory_panel(root: Control) -> void:
    inventory_button = Button.new()
    inventory_button.text = "ÇANTA (I)"
    inventory_button.position = Vector2(22, 105)
    inventory_button.size = Vector2(118, 48)
    inventory_button.pressed.connect(_toggle_inventory)
    root.add_child(inventory_button)
    inventory_panel = PanelContainer.new()
    inventory_panel.position = Vector2(22, 160)
    inventory_panel.size = Vector2(300, 300)
    inventory_panel.visible = false
    root.add_child(inventory_panel)
    var column := VBoxContainer.new()
    inventory_panel.add_child(column)
    inventory_label = _label(column, "ÇANTA", Vector2.ZERO, Vector2(280, 170), 16)
    _craft_button(column, "Molotof üret (Kumaş 1 + Alkol 1)", "molotov")
    _craft_button(column, "İlk yardım üret (Kumaş 2 + Alkol 1)", "first_aid")
    _craft_button(column, "Dikenli sopa takviyesi (Hurda 2 + Tel 2)", "spiked_bat_upgrade")

func _craft_button(parent: Control, title: String, recipe_id: String) -> void:
    var button := Button.new()
    button.text = title
    button.pressed.connect(_craft.bind(recipe_id))
    parent.add_child(button)

func _craft(recipe_id: String) -> void:
    if is_instance_valid(player) and player.has_method("craft_item"):
        player.craft_item(recipe_id)
    _refresh_inventory()

func _toggle_inventory() -> void:
    if not is_instance_valid(inventory_panel):
        return
    var opening := not inventory_panel.visible
    inventory_panel.visible = opening
    if opening:
        if is_instance_valid(settings_panel):
            settings_panel.visible = false
        inventory_panel.move_to_front()
        _refresh_inventory()
        if has_gamepad():
            # Kolla çanta: oyun durur, üretim düğmeleri D-pad/çubuk + A ile seçilir.
            _inventory_paused = true
            get_tree().paused = true
            var craft := inventory_panel.find_children("*", "Button", true, false)
            for button in craft:
                (button as Button).focus_mode = Control.FOCUS_ALL
            if not craft.is_empty():
                (craft[0] as Button).grab_focus()
    elif _inventory_paused:
        _inventory_paused = false
        for button in inventory_panel.find_children("*", "Button", true, false):
            (button as Button).focus_mode = Control.FOCUS_NONE
        get_tree().paused = false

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

func _label(parent: Control, text_value: String, pos: Vector2, size: Vector2, font_size: int) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = size
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.75))
    parent.add_child(label)
    return label

func _make_action(parent: Control, title: String, offset: Vector2, method_name: String) -> void:
    var button := Button.new()
    button.text = title
    button.size = Vector2(86, 62)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.position = offset
    button.add_theme_font_size_override("font_size", 13)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.pressed.connect(_call_player.bind(method_name))
    parent.add_child(button)
    _touch_buttons.append(button)

func _call_player(method_name: String) -> void:
    if is_instance_valid(player) and player.has_method(method_name):
        player.call(method_name)

func set_health(value: float, _maximum: float) -> void:
    if is_instance_valid(health_label):
        health_label.text = "SAĞLIK %d" % int(value)

func show_message(value: String) -> void:
    if is_instance_valid(message_label):
        message_label.text = value
        await get_tree().create_timer(1.8).timeout
        if is_instance_valid(message_label):
            message_label.text = "RESET NIGHT"

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if is_instance_valid(settings_panel) and settings_panel.visible:
            settings_panel.visible = false
            get_viewport().set_input_as_handled()
        elif is_instance_valid(inventory_panel) and inventory_panel.visible:
            inventory_panel.visible = false
            get_viewport().set_input_as_handled()

func _disable_focus(node: Node) -> void:
    for child in node.get_children():
        if child is Control:
            (child as Control).focus_mode = Control.FOCUS_NONE
        _disable_focus(child)

func has_gamepad() -> bool:
    var manager := get_node_or_null("/root/MobileInputManager")
    return is_instance_valid(manager) and manager.has_method("has_gamepad") and manager.has_gamepad()

## Kol bağlıyken telefondaki dokunmatik düğmeler ve joystick gizlenir.
func _update_touch_visibility() -> void:
    var show_touch := not has_gamepad()
    for button in _touch_buttons:
        if is_instance_valid(button):
            button.visible = show_touch
    var joystick := get_node_or_null("MobileControls") as CanvasItem
    if joystick != null:
        joystick.visible = show_touch

func _process(delta: float) -> void:
    _pad_check -= delta
    if _pad_check <= 0.0:
        _pad_check = 0.5
        _update_touch_visibility()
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
    if is_instance_valid(player) and is_instance_valid(ammo_label):
        var ammo_text := "POMPALI %d / %d  •  MOLOTOF %d" % [player.shotgun_ammo, player.shotgun_reserve, int(player.get_node("InventoryManager").inventory.get("molotov", 0))]
        if ammo_text != _last_ammo_text:
            _last_ammo_text = ammo_text
            ammo_label.text = ammo_text


func toggle_inventory() -> void:
    _toggle_inventory()

func _build_pause_controls(root: Control) -> void:
    pause_button = Button.new()
    pause_button.text = "DURAKLAT"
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
    shade.color = Color(0.0, 0.0, 0.0, 0.78)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    pause_panel.add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_panel.add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(300, 0)
    center.add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)

    var heading := Label.new()
    heading.text = "OYUN DURAKLATILDI"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 22)
    column.add_child(heading)

    var resume := Button.new()
    resume_button = resume
    resume.text = "OYUNA DEVAM ET"
    resume.custom_minimum_size.y = 54
    resume.pressed.connect(toggle_pause)
    column.add_child(resume)

    var menu := Button.new()
    menu.text = "ANA MENÜ"
    menu.custom_minimum_size.y = 54
    menu.pressed.connect(_return_to_menu)
    column.add_child(menu)

    var help := Label.new()
    help.text = "KOL\nSol çubuk: yürü  •  L3: koş  •  Sağ çubuk: bak\nX / LT: sopa  •  RT: pompalı  •  B: doldur\nRB: molotof  •  A: sandık ara  •  Y: çanta\n▼: ilk yardım  •  ▲ / LB: fener  •  START: duraklat"
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help.add_theme_font_size_override("font_size", 13)
    help.add_theme_color_override("font_color", Color(0.85, 0.8, 0.74))
    column.add_child(help)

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
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        var focused := get_viewport().gui_get_focus_owner()
        if focused != null:
            focused.release_focus()

func _return_to_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
