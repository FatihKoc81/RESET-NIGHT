extends SceneTree
const Quality := preload("res://scripts/graphics_quality.gd")
var failures := 0

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS GRAPHICS/PAD ", label)
	else:
		failures += 1
		push_error("FAIL GRAPHICS/PAD " + label)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func axis(index: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 17
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	e = InputEventKey.new()
	e.keycode = code
	e.pressed = false
	Input.parse_input_event(e)
	await frames(2)

func _run() -> void:
	check(Quality.quality() == Quality.LOW, "missing config defaults LOW")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(8)
	var menu := current_scene
	check(is_equal_approx(menu._world_view.scaling_3d_scale, 0.60), "real home viewport starts LOW")
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "start", "TV starts on Play focus")
	for i in range(5):
		await key(KEY_UP)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "settings", "five D-pad/arrow moves reach Settings")
	await key(KEY_ENTER)
	await frames(5)
	var low := menu.find_child("graphicsQuality0", true, false) as Button
	var medium := menu.find_child("graphicsQuality1", true, false) as Button
	var high := menu.find_child("graphicsQuality2", true, false) as Button
	var selection := menu.find_child("graphicsSelection", true, false) as Label
	check(low != null and medium != null and high != null and selection != null and SelectionTest(selection, "Düşük"), "real settings graphics choices with selected LOW")
	if low == null or medium == null or high == null or selection == null:
		quit(3)
		return
	# Directional focus and activation, no coordinate taps.
	check(root.gui_get_focus_owner() == low, "settings focus is selected LOW")
	await key(KEY_RIGHT)
	await key(KEY_ENTER)
	check(Quality.quality() == Quality.MEDIUM and SelectionTest(selection, "Orta") and is_equal_approx(menu._world_view.scaling_3d_scale, 0.8), "D-pad selects and applies MEDIUM")
	await key(KEY_RIGHT)
	await key(KEY_ENTER)
	check(Quality.quality() == Quality.HIGH and SelectionTest(selection, "Yüksek") and is_equal_approx(menu._world_view.scaling_3d_scale, 1.0) and menu._world_view.msaa_3d == Viewport.MSAA_2X, "D-pad selects and applies HIGH")
	await key(KEY_UP)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "pageBack", "explicit UP from selected HIGH reaches GERİ")
	await key(KEY_ENTER)
	await frames(4)
	menu.find_child("settings", true, false).pressed.emit()
	await frames(4)
	selection = menu.find_child("graphicsSelection", true, false) as Label
	check(Quality.quality() == Quality.HIGH and SelectionTest(selection, "Yüksek"), "leaving and reopening settings preserves choice")
	await key(KEY_LEFT)
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	check(Quality.quality() == Quality.LOW, "D-pad can return HIGH to LOW")
	await key(KEY_UP)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "pageBack", "explicit UP from changed LOW reaches GERİ")
	await key(KEY_ENTER)
	await frames(3)
	check(menu._home.visible, "visible GERİ actually returns Home")
	menu.find_child("settings", true, false).pressed.emit()
	await frames(4)
	# System window Back is handled directly, not a launcher exit.
	menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(menu._home.visible and not quit_on_go_back, "window Back returns Settings to Home without quitting")
	# Restore High and launch solo to exercise saved preset through the game.
	menu.find_child("settings", true, false).pressed.emit()
	await frames(3)
	menu.find_child("graphicsQuality2", true, false).pressed.emit()
	await frames(3)
	# Actual game scene through the resident menu's normal solo start button.
	await key(KEY_ESCAPE)
	await frames(4)
	menu.find_child("start", true, false).pressed.emit()
	await frames(4)
	menu._focus.pressed.emit()
	await scene_changed
	await frames(12)
	var director := get_first_node_in_group("director")
	director.skip_intro()
	await frames(8)
	var player := get_first_node_in_group("player") as Node3D
	var manager := root.get_node("MobileInputManager")
	check(player != null and is_equal_approx(root.scaling_3d_scale, 1.0), "persisted HIGH applied in actual solo game scene")
	if player == null:
		quit(4)
		return
	var camera: Camera3D = player.camera
	var initial := (-camera.global_basis.z).y
	var yaw := player.rotation.y
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	await frames(18)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await frames(5)
	var up := (-camera.global_basis.z).y
	check(up > initial + 0.2 and absf(player.rotation.y - yaw) < 0.01, "signed negative Y moves actual camera UP without yaw")
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	await frames(34)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await frames(5)
	var down := (-camera.global_basis.z).y
	check(down < up - 0.3 and absf(player.rotation.y - yaw) < 0.01, "signed positive Y moves actual camera DOWN without yaw")
	axis(JOY_AXIS_RIGHT_Y, 0.06)
	await frames(16)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	check(absf((-camera.global_basis.z).y - down) < 0.02, "neutral and small drift hold pitch")
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await frames(18)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	await frames(5)
	check(angle_difference(yaw, player.rotation.y) < -0.2 and absf((-camera.global_basis.z).y - down) < 0.02, "right analog X preserves horizontal turning")
	manager.set_option("invert_pad_vertical", true)
	var inverted_start := (-camera.global_basis.z).y
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	await frames(18)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await frames(5)
	check((-camera.global_basis.z).y > inverted_start + 0.15, "optional inverted Y changes only Y for alternate controller mapping")
	manager.set_option("invert_pad_vertical", false)
	print("GRAPHICS/PAD RESULT failures=", failures)
	quit(0 if failures == 0 else 1)

func SelectionTest(label: Label, expected: String) -> bool:
	return label.text == "Seçili: " + expected
