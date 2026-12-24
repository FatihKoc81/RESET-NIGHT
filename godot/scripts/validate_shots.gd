extends SceneTree
## Yıl kartlarının resimleri ve gözle denetim kareleri (xvfb altında, gerçek çizimle).
## Kullanım: godot --script res://scripts/validate_shots.gd -- <klasör> <kart|ekran> <bölümler>
var out := ""

func _initialize() -> void:
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.9)
	print("SHOT ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	if args[1] == "ekran":
		await _screens()
	else:
		for c in args[2].split(","):
			await _night(int(c), args[1] == "kart")
	paused = false
	current_scene.queue_free()
	await frames(5)
	quit(0)

func _night(chapter: int, card: bool) -> void:
	var net := root.get_node("NetworkManager")
	paused = false
	net.chapter = chapter
	net.set_player_side("defense")
	Engine.set_meta("rn_anons_heard", true)
	root.get_node("SaveManager")._busy = true
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(6)
	var d := get_first_node_in_group("director")
	var p: Node3D = get_first_node_in_group("player")
	d.skip_intro()
	p.invulnerable = 99999.0
	var spawner := current_scene.get_node("EnemySpawner")
	spawner.timer = 99999.0
	seed(chapter)
	var kinds := ["walker", "runner", "gunner"]
	for row in [["shields", "shield"], ["throwers", "thrower"], ["snipers", "sniper"]]:
		if d.plan[row[0]].max() > 0:
			kinds.append(row[1])
	kinds.append("boss")
	if d.plan.bosses > 1:
		kinds.append("boss")
	var spots := [Vector3(-3.4, 0, 0), Vector3(3.6, 0, .6), Vector3(-5.6, 0, -2.6), Vector3(1.9, 0, 1.6), Vector3(5.9, 0, -2.2), Vector3(-1.7, 0, 1.2), Vector3(0.1, 0, -1.4), Vector3(2.6, 0, -2.4)]
	# Karakol kapısı ya da feribotun önü.
	var base := Vector3(0, .05, 10.5) if not d.harbor else Vector3(0, .05, -15.5)
	var face := PI if d.harbor else 0.0
	var eye := base + Vector3(-1.2, 1.9, 8.4)
	var look := base + Vector3(.2, 1.5, -3)
	for i in range(kinds.size()):
		var e: Node3D = spawner.spawn_one(kinds[i])
		if e == null:
			continue
		e.set_physics_process(false)
		e.global_position = base + spots[i % spots.size()]
		e.rotation.y = PI + randf_range(-.25, .25)
		if kinds[i] == "sniper":
			e.laser_to(eye + Vector3(.8, -.5, 0), false)
	for ally in get_nodes_in_group("allies"):
		ally.set_physics_process(false)
		ally.visible = not card
	var cam := Camera3D.new()
	cam.fov = 52
	current_scene.add_child(cam)
	cam.global_position = eye
	cam.look_at(look)
	if card:
		cam.make_current()
		p.visible = false
		for layer in current_scene.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		current_scene.get_node("HUD3D").visible = false
	else:
		p.global_position = base + Vector3(1.2, 0.1, 7.5)
		p.rotation.y = 0.0
		d.stage = 1
		d.caches_found = 3
	await create_timer(2.0).timeout
	var weather := current_scene.find_child("NightWeather", true, false)
	if weather != null and weather.kind == "storm":
		weather._flash = 0.85
		weather._next_flash = 60.0
	await shot(("yil-%02d" if card else "oyun-%02d") % chapter)
	if not card and chapter == 3:
		p.global_position = Vector3(0, .1, -9.5)
		p.rotation.y = 0.0
		for e in get_nodes_in_group("enemies"):
			e.queue_free()
		d._update_objective()
		d._update_relay()
		await create_timer(1.0).timeout
		await shot("jenerator")

func _screens() -> void:
	var records := ConfigFile.new()
	records.set_value("years", "open", 1)
	for c in [1, 2]:
		records.set_value("records", "chapter%d_done" % c, true)
		records.set_value("records", "chapter%d_stars" % c, 4 - c)
	records.set_value("records", "best_score", 9850)
	records.set_value("records", "harbor_score", 11240)
	records.save("user://records.cfg")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await create_timer(2.5).timeout
	await shot("menu-ana")
	current_scene._on_home_action("story")
	await create_timer(1.0).timeout
	await shot("menu-yillar")
	current_scene._years._strip.scroll_horizontal = 0
	await create_timer(.4).timeout
	await shot("menu-yillar-bas")
	current_scene._years._strip.scroll_horizontal = 99999
	await create_timer(.4).timeout
	await shot("menu-yillar-son")
	for c in [1, 3, 9]:
		current_scene._choose_chapter(c, "story")
		await create_timer(.5).timeout
		await shot("brifing-%02d" % c)
	# Bitiş ekranı.
	root.get_node("NetworkManager").chapter = 3
	Engine.set_meta("rn_anons_heard", true)
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(8)
	var d := get_first_node_in_group("director")
	d.skip_intro()
	d.kills = 40
	d.wave = 3
	d.caches_found = 3
	d.score = 9100
	d._end(true)
	await create_timer(1.0, true).timeout
	await shot("bitis")
