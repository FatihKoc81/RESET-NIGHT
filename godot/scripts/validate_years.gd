extends SceneTree
## Yıl sistemi denetimi: takvim, artan zorluk, kilitler, yeni görevler, iki lider, kayıt.
## RN_TEST=1 ve ayrı XDG_DATA_HOME ister.
const YEARS := preload("res://scripts/purge_years.gd")
var errors := 0
var d: Node
var p: Node3D
var spawner: Node
var net: Node

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		errors += 1
		push_error(why)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func start(chapter: int, side := "defense") -> void:
	paused = false
	net.chapter = chapter
	net.set_player_side(side)
	root.get_node("SaveManager")._busy = false
	change_scene_to_file("res://scenes/Main3D.tscn")
	await _ready_scene()

func _ready_scene() -> void:
	await scene_changed
	await frames(5)
	d = get_first_node_in_group("director")
	p = get_first_node_in_group("player")
	spawner = current_scene.get_node("EnemySpawner")
	spawner.timer = 9999.0
	p.invulnerable = 99999.0
	d.skip_intro()

func loot_all() -> void:
	for box in get_nodes_in_group("loot_containers"):
		box.searched = true
	d.tick(.3)
	d.tick(.3)

func clear_wave(expected: int) -> Dictionary:
	var kinds := {}
	var seen := 0
	for turn in range(400):
		await physics_frame
		for enemy in get_nodes_in_group("enemies"):
			if enemy.dead or not enemy.hunting:
				continue
			check(enemy.is_in_group("human_raiders"), "İnsan olmayan düşman")
			kinds[enemy.kind] = int(kinds.get(enemy.kind, 0)) + 1
			seen += 1
			enemy.take_damage(99999.0, true)
		if spawner.pending() == 0 and get_nodes_in_group("enemies").is_empty():
			break
	check(seen == expected, "%d kişi beklendi, %d geldi" % [expected, seen])
	d.tick(.3)
	return kinds

