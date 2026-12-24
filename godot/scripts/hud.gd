extends CanvasLayer


const TOUCH_BUTTON:= preload("res://scripts/touch_button.gd")
const SEARCH_RANGE:= 2.8
const YEARS:= preload("res://scripts/purge_years.gd")

var player: Node
var message_label: Label
var broadcast_label: Label
var inventory_panel: PanelContainer
var inventory_label: Label
var pause_panel: Control
var sensitivity_slider: HSlider
var resume_button: Button

var search_target: Node3D
var touch_mode:= true
var _root: Control
var _bat: TOUCH_BUTTON
var _gun: TOUCH_BUTTON
var _molotov: TOUCH_BUTTON
var _aim: TOUCH_BUTTON
var _scan: TOUCH_BUTTON
var _reload: TOUCH_BUTTON
var _light: TOUCH_BUTTON
var _medkit: TOUCH_BUTTON
var _search: TOUCH_BUTTON
var _pause: TOUCH_BUTTON
var _bag: TOUCH_BUTTON
var _touch_buttons: Array[Control] = []
var _message_time:= 0.0
var _last_inventory_text:= ""
var _inventory_paused:= false
var _pad_check:= 0.0
var _was_cinematic:= false

func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS

	get_tree().quit_on_go_back = false
	player = get_tree().get_first_node_in_group("player")
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	var ui_builder = preload("res://scripts/ui_asset_builder.gd").new()
	_root.theme = ui_builder.setup_theme()
	ui_builder.free()
	add_child(_root)
	broadcast_label = _label(_root, "", 13, Color("#f2c078"))
	broadcast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	broadcast_label.modulate.a = 0.85


	broadcast_label.text = ("EKİP %02d  •  " % (NetworkManager.roster.find(multiplayer.get_unique_id())+1) if NetworkManager.in_match else "ARINMA AKTİF  •  ") + YEARS.date_of(NetworkManager.chapter) + "  •  " + YEARS.map_name(NetworkManager.chapter)
	broadcast_label.add_theme_color_override("font_color", Color("#ff6a5f"))
	message_label = _label(_root, "", 17, Color(1.0, 0.94, 0.84))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.modulate.a = 0.0

	_bat = _make_button("bat", "use_bat")
	_bat.repeat = true
	_gun = _make_button("shotgun", "fire_shotgun")
	_aim = _make_button("focus", "toggle_focus")
	_scan = _make_button("scan", "scan_area")
	_reload = _make_button("reload", "reload_shotgun")
	_molotov = _make_button("molotov", "throw_molotov")
	_molotov.accent = Color(1.0, 0.86, 0.7)
	_light = _make_button("flashlight", "toggle_flashlight")
	_light.accent = Color(1.0, 0.93, 0.7)
	_medkit = _make_button("medkit", "use_first_aid")
	_search = _make_button("search", "interact")
	_search.label = "AÇ"
	_search.accent = Color("#f2b45a")
	_search.visible = false
	_pause = _make_button("pause", "")
	_pause.triggered.connect(toggle_pause)
	_bag = _make_button("bag", "")
	_bag.works_paused = true
	_bag.triggered.connect(_toggle_inventory)
	_build_inventory_panel(_root)
	_build_pause_controls(_root)
	_root.resized.connect(_layout_hud)
	_layout_hud()


	_disable_focus(_root)
	for control in pause_panel.find_children("*", "", true, false):
		if control is Button or control is HSlider:
			(control as Control).focus_mode = Control.FOCUS_ALL
	_update_touch_visibility()

func _exit_tree() -> void:
	get_tree().quit_on_go_back = true

func _make_button(icon_name: String, method_name: String) -> TOUCH_BUTTON:
	var button: TOUCH_BUTTON = TOUCH_BUTTON.new()
	button.icon = icon_name
	if method_name != "":
		button.triggered.connect(_call_player.bind(method_name))
	_root.add_child(button)
	_touch_buttons.append(button)
	return button

