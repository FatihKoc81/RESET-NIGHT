extends SceneTree
## Automated device-ID test using real Godot InputEventJoypad* events, not fake avatar motion.
var failures := 0
func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")
func check(ok: bool, text: String) -> void:
	if ok:
		print("PASS GAMEPAD PLUS ", text)
	else:
		failures += 1
		push_error("FAIL GAMEPAD PLUS " + text)
func frames(n: int) -> void:
	for i in range(n):
		await process_frame
func button(device: int, index: int, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = index
	e.pressed = pressed
	Input.parse_input_event(e)
func axis(device: int, index: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)
func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()
func _run() -> void:
	var gp := root.get_node("LocalGamepad")
	gp.begin_join()
	axis(7, JOY_AXIS_LEFT_X, 0.16)
	await frames(18)
	check(gp.ready_count() == 0, "small raw stick drift cannot join")
	axis(7, JOY_AXIS_TRIGGER_LEFT, 1.0)
	await frames(18)
	check(gp.ready_count() == 0, "default or pressed trigger cannot accidentally claim seat")
	axis(7, JOY_AXIS_TRIGGER_LEFT, 0.0)
	axis(7, JOY_AXIS_LEFT_X, 0.85)
	await frames(2)
	axis(7, JOY_AXIS_LEFT_X, 0.0)
	await frames(18)
	check(gp.ready_count() == 0, "transient axis noise cannot claim seat")
	axis(7, JOY_AXIS_LEFT_X, 0.9)
	await frames(18)
	axis(7, JOY_AXIS_LEFT_X, 0.0)
	check(gp.ready_count() == 1 and gp.seats[0] == 7, "deliberate analog joins even before connection callback")
	button(7, JOY_BUTTON_START, true)
	await frames(2)
	button(7, JOY_BUTTON_START, false)
	check(gp.ready_count() == 1, "generic buttons on same device cannot claim second seat")
	button(8, JOY_BUTTON_X, true)
	await frames(2)
	button(8, JOY_BUTTON_X, false)
	check(gp.ready_count() == 2 and gp.seats == [7,8], "distinct generic PS-style button joins without registry callback")
	check(gp.detected_count() == 2 and gp.diagnostic_text().contains("Algılanan ayrı kol: 2"), "actual detected identity count and input diagnosis")
	gp._joy_change(7,false)
	gp._joy_change(8,false)
	gp.stop()
	gp._joy_change(0, true)
	gp._joy_change(5, true)
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(6)
	var menu := current_scene
	var home_entry := menu.find_child("gamepadPlus",true,false)
	check(home_entry == null, "Gamepad Plus absent from home/start layout")
	var settings := menu.find_child("settings",true,false) as Button
	check(settings != null and settings.is_visible_in_tree(), "existing settings entry remains visible")
	if settings == null:
		quit(3)
		return
	settings.pressed.emit()
	await frames(3)
	var entry := menu.find_child("gamepadPlus",true,false) as Button
	check(entry != null and entry.text == "Gamepad Plus" and entry.is_visible_in_tree(), "Gamepad Plus exclusively in settings")
	if entry == null:
		quit(3)
		return
	entry.pressed.emit()
	await frames(3)
	menu._back_action.call()
	await frames(3)
	entry = menu.find_child("gamepadPlus",true,false) as Button
	check(entry != null and entry.is_visible_in_tree() and not gp.joining, "pairing back returns to settings and resets seats")
	if entry == null:
		quit(3)
		return
	entry.pressed.emit()
	await frames(3)
	check(menu._gamepad_continue.disabled, "start disabled before separate join")
	button(0, JOY_BUTTON_A, true)
	await frames(2)
	button(0, JOY_BUTTON_A, false)
	await frames(2)
	button(0, JOY_BUTTON_A, true)
	await frames(2)
	button(0, JOY_BUTTON_A, false)
	check(gp.ready_count() == 1 and gp.seats == [0,-1], "same HID cannot claim two seats")
	button(5, JOY_BUTTON_A, true)
	await frames(2)
	button(5, JOY_BUTTON_A, false)
	check(gp.ready_count() == 2 and gp.seats == [0,5] and not menu._gamepad_continue.disabled, "two distinct IDs join and enable briefing")
	menu._gamepad_continue.pressed.emit()
	await frames(4)
	check(menu._focus is Button and menu._focus.text == "GÖREVE BAŞLA", "normal mission briefing preserved")
	menu._focus.pressed.emit()
	await scene_changed
	await frames(12)
	var round_node := current_scene.get_node_or_null("LocalGamepadRound")
	var p1: Node3D = gp.actor(1)
	var p2: Node3D = gp.actor(2)
	check(round_node != null and p1 != null and p2 != null and p1 != p2 and gp.active, "two actual players in real game scene")
	if p1 == null or p2 == null or round_node == null:
		quit(4)
		return
	var d := get_first_node_in_group("director")
	d.skip_intro()
	await frames(8)
	check(round_node.views.size() == 2 and round_node.cameras[0] != round_node.cameras[1] and round_node.views[0].world_3d == round_node.views[1].world_3d, "independent live cameras share one world")
	var a1 := p1.global_position
	var a2 := p2.global_position
	axis(0, JOY_AXIS_LEFT_Y, 0.08)
	await frames(12)
	check(flat_dist(a1,p1.global_position) < 0.1, "deadzone blocks tiny drift")
	axis(0, JOY_AXIS_LEFT_Y, -1.0)
	await frames(40)
	axis(0, JOY_AXIS_LEFT_Y, 0.0)
	await frames(12)
	var b1 := p1.global_position
	var b2 := p2.global_position
	check(flat_dist(a1,b1) > 0.6 and flat_dist(a2,b2) < 0.25, "P1 analog moves only P1")
	axis(5, JOY_AXIS_LEFT_X, -1.0)
	await frames(35)
	axis(5, JOY_AXIS_LEFT_X, 0.0)
	await frames(12)
	var c1 := p1.global_position
	var c2 := p2.global_position
	check(flat_dist(b2,c2) > 0.5 and flat_dist(b1,c1) < 0.25, "P2 analog moves only P2")
	axis(0, JOY_AXIS_LEFT_X, 1.0)
	axis(5, JOY_AXIS_LEFT_Y, -1.0)
	await frames(30)
	axis(0, JOY_AXIS_LEFT_X, 0.0)
	axis(5, JOY_AXIS_LEFT_Y, 0.0)
	await frames(10)
	check(flat_dist(c1,p1.global_position)>0.3 and flat_dist(c2,p2.global_position)>0.3, "both pads move simultaneously")
	var y1 := p1.rotation.y
	var y2 := p2.rotation.y
	axis(5, JOY_AXIS_RIGHT_X, 0.9)
	await frames(22)
	axis(5, JOY_AXIS_RIGHT_X, 0)
	await frames(4)
	check(absf(p1.rotation.y-y1)<0.01 and absf(p2.rotation.y-y2)>0.2, "P2 right stick turns only own camera")
	var vert1: float = (-p1.camera.global_basis.z).y
	var vert2: float = (-p2.camera.global_basis.z).y
	axis(5, JOY_AXIS_RIGHT_Y, -0.9)
	await frames(20)
	axis(5, JOY_AXIS_RIGHT_Y, 0.0)
	await frames(4)
	var up2: float = (-p2.camera.global_basis.z).y
	check(up2 > vert2 + 0.15 and absf((-p1.camera.global_basis.z).y - vert1) < 0.02, "P2 right stick up looks genuinely up, only its camera")
	axis(5, JOY_AXIS_RIGHT_Y, 0.9)
	await frames(40)
	axis(5, JOY_AXIS_RIGHT_Y, 0.0)
	await frames(4)
	check((-p2.camera.global_basis.z).y < up2 - 0.25 and absf((-p1.camera.global_basis.z).y - vert1) < 0.02, "P2 right stick down looks genuinely down, only its camera")

	var box := get_nodes_in_group("loot_containers")[0] as Node3D
	p1.global_position = Vector3(-8,0.2,-2)
	p2.global_position = box.global_position + Vector3(2.4,0.2,0)
	var a1_ammo := int(p1.shotgun_reserve)
	var a2_ammo := int(p2.shotgun_reserve)
	button(5,JOY_BUTTON_A,true)
	await frames(3)
	button(5,JOY_BUTTON_A,false)
	check(box.searching and box._seeker==p2, "P2 real interaction selects P2 as seeker")
	await frames(145)
	check(box.searched and p2.shotgun_reserve > a2_ammo and p1.shotgun_reserve == a1_ammo, "P2 loot goes to actual interacting player")
	button(5,JOY_BUTTON_START,true)
	await frames(4)
	button(5,JOY_BUTTON_START,false)
	check(paused,"P2 Start pauses both")
	button(0,JOY_BUTTON_START,true)
	await frames(4)
	button(0,JOY_BUTTON_START,false)
	check(not paused,"P1 Start resumes both")
	axis(5,JOY_AXIS_LEFT_X,1.0)
	await frames(5)
	gp._joy_change(5,false)
	await frames(6)
	check(gp.ready_count()==1 and gp.move(2)==Vector2.ZERO and paused,"disconnect clears hold and pauses safely")
	gp._joy_change(6,true)
	axis(6, JOY_AXIS_LEFT_X, 0.85)
	await frames(18)
	axis(6, JOY_AXIS_LEFT_X, 0.0)
	await frames(4)
	check(gp.seats==[0,6] and gp.ready_count()==2 and not paused and gp.move(2)==Vector2.ZERO,"new device claims vacant slot and resumes neutral")
	check(not root.get_node("SaveManager").save_game(),"same-device round cannot overwrite solo checkpoint")
	var h := get_first_node_in_group("hud")
	h._return_to_menu()
	await scene_changed
	await frames(4)
	check(not gp.active and gp.actors.is_empty() and not root.disable_3d and current_scene.scene_file_path.ends_with("MainMenu3D.tscn"),"menu exit cleans split viewport and local devices")
	print("GAMEPAD PLUS RESULT failures=",failures)
	quit(failures)