func _run() -> void:
	net = root.get_node("NetworkManager")
	check(YEARS.date_of(1) == "20 TEMMUZ 2025" and YEARS.date_of(2) == "20 TEMMUZ 2026" and YEARS.date_of(10) == "20 TEMMUZ 2034", "Takvim")
	var before := 0.0
	for chapter in range(1, YEARS.HARDEST + 1):
		var now := YEARS.load_of(chapter)
		print("YIL %d  yük %.1f  %s" % [YEARS.year_of(chapter), now, YEARS.plan(chapter).name])
		check(now > before * 1.02, "%d. bölüm öncekinden zor değil" % chapter)
		before = now
		var plan := YEARS.plan(chapter)
		for i in range(plan.waves.size()):
			check(plan.gunners[i] + plan.shields[i] + plan.throwers[i] + plan.snipers[i] <= plan.waves[i], "Dalga taştı")
	check(YEARS.open_until() == 1 and YEARS.is_open(1) and not YEARS.is_open(2), "İlk kilit")

	# 2025: baştan sona, sıradaki yıl açılır.
	await start(1)
	loot_all()
	for wave in range(3):
		d.tick(30.0)
		d.tick(.1)
		check(d.wave == wave + 1, "Dalga %d" % (wave + 1))
		await clear_wave(d.plan.waves[wave] + (1 if wave == 2 else 0))
	check(d.stage == 2, "Komuta noktası")
	p.global_position = d.extract_pos + Vector3.UP * .2
	d.tick(1.0)
	await clear_wave(d.plan.rush[0])
	for i in range(30):
		d.tick(1.0)
	check(d.won and d._next_button.visible and d._next_button.text.contains("20 TEMMUZ 2026"), "Sıradaki yıl düğmesi")
	await frames(3)
	check(YEARS.open_until() == 2 and YEARS.is_done(1) and YEARS.stars_of(1) == 3, "2026 açılmadı")
	d._next_button.pressed.emit()
	await _ready_scene()
	check(d.harbor and int(d.plan.chapter) == 2 and d.chapter_title.contains("2026"), "Sıradaki yıla geçiş")

	# 2027: karartma, jeneratör, kalkanlı.
	await start(3)
	var map := get_first_node_in_group("karakol_map")
	check(not map.powered and current_scene.find_child("Generator", true, false) != null, "Karartma")
	loot_all()
	d.tick(30.0)
	check(d.wave == 0, "Jeneratörden önce dalga geldi")
	check(d.get_objective_position() == d.TASKS["generator"]["pos"], "Jeneratör hedefi")
	p.global_position = d.TASKS["generator"]["pos"] + Vector3.UP * .2
	d.tick(4.0)
	d.tick(3.5)
	d._update_objective()
	check(map.powered and d.task_mask != 0, "Elektrik gelmedi")
	check(root.get_node("SaveManager").save_game(), "Kayıt")
	net.chapter = 1
	check(root.get_node("SaveManager").resume(), "Kayıttan devam")
	await _ready_scene()
	map = get_first_node_in_group("karakol_map")
	check(int(d.plan.chapter) == 3 and map.powered and d.task_mask != 0, "Görev kaydı")
	d.tick(30.0)
	d.tick(.1)
	check(d.wave == 1, "Karartma dalgası")
	var kinds: Dictionary = await clear_wave(d.plan.waves[0])
	check(kinds.has("shield"), "Kalkanlı yok")

	# Kalkan: önden mermi az, arkadan ve sopadan sonra tam.
	var guard: Node = spawner.spawn_one("shield")
	guard.set_physics_process(false)
	guard.global_position = Vector3(0, .1, 0)
	guard.rotation.y = 0.0
	var hp: float = guard.health
	guard.take_damage(10.0, true, Vector3(0, 0, -6))
	check(is_equal_approx(hp - guard.health, 2.2), "Kalkan önden")
	guard.take_damage(10.0, true, Vector3(0, 0, 6))
	check(is_equal_approx(hp - guard.health, 12.2), "Kalkan arkadan")
	guard.knockback(Vector3(0, 0, -1), 5.0)
	guard.take_damage(10.0, true, Vector3(0, 0, -6))
	check(is_equal_approx(hp - guard.health, 22.2), "Sopa kalkanı indirmedi")
	guard.queue_free()

	# Molotof: oyuncuyu yakar, atan tarafı yakmaz.
	p.invulnerable = 0.0
	p.global_position = Vector3(0, .1, 2)
	var life: float = p.health
	var bottle: Node = load("res://scenes/weapons/Molotov.tscn").instantiate()
	current_scene.add_child(bottle)
	bottle.global_position = Vector3(0, 1.7, -8)
	bottle.lob_at(Vector3(0, .2, 2), 6.0)
	for i in range(150):
		await physics_frame
	check(p.health < life and p.health > life - 30.0, "Molotof hasarı %.1f" % (life - p.health))
	p.invulnerable = 99999.0

	# 2029: yaralı nöbetçi time katılır.
	await start(5)
	loot_all()
	d.task_mask = 0
	d.wave = 2
	d.tick(30.0)
	check(d.wave == 2, "Yaralı beklenmedi")
	var team := get_nodes_in_group("allies").size()
	p.global_position = d.TASKS["wounded"]["pos"] + Vector3.UP * .2
	d.tick(6.5)
	d._update_objective()
	await frames(2)
	check(get_nodes_in_group("allies").size() == team + 1, "Nöbetçi katılmadı")

	# 2034: iki lider, iki son saldırı, fırtına.
	await start(10)
	check(current_scene.find_child("Rain", true, false) != null and not get_first_node_in_group("karakol_map").powered, "Fırtına ve karartma")
	loot_all()
	for relay in range(3):
		p.global_position = d.Harbor.RELAYS[relay] + Vector3.UP * .2
		d.tick(6.1)
		check(d.wave == relay + 1, "Pano %d" % (relay + 1))
		kinds = await clear_wave(d.plan.waves[relay] + (2 if relay == 2 else 0))
	check(int(kinds.get("boss", 0)) == 2 and d.boss_down and d.stage == 2, "İki lider")
	p.global_position = d.extract_pos + Vector3.UP * .2
	d.tick(.5)
	await clear_wave(d.plan.rush[0])
	for i in range(24):
		d.tick(1.0)
	check(d.rushes == 2, "İkinci saldırı")
	await clear_wave(d.plan.rush[1])
	for i in range(40):
		d.tick(1.0)
	check(d.won and YEARS.open_until() == 11, "2035 açılmadı")

	# Taarruz tarafı ve sonraki yıllar da açılır.
	await start(11, "attack")
	check(not d.harbor and d.plan.waves.size() == 4 and d.chapter_title.contains("2035"), "2035")
	await start(20, "attack")
	check(d.harbor, "2044")

	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(4)
	current_scene._on_home_action("story")
	await frames(4)
	check(current_scene._years.cards.size() == 12 and not current_scene._years.cards[11].disabled and current_scene._years.cards[12].disabled, "Yıl kartları")
	for chapter in [1, 5, 10, 11]:
		current_scene._choose_chapter(chapter, "story")
		await frames(2)
		check(current_scene._body.find_children("*", "Label", true, false).size() > 9, "Brifing %d" % chapter)
	if errors == 0:
		print("YEARS PASS | takvim, artan yük, kilit, jeneratör, kalkan, molotof, yaralı, iki lider, kayıt")
	paused = false
	current_scene.queue_free()
	await frames(8)
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for stream in root.find_children("*", kind, true, false):
			stream.stop()
	await create_timer(.6).timeout
	quit(1 if errors > 0 else 0)
