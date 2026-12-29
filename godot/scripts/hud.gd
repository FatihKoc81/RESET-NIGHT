extends CanvasLayer


const TOUCH_BUTTON:= preload("res://scripts/touch_button.gd")
const BAG_WINDOW:= preload("res://scripts/canta_penceresi.gd")
const SEARCH_RANGE:= 2.8
const YEARS:= preload("res://scripts/purge_years.gd")

var player: Node
var message_label: Label
var broadcast_label: Label
var inventory_panel: BAG_WINDOW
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
var _fire_left: TOUCH_BUTTON
var _crouch: TOUCH_BUTTON
var _roll: TOUCH_BUTTON
var _cards: Control
var _mini: Control
## Sol üstteki harita ve görev yazısı bu payla kamera deliğinden uzak durur.
var inset_left:= 0.0
var inset_right:= 0.0
var _touch_buttons: Array[Control] = []
var _message_time:= 0.0
var _inventory_paused:= false
var _pad_check:= 0.0
var _was_cinematic:= false
var _last_native_back_ms := -2000
var _last_pause_action_ms := -2000

func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS

	get_tree().quit_on_go_back = false
	player = get_tree().get_first_node_in_group("player")
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_root)
	broadcast_label = _label(_root, "", 17, Color("#f2c078"))
	broadcast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	broadcast_label.modulate.a = 0.85


	broadcast_label.text = ("EKİP %02d  •  " % (NetworkManager.roster.find(multiplayer.get_unique_id())+1) if NetworkManager.in_match else "ARINMA AKTİF  •  ") + YEARS.date_of(NetworkManager.chapter) + "  •  " + YEARS.map_name(NetworkManager.chapter)
	broadcast_label.add_theme_color_override("font_color", Color("#ff8a7a"))
	# Gecenin tarihi başta okunur, sonra ekrandan çekilir.
	var sonsun := broadcast_label.create_tween()
	sonsun.tween_interval(22.0)
	sonsun.tween_property(broadcast_label, "self_modulate:a", 0.0, 2.0)
	message_label = _label(_root, "", 19, Color("#ffd58a"))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	message_label.modulate.a = 0.0

	_mini = preload("res://scripts/mini_harita.gd").new()
	_root.add_child(_mini)
	_cards = preload("res://scripts/silah_karti.gd").new()
	_root.add_child(_cards)
	_cards.chosen.connect(_on_card)
	_bat = _make_button("bat", "use_bat")
	_bat.repeat = true
	_gun = _make_button("fire", "")
	_fire_left = _make_button("fire", "")
	for trigger in [_gun, _fire_left]:
		trigger.fire = true
		trigger.drag_look = true
		trigger.triggered.connect(_fire.bind(true))
		trigger.held.connect(_fire.bind(false))
	_crouch = _make_button("crouch", "toggle_crouch")
	_roll = _make_button("roll", "roll")
	_aim = _make_button("focus", "toggle_focus")
	_scan = _make_button("scan", "scan_area")
	_reload = _make_button("reload", "reload")
	_molotov = _make_button("molotov", "throw_molotov")
	_light = _make_button("flashlight", "toggle_flashlight")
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


func _make_button(icon_name: String, method_name: String) -> TOUCH_BUTTON:
	var button: TOUCH_BUTTON = TOUCH_BUTTON.new()
	button.icon = icon_name
	if method_name != "":
		button.triggered.connect(_call_player.bind(method_name))
	_root.add_child(button)
	_touch_buttons.append(button)
	return button

## Telefonun kamera deliği ve yuvarlak köşeleri.
func _update_insets(view: Vector2) -> void:
	inset_left = 0.0
	inset_right = 0.0
	if not OS.has_feature("mobile"):
		return
	var window:= Vector2(DisplayServer.window_get_size())
	if window.x <= 0.0:
		return
	var safe:= Rect2(DisplayServer.get_display_safe_area())
	inset_left = clampf(safe.position.x / window.x * view.x, 0.0, 64.0)
	inset_right = clampf((window.x - safe.end.x) / window.x * view.x, 0.0, 64.0)