func _layout_hud() -> void:
	var view:= _root.size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var margin:= clampf(view.y * 0.03, 14.0, 26.0)
	var s:= clampf(view.y / 720.0, 0.8, 1.25)
	var big:= 58.0 * s
	var c:= Vector2(view.x - margin - big - 12.0 * s, view.y - margin - big - 4.0 * s)
	_bat.place(c, big)
	_gun.place(c + Vector2(-124, 6) * s, 42.0 * s)
	_aim.place(c + Vector2(-140, -173) * s, 32.0 * s)
	_scan.place(c + Vector2(-221, 16) * s, 30.0 * s)
	_reload.place(c + Vector2(-102, -92) * s, 31.0 * s)
	_molotov.place(c + Vector2(-34, -132) * s, 31.0 * s)
	_light.place(c + Vector2(44, -134) * s, 29.0 * s)
	_medkit.place(c + Vector2(-202, -58) * s, 31.0 * s)
	_search.place(c + Vector2(-250, -176) * s, 38.0 * s)
	var top:= margin + 22.0 * s
	_pause.place(Vector2(view.x - margin - 22.0 * s, top), 22.0 * s)
	_bag.place(Vector2(view.x - margin - 76.0 * s, top), 22.0 * s)
	broadcast_label.position = Vector2(view.x - margin - 112.0 * s - 460.0, top - 9.0)
	broadcast_label.size = Vector2(460, 20)

	message_label.position = Vector2(view.x * 0.5 - 320.0, 64.0)
	message_label.size = Vector2(640, 26)
	inventory_panel.position = Vector2(margin, margin + 70.0)
	inventory_panel.size = Vector2(minf(360.0, view.x * 0.42), 0)

func _on_broadcast_changed(message: String, urgent: bool) -> void:
	if is_instance_valid(broadcast_label):
		broadcast_label.text = message
		broadcast_label.add_theme_color_override("font_color", Color("#ff5b55") if urgent else Color("#f2c078"))

func _save_game() -> void:
	var saver:= get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver) and saver.save_game():
		show_message("Oyun kaydedildi")
	else:
		show_message("Kayıt yapılamadı")

func _load_game() -> void:
	if not SaveManager.resume():
		show_message("Kayıt dosyası bulunamadı")

func _on_sensitivity_changed(value: float) -> void:
	var manager:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(manager):
		manager.set_touch_sensitivity(value)

