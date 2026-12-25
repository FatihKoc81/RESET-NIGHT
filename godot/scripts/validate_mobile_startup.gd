extends SceneTree
## Mobil yükleme yolu: başlık atlanır, menü ilk karede görünür, arka plan tamamlanır,
## alt sayfada dekor durur ve oyun kaynakları hazır hale gelir.
func _initialize() -> void:
	call_deferred("_run")

func _until_menu(deadline: int) -> bool:
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.name == "MainMenu3D":
			return true
		await process_frame
	return false

func _run() -> void:
	if OS.get_environment("RN_TEST_MOBILE") != "1" or int(ProjectSettings.get_setting("display/window/handheld/orientation")) != 4:
		push_error("Mobile test configuration invalid")
		quit(1)
		return
	change_scene_to_file("res://scenes/ui/OpeningCinematic.tscn")
	await scene_changed
	await process_frame
	current_scene._finish()
	var deadline := Time.get_ticks_msec() + 90000
	var reached: bool = await _until_menu(deadline)
	if not reached:
		push_error("Intro did not reach menu")
		quit(1)
		return
	var menu := current_scene
	if not menu._home.visible or menu._world.stretch_shrink != 2:
		push_error("Menu not responsive or mobile decoration not scaled")
		quit(1)
		return
	while not menu._world_ready and Time.get_ticks_msec() < deadline:
		await process_frame
	if not menu._world_ready:
		push_error("Mobile staged background did not load")
		quit(1)
		return
	menu._show_settings()
	await process_frame
	if menu._outpost.process_mode != Node.PROCESS_MODE_DISABLED:
		push_error("Background still animates off home page")
		quit(1)
		return
	menu._show_home()
	await process_frame
	if menu._outpost.process_mode != Node.PROCESS_MODE_INHERIT:
		push_error("Background did not resume")
		quit(1)
		return
	var packed: PackedScene = await menu._warm_game(1)
	if packed == null:
		push_error("Game warmup failed")
		quit(1)
		return
	var human := preload("res://scripts/human_model.gd")
	for path in human.warm_paths():
		if not human.has_warm_scene(path):
			push_error("Missing warm resource: " + path)
			quit(1)
			return
	print("MOBILE STARTUP PASSED: intro skip, staged menu, background pause/resume, threaded game and character assets")
	quit(0)