func _layout_hud() -> void:
	var view:= _root.size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	_update_insets(view)
	var margin:= clampf(view.y * 0.03, 14.0, 26.0)
	var s:= clampf(view.y / 720.0, 0.8, 1.25)
	# Sağ alt köşe: baş parmağın yayı üstünde ateş, çevresinde öbürleri.
	var c:= Vector2(view.x - margin - inset_right, view.y - margin)
	_gun.place(c + Vector2(-128, -132) * s, 60.0 * s)
	_aim.place(c + Vector2(-50, -248) * s, 38.0 * s)
	_crouch.place(c + Vector2(-38, -44) * s, 35.0 * s)
	_roll.place(c + Vector2(-138, -28) * s, 33.0 * s)
	_reload.place(c + Vector2(-230, -66) * s, 32.0 * s)
	_bat.place(c + Vector2(-242, -158) * s, 36.0 * s)
	_molotov.place(c + Vector2(-164, -244) * s, 34.0 * s)
	_medkit.place(c + Vector2(-254, -246) * s, 32.0 * s)
	_scan.place(c + Vector2(-34, -334) * s, 29.0 * s)
	_light.place(c + Vector2(-112, -328) * s, 29.0 * s)
	_fire_left.place(Vector2(margin + inset_left + 48.0 * s, view.y * 0.47), 41.0 * s)
	_search.place(Vector2(view.x * 0.5 + 118.0 * s, view.y * 0.6), 37.0 * s)
	var top:= margin + 22.0 * s
	_pause.place(Vector2(c.x - 24.0 * s, top), 25.0 * s)
	_bag.place(Vector2(c.x - 86.0 * s, top), 25.0 * s)
	broadcast_label.position = Vector2(c.x - 120.0 * s - 460.0, top - 13.0)
	broadcast_label.size = Vector2(460, 26)
	_mini.setup(84.0 * s)
	_mini.position = Vector2(margin + inset_left, margin)
	_cards.position = Vector2(view.x * 0.5 - _cards.size.x * 0.5, view.y - 112.0)
	message_label.position = Vector2(margin + inset_left + 190.0 * s, margin + 58.0 * s)
	message_label.size = Vector2(460, 26)
	inventory_panel.position = (view - inventory_panel.size) * 0.5

func _on_card(slot: int) -> void:
	_call_player("equip_slot", slot)

func _fire(pressed: bool) -> void:
	_call_player("fire", pressed)

func _on_broadcast_changed(message: String, urgent: bool) -> void:
	if is_instance_valid(broadcast_label):
		broadcast_label.text = message
		if urgent:
			broadcast_label.self_modulate.a = 1.0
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
	inventory_panel = BAG_WINDOW.new()
	inventory_panel.visible = false
	root.add_child(inventory_panel)
	inventory_panel.craft.connect(_craft)
	inventory_panel.closed.connect(_toggle_inventory)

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
	if not is_instance_valid(player) or not is_instance_valid(inventory_panel) or not inventory_panel.visible:
		return
	var bag:= player.get_node_or_null("InventoryManager")
	if is_instance_valid(bag):
		inventory_panel.refresh(bag)
		inventory_panel.reset_size()
		inventory_panel.position = (_root.size - inventory_panel.size) * 0.5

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

func _menu_button(title: String, action: Callable, kind:= "celik", icon:= "") -> Button:
	var button:= Button.new()
	button.text = title
	button.custom_minimum_size.y = 58
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	UI.style(button, kind)
	if icon != "":
		UI.set_icon(button, icon, 26)
	return button

func _call_player(method_name: String, value = null) -> void:
	if is_instance_valid(player) and not player.controls_locked and player.has_method(method_name):
		if value == null:
			player.call(method_name)
		else:
			player.call(method_name, value)

func set_health(_value: float, _maximum: float) -> void:

	pass