func _build_inventory_panel(root: Control) -> void:
	inventory_panel = PanelContainer.new()
	inventory_panel.visible = false
	inventory_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(inventory_panel)
	var column:= VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	inventory_panel.add_child(column)
	var heading:= _label(column, "ÇANTA", 18, Color("#f2b45a"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	inventory_label = _label(column, "", 14, Color(0.9, 0.86, 0.8))
	inventory_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_craft_button(column, "Molotof üret (Kumaş 1 + Alkol 1)", "molotov")
	_craft_button(column, "İlk yardım üret (Kumaş 2 + Alkol 1)", "first_aid")
	_craft_button(column, "Dikenli sopa takviyesi (Hurda 2 + Tel 2)", "spiked_bat_upgrade")
	var close:= _menu_button("KAPAT", _toggle_inventory)
	column.add_child(close)

func _craft_button(parent: Control, title: String, recipe_id: String) -> void:
	var button:= _menu_button(title, _craft.bind(recipe_id))
	button.add_theme_font_size_override("font_size", 14)
	button.custom_minimum_size.y = 42
	parent.add_child(button)

func _craft(recipe_id: String) -> void:
	if is_instance_valid(player) and player.has_method("craft_item"):
		player.craft_item(recipe_id)
	_refresh_inventory()


func _toggle_inventory() -> void:
	if not is_instance_valid(inventory_panel):
		return
	var opening:= not inventory_panel.visible
	if opening:
		if is_instance_valid(pause_panel) and pause_panel.visible:
			pause_panel.visible = false
		inventory_panel.visible = true
		inventory_panel.move_to_front()
		_last_inventory_text = ""
		_refresh_inventory()
		_inventory_paused = true
		_menu_lock(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var buttons:= inventory_panel.find_children("*", "Button", true, false)
		for button in buttons:
			(button as Button).focus_mode = Control.FOCUS_ALL
		if has_gamepad() and not buttons.is_empty():
			(buttons[0] as Button).grab_focus()
	else:
		inventory_panel.visible = false
		for button in inventory_panel.find_children("*", "Button", true, false):
			(button as Button).focus_mode = Control.FOCUS_NONE
		_release_focus()
		if _inventory_paused:
			_inventory_paused = false
			_menu_lock(false)
			if not OS.has_feature("mobile"):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh_inventory() -> void:
	if not is_instance_valid(inventory_label) or not is_instance_valid(player):
		return
	if not is_instance_valid(inventory_panel) or not inventory_panel.visible:
		return
	var bag:= player.get_node_or_null("InventoryManager")
	if is_instance_valid(bag):
		var lines: PackedStringArray = str(bag.get_inventory_text()).split("\n")
		if lines.size() > 1:
			lines.remove_at(0)
		var inventory_text:= "\n".join(lines)
		if inventory_text != _last_inventory_text:
			_last_inventory_text = inventory_text
			inventory_label.text = inventory_text

func _label(parent: Control, text_value: String, font_size: int, color: Color) -> Label:
	var label:= Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)
	return label

func _menu_button(title: String, action: Callable) -> Button:
	var button:= Button.new()
	button.text = title
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(action)
	STORE.style(button, title == "OYUNA DEVAM ET")
	return button

func _panel_style() -> StyleBoxFlat:
	var style:= StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.04, 0.05, 0.92)
	style.border_color = Color(0.95, 0.7, 0.35, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style

func _call_player(method_name: String) -> void:
	if is_instance_valid(player) and not player.controls_locked and player.has_method(method_name):
		player.call(method_name)

func set_health(_value: float, _maximum: float) -> void:

	pass


func show_message(value: String) -> void:
	if not is_instance_valid(message_label):
		return
	message_label.text = value
	_message_time = 1.9

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var director:= get_tree().get_first_node_in_group("director")
		if is_instance_valid(director) and bool(director.get("finished")):
			return
		if is_instance_valid(inventory_panel) and inventory_panel.visible:
			_toggle_inventory()
		else:
			toggle_pause()

func _disable_focus(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).focus_mode = Control.FOCUS_NONE
		_disable_focus(child)

func _release_focus() -> void:
	var focused:= get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()

func has_gamepad() -> bool:
	var manager:= get_node_or_null("/root/MobileInputManager")
	return is_instance_valid(manager) and manager.has_method("has_gamepad") and manager.has_gamepad()


func _update_touch_visibility() -> void:
	touch_mode = not has_gamepad()
	var cinematic:= _in_cinematic()
	for button in _touch_buttons:
		if is_instance_valid(button) and button != _search:
			button.visible = touch_mode and not cinematic
	var joystick:= get_node_or_null("MobileControls") as CanvasItem
	if joystick != null:
		joystick.visible = touch_mode and not cinematic

	var overlay:= get_node_or_null("StatusOverlay") as CanvasItem
	if overlay != null:
		overlay.visible = not cinematic
	if is_instance_valid(broadcast_label):
		broadcast_label.visible = not cinematic

func _in_cinematic() -> bool:
	var director:= get_tree().get_first_node_in_group("director")
	return is_instance_valid(director) and bool(director.get("intro_active"))

func _process(delta: float) -> void:
	_pad_check -= delta
	if _pad_check <= 0.0:
		_pad_check = 0.5
		_update_touch_visibility()
	if _message_time > 0.0:
		_message_time -= delta
		message_label.modulate.a = clampf(_message_time / 0.35, 0.0, 1.0)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	_update_actions()
	var director:= get_tree().get_first_node_in_group("director")
	var ended:= is_instance_valid(director) and bool(director.get("finished"))

	var menu_open:= (is_instance_valid(pause_panel) and pause_panel.visible) or (is_instance_valid(inventory_panel) and inventory_panel.visible)
	if is_instance_valid(director):
		var layer = director.get("_layer")
		if layer is CanvasLayer and (layer as CanvasLayer).visible != (ended or not menu_open):
			(layer as CanvasLayer).visible = ended or not menu_open
	if ended:
		return

	var cinematic:= _in_cinematic()
	var cinematic_changed:= cinematic != _was_cinematic
	if cinematic_changed:
		_was_cinematic = cinematic
		_update_touch_visibility()
	if (cinematic or cinematic_changed) and not (is_instance_valid(pause_panel) and pause_panel.visible):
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
	if Input.is_action_just_pressed("toggle_inventory") and not (is_instance_valid(pause_panel) and pause_panel.visible):
		_toggle_inventory()
	if is_instance_valid(inventory_panel) and inventory_panel.visible:
		_refresh_inventory()


func _update_actions() -> void:
	search_target = null
	if not is_instance_valid(player) or not is_instance_valid(_bat):
		return
	var bag:= player.get_node_or_null("InventoryManager")
	var molotovs:= 0
	var kits:= 0
	if is_instance_valid(bag):
		molotovs = int(bag.inventory.get("molotov", 0))
		kits = int(bag.inventory.get("first_aid", 0))
	var ammo:= int(player.get("shotgun_ammo"))
	var reserve:= int(player.get("shotgun_reserve"))
	var reloading:= float(player.get("reload_timer"))
	_aim.refresh("ON" if player.focused else "", false)
	var wait:= ceilf(player.scan_wait)
	_scan.refresh(str(int(wait)) if wait > 0 else "", wait > 0, 1.0 - player.scan_wait / player.SCAN_COOLDOWN if wait > 0 else -1.0)
	_gun.refresh("%d/%d" % [ammo, reserve], ammo <= 0 and reserve <= 0, (1.0 - reloading / player.SHELL_TIME) if reloading > 0.0 else -1.0)
	_reload.refresh("", ammo >= player.MAG_SIZE or reserve <= 0 or reloading > 0.0)
	_molotov.refresh("x%d" % molotovs, molotovs <= 0)
	_medkit.refresh("x%d" % kits, kits <= 0)
	_light.refresh("", not bool(player.get("flashlight_on")))
	_bat.refresh("", float(player.get("bat_durability")) <= 0.0)
	var best: Node3D
	var best_distance:= SEARCH_RANGE
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container) or bool(container.get("searched")):
			continue
		var distance: float = (player as Node3D).global_position.distance_to(container.global_position)
		if distance < best_distance:
			best = container
			best_distance = distance
	search_target = best

	var show_search:= best != null and not get_tree().paused and not _was_cinematic
	if _search.visible != show_search:
		_search.visible = show_search
	if best != null:
		var searching:= bool(best.get("searching"))
		var ratio:= float(best.get("search_progress")) / maxf(0.1, float(best.get("search_time")))
		var caption:= "AÇILIYOR" if searching else "AÇ"
		if _search.label != caption:
			_search.label = caption
			_search.queue_redraw()
		_search.refresh("", false, ratio if searching else -1.0)

func toggle_inventory() -> void:
	_toggle_inventory()

func _build_pause_controls(root: Control) -> void:
	pause_panel = Control.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.visible = false
	root.add_child(pause_panel)

	var shade:= ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.0, 0.0, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_panel.add_child(shade)

	var center:= CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)

	var panel:= PanelContainer.new()
	panel.custom_minimum_size = Vector2(530, 0)
	panel.add_theme_stylebox_override("panel", STORE.panel_skin())
	center.add_child(panel)

	var column:= VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var heading:= _label(column, "EKİP OYUNU DEVAM EDİYOR" if NetworkManager.in_match else "OYUN DURAKLATILDI", 29, Color.WHITE)
	STORE.FONTS.make_title(heading, 29)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	resume_button = _menu_button("OYUNA DEVAM ET", toggle_pause)
	resume_button.custom_minimum_size.y = 80
	column.add_child(resume_button)
	var tools:= HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	column.add_child(tools)
	for item in [_menu_button("ÇANTA", _toggle_inventory), _menu_button("CEPHANELİK", _open_store)]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(item)
	_pause_column = column

	var save_row:= HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 10)
	column.add_child(save_row)
	save_row.visible = not NetworkManager.in_match
	var save_button:= _menu_button("KAYDET", _save_game)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(save_button)
	var load_button:= _menu_button("YÜKLE", _load_game)
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(load_button)

	var sense:= _label(column, "KAMERA HASSASİYETİ", 17, Color(0.85, 0.8, 0.74))
	sense.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sensitivity_slider = HSlider.new()
	sensitivity_slider.min_value = 0.001
	sensitivity_slider.max_value = 0.015
	sensitivity_slider.step = 0.001
	sensitivity_slider.value = 0.005
	sensitivity_slider.custom_minimum_size.y = 28
	var manager:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(manager):
		sensitivity_slider.value = manager.touch_sensitivity
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	column.add_child(sensitivity_slider)

	column.add_child(_menu_button("ANA MENÜ", _return_to_menu))

	var help:= _label(column, "KOL  •  Sol çubuk: yürü (L3 koş)  •  Sağ çubuk: bak / bas: nişan  •  ►: tara\nX / LT: sopa  •  RT: pompalı  •  B: doldur  •  RB: molotof\nA: sandık ara  •  Y: çanta  •  ▼: ilk yardım  •  ▲ / LB: fener", 12, Color(0.75, 0.72, 0.68))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.visible = not touch_mode

