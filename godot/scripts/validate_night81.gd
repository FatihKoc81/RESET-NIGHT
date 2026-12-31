extends SceneTree
## Run with RN_TEST=1 and an empty XDG_DATA_HOME. Uses the real solo scene.
const Years := preload("res://scripts/purge_years.gd")
var failures := 0

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists(Years.RECORDS):
		quit(2)
		return
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	var stick = load("res://scripts/mobile_controls.gd")
	check(stick.stick_vector(Vector2(3, 4)) == Vector2.ZERO, "Stick drift")
	check(stick.stick_vector(Vector2.RIGHT * 70) == Vector2.RIGHT, "Full motion")
	check(is_equal_approx(stick.stick_vector(Vector2.UP * 61.6).length(), 0.88), "Sprint")
	var profile := root.get_node("PlayerProfile")
	var input := root.get_node("MobileInputManager")
	input._event_pad = 7
	input._event_look = Vector2(0.5, 0)
	input._notification(Node.NOTIFICATION_PAUSED)
	check(input._event_pad == 7 and input._event_look == Vector2.ZERO, "Pause keeps event pad")
	input._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(input._event_pad == -1, "Focus out clears event pad")
	for attempt in range(2):
		paused = false
		root.get_node("SaveManager")._busy = false
		change_scene_to_file("res://scenes/Main3D.tscn")
		await scene_changed
		for frame in range(6):
			await process_frame
		var d := get_first_node_in_group("director")
		var player := get_first_node_in_group("player") as Node3D
		d.skip_intro()
		check(d._first_night == (attempt == 0), "Tutorial replay")
		var yaw := player.rotation.y
		input.look_by(Vector2(32, 0))
		input.finish_drag()
		check(input._pending_look == Vector2.ZERO and player.rotation.y < yaw, "Camera stop")
		d._update_objective()
		var lights := 0
		for marker in d._beacons.values():
			lights += int(marker.get_node("Glow").visible)
		check(lights == 1, "Exactly one lit cache")
		check(d._lit_cache.global_position == d.get_objective_position(), "Matching navigation")
		d.wave = 2
		d.wave_active = true
		check(d._cleared_waves() == 1, "Active wave")
		d.wave_active = false
		check(d._cleared_waves() == 2, "Intermission")
		d.kills = d._star_kills()
		player.health = player.max_health * 0.5
		d.wave = d.plan.waves.size()
		d.caches_found = 3
		d._end(true)
		check(Years.stars_of(1) == 3, "Star record")
		var expected := 1000 + 3 * 120 + int(d.wave) * 150 + (300 if attempt == 0 else 0)
		check(profile.last_rewards.credits == expected, "First clear / repeat reward")
	paused = false
	current_scene.queue_free()
	for frame in range(8):
		await process_frame
	print("NIGHT81 failures=", failures)
	quit(0 if failures == 0 else 1)