func show_message(value: String) -> void:
	if not is_instance_valid(message_label):
		return
	message_label.text = value
	_message_time = 1.9

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit_on_go_back = false
		var now := Time.get_ticks_msec()
		if OS.has_feature("android") and (now - _last_native_back_ms < 650 or now - _last_pause_action_ms < 650):
			_last_native_back_ms = now
			return
		_last_native_back_ms = now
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
	touch_mode = not has_gamepad() and not LocalGamepad.active
	var cinematic:= _in_cinematic()
	for button in _touch_buttons:
		if is_instance_valid(button) and button != _search:
			button.visible = touch_mode and not cinematic and (button != _fire_left or MobileInputManager.left_trigger)
	var joystick:= get_node_or_null("MobileControls") as CanvasItem
	if joystick != null:
		joystick.visible = touch_mode and not cinematic

	var overlay:= get_node_or_null("StatusOverlay") as CanvasItem
	if overlay != null:
		overlay.visible = not cinematic and not LocalGamepad.active
	if is_instance_valid(broadcast_label):
		broadcast_label.visible = not cinematic and not LocalGamepad.active
	if is_instance_valid(_mini):
		_mini.visible = not cinematic and not LocalGamepad.active
		_cards.visible = not cinematic and not LocalGamepad.active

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
	if LocalGamepad.active:
		var paused_by := LocalGamepad.take_any("pause_game")
		if paused_by > 0:
			if _inventory_paused:
				_toggle_inventory()
			else:
				toggle_pause()
		elif menu_open and LocalGamepad.take_any("reload") > 0:
			if is_instance_valid(pause_panel) and pause_panel.visible:
				toggle_pause()
			elif _inventory_paused:
				_toggle_inventory()
		var bag_slot := LocalGamepad.take_any("toggle_inventory")
		if bag_slot > 0 and not (is_instance_valid(pause_panel) and pause_panel.visible):
			if not _inventory_paused and is_instance_valid(LocalGamepad.actor(bag_slot)):
				player = LocalGamepad.actor(bag_slot)
			_toggle_inventory()
		if is_instance_valid(inventory_panel) and inventory_panel.visible:
			_refresh_inventory()
		elif is_instance_valid(LocalGamepad.actor(1)):
			player = LocalGamepad.actor(1)
		return
	if Input.is_action_just_pressed("pause_game"):
		if not OS.has_feature("android") or Time.get_ticks_msec() - _last_native_back_ms >= 650:
			_last_pause_action_ms = Time.get_ticks_msec()
			if _inventory_paused:
				_toggle_inventory()
			else:
				toggle_pause()
	elif Input.is_action_just_pressed("ui_cancel"):
		if not OS.has_feature("android") or Time.get_ticks_msec() - _last_native_back_ms >= 650:
			_last_pause_action_ms = Time.get_ticks_msec()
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
	if LocalGamepad.active:
		return
	if not is_instance_valid(player) or not is_instance_valid(_bat):
		return
	var bag:= player.get_node_or_null("InventoryManager")
	var molotovs:= 0
	var kits:= 0
	if is_instance_valid(bag):
		molotovs = int(bag.inventory.get("molotov", 0))
		kits = int(bag.inventory.get("first_aid", 0))
	var state: Array = player.ammo_state(player.weapon_slot)
	_aim.refresh("", false, -1.0, player.focused)
	var wait:= ceilf(player.scan_wait)
	_scan.refresh(str(int(wait)) if wait > 0 else "", wait > 0, 1.0 - player.scan_wait / player.SCAN_COOLDOWN if wait > 0 else -1.0)
	var empty: bool = int(state[0]) <= 0 and int(state[2]) <= 0
	_gun.refresh("", empty, float(state[3]))
	_fire_left.refresh("", empty, float(state[3]))
	_reload.refresh("", int(state[0]) >= int(state[1]) or int(state[2]) <= 0 or float(state[3]) >= 0.0)
	_molotov.refresh(str(molotovs), molotovs <= 0)
	_medkit.refresh(str(kits), kits <= 0)
	_light.refresh("", false, -1.0, bool(player.get("flashlight_on")))
	_bat.refresh("", float(player.get("bat_durability")) <= 0.0)
	_crouch.set_icon("stand" if player.crouched else "crouch")
	_crouch.refresh("", false, -1.0, player.crouched)
	_roll.refresh("", float(player.stamina) < float(player.ROLL_COST))
	if MobileInputManager.auto_fire and touch_mode and not get_tree().paused and not _was_cinematic:
		var director:= get_tree().get_first_node_in_group("director")
		if is_instance_valid(director) and is_instance_valid(director._battle) and director._battle.on_enemy():
			_fire(true)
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
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", UI.panel(34, 26))
	center.add_child(panel)

	var column:= VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	column.add_child(UI.text("EKİP OYUNU DEVAM EDİYOR" if NetworkManager.in_match else "OYUN DURAKLATILDI", 34, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER, false))
	column.add_child(UI.text("%s   •   %s" % [YEARS.date_of(NetworkManager.chapter), YEARS.map_name(NetworkManager.chapter)], 18, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false))

	resume_button = _menu_button("OYUNA DEVAM ET", toggle_pause, "kizil", "oynat")
	resume_button.custom_minimum_size.y = 78
	UI.style(resume_button, "kizil", 30)
	column.add_child(resume_button)
	var tools:= HBoxContainer.new()
	tools.add_theme_constant_override("separation", 14)
	column.add_child(tools)
	tools.add_child(_menu_button("ÇANTA", _toggle_inventory, "celik", "canta"))
	tools.add_child(_menu_button("CEPHANELİK", _open_store, "celik", "ates"))
	_pause_column = column

	var save_row:= HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 14)
	column.add_child(save_row)
	save_row.visible = not NetworkManager.in_match
	save_row.add_child(_menu_button("KAYDET", _save_game, "celik", "onay"))
	save_row.add_child(_menu_button("YÜKLE", _load_game, "celik", "sarjor"))

	var sense:= HBoxContainer.new()
	sense.add_theme_constant_override("separation", 14)
	column.add_child(sense)
	sense.add_child(UI.Rozet.new("parmak", "", false, 46.0))
	sense.add_child(UI.text("Kamera", 20, UI.INK, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	sensitivity_slider = UI.slider(0.001, 0.015, 0.0005, 0.005)
	var manager:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(manager):
		sensitivity_slider.value = manager.touch_sensitivity
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	sense.add_child(sensitivity_slider)

	column.add_child(_menu_button("ANA MENÜ", _return_to_menu, "celik", "cikis"))

	var help:= UI.text("KOL  •  Sol çubuk: yürü (L3 koş)  •  Sağ çubuk: bak, bas: nişan  •  RT: ateş  •  LT / X: sopa  •  B: doldur\nRB: molotof  •  A: ara  •  Y: çanta  •  ◄: silah değiştir  •  ►: tara  •  ▼: ilk yardım  •  ▲: fener  •  SELECT: eğil", 15, UI.FAINT, false, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(help)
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
	if LocalGamepad.active:
		LocalGamepad.clear_inputs()
		get_tree().paused = locked
		return
	if NetworkManager.in_match:
		player.controls_locked = locked
		MobileInputManager.move_vector = Vector2.ZERO
	else:
		get_tree().paused = locked

func _return_to_menu() -> void:
	if LocalGamepad.active:
		LocalGamepad.stop()
		NetworkManager.close_session(false)
	elif NetworkManager.in_match:
		NetworkManager.close_session(false)
	else:
		SaveManager.save_game()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")

const STORE:= preload("res://scripts/field_store.gd")
const UI:= preload("res://scripts/arayuz.gd")
var _store: ScrollContainer
var _pause_column: VBoxContainer

func _open_store() -> void:
	_pause_column.hide()
	_store = ScrollContainer.new()
	_store.custom_minimum_size = Vector2(minf(get_viewport().get_visible_rect().size.x - 160, 1060), minf(get_viewport().get_visible_rect().size.y - 96, 490))
	_store.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