func toggle_pause() -> void:
	if not is_instance_valid(pause_panel):
		return
	if is_instance_valid(_store):
		_close_store()
		return
	var opening:= not pause_panel.visible
	if opening and is_instance_valid(inventory_panel) and inventory_panel.visible:
		_toggle_inventory()
	pause_panel.visible = opening
	_menu_lock(opening)
	if opening:
		pause_panel.move_to_front()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if is_instance_valid(resume_button):
			resume_button.grab_focus()
	else:
		if not OS.has_feature("mobile"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_release_focus()

func _menu_lock(locked: bool) -> void:
	if NetworkManager.in_match:
		player.controls_locked = locked
		MobileInputManager.move_vector = Vector2.ZERO
	else:
		get_tree().paused = locked

func _return_to_menu() -> void:
	if NetworkManager.in_match:
		NetworkManager.close_session(false)
	else:
		SaveManager.save_game()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")

const STORE:= preload("res://scripts/field_store.gd")
var _store: ScrollContainer
var _pause_column: VBoxContainer

func _open_store() -> void:
	_pause_column.hide()
	_store = ScrollContainer.new()
	_store.custom_minimum_size = Vector2(550, minf(get_viewport().get_visible_rect().size.y - 76, 560))
	_store.follow_focus = true
	_pause_column.get_parent().add_child(_store)
	var content:= STORE.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.closed.connect(_close_store)
	_store.add_child(content)

func _close_store() -> void:
	_store.queue_free()
	_store = null
	_pause_column.show()
	resume_button.grab_focus()
