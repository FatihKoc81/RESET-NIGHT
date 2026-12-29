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
	if args[1] == "hat":
		await _radio_test()
	elif args[1] == "ekran":
		await _screens(int(args[2]))
	elif args[1] == "gez":
		for c in args[2].split(","):
			await _tour(int(c))
	elif args[1] == "bak":
		for c in args[2].split(","):
			await _bakis(int(c))
	elif args[1] == "savas":
		for c in args[2].split(","):
			await _battle(int(c))
	elif args[1] == "leke":
		await _blot()
	elif args[1] == "tani":
		await _probe(args[2])
	elif args[1] == "ayar":
		await _night(int(args[2]), false)
		await _tune(int(args[2]))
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
	var turn := 0.0
	var eye := Vector3(-1.2, 1.9, 8.4)
	var look := Vector3(.2, 1.5, -3)
	var fov := 52.0
	if card:
		# [düşmanlar, yer, bakış dönüşü, göz, bakılan nokta]: her yılın kendi karesi.
		var sets := {
			1: [["boss", "walker", "gunner"], Vector3(0, .05, 11.5), 0.0, Vector3(-.5, 1.0, 5.2), Vector3(.1, 1.75, 0)],
			2: [["boss", "gunner", "walker"], Vector3(0, .05, -19), 0.0, Vector3(.9, 1.0, 5.4), Vector3(-.1, 2.1, 0)],
			3: [["shield", "shield", "walker"], Vector3(0, .05, -12.5), 0.0, Vector3(-.6, 1.1, 5.0), Vector3(.1, 1.45, 0)],
			4: [["thrower", "runner", "thrower"], Vector3(-13, .05, -17), .5, Vector3(.5, .8, 4.8), Vector3(0, 2.0, 0)],
			5: [["boss", "shield", "walker", "thrower", "runner", "brute", "walker"], Vector3(0, .05, 9), PI, Vector3(1.4, 2.2, 6.6), Vector3(.5, 1.3, 0)],
			6: [["sniper", "gunner", "sniper"], Vector3(1.0, .05, -18.4), -.3, Vector3(-.4, .9, 4.6), Vector3(.1, 1.9, 0)],
			7: [["runner", "runner", "boss", "runner", "walker"], Vector3(0, .05, 14), PI, Vector3(1.0, 1.0, 5.6), Vector3(.4, 1.5, 0)],
			8: [["shield", "walker", "brute"], Vector3(-4, .05, 7.5), .35, Vector3(.4, .9, 4.8), Vector3(0, 1.6, 0)],
			9: [["boss", "boss", "shield"], Vector3(2, .05, -9.5), .1, Vector3(-.3, .9, 5.0), Vector3(.2, 1.8, 0)],
			10: [["boss", "boss", "sniper", "thrower"], Vector3(0, .05, -18.5), 0.0, Vector3(.2, .8, 5.4), Vector3(0, 2.2, 0)],
		}
		kinds = sets[chapter][0]
		base = sets[chapter][1]
		turn = sets[chapter][2]
		eye = sets[chapter][3]
		look = sets[chapter][4]
		fov = 39.0
		spots = [Vector3(0, 0, 0), Vector3(1.75, 0, -.7), Vector3(-1.8, 0, -.9), Vector3(3.2, 0, -2.2), Vector3(-3.3, 0, -2.4), Vector3(.9, 0, -2.8), Vector3(-1.0, 0, -3.1)]
	var frame := Transform3D(Basis(Vector3.UP, turn), base)
	eye = frame * eye
	look = frame * look
	for i in range(kinds.size()):
		var e: Node3D = spawner.spawn_one(kinds[i])
		if e == null:
			continue
		e.set_physics_process(false)
		e.global_position = frame * spots[i % spots.size()]
		e.rotation.y = turn + PI + randf_range(-.22, .22)
		if kinds[i] == "sniper" and not card:
			e.laser_to(eye + frame.basis * Vector3(1.4 if i > 0 else -1.2, -.3, -.6), false)
	if card:
		for row in [[Vector3(-2.6, 2.6, 3.2), Color(1.0, .52, .28), 5.0], [Vector3(2.8, 3.0, -2.6), Color(.45, .65, 1.0), 6.0]]:
			var lamp := OmniLight3D.new()
			lamp.light_color = row[1]
			lamp.light_energy = row[2]
			lamp.omni_range = 8.0
			lamp.light_cull_mask &= ~2
			current_scene.add_child(lamp)
			lamp.global_position = frame * (row[0] as Vector3)
	for ally in get_nodes_in_group("allies"):
		ally.set_physics_process(false)
		ally.visible = not card
	for barrier in current_scene.get_node("Barricades").get_children():
		barrier.visible = not card
	var cam := Camera3D.new()
	cam.fov = fov
	current_scene.add_child(cam)
	cam.global_position = eye
	cam.look_at(look)
	if card:
		cam.make_current()
		p.visible = false
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.offset = Vector2(9000, 0)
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
	if card and OS.get_cmdline_user_args()[1] != "kart":
		return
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

## Oyun kamerasından karşılaştırma kareleri: aynı yerler tools/harita/bak3.py ön izlemesinde ve rakip resimlerinin yanında kullanılır.
## [ad, oyuncu, bakış açısı, ekip [model, silah, x, z, açı], düşman [tür, x, z]]
const BAKIS := {
	false: [
		["kapi", Vector3(1.2, 0.1, -1.0), 0.0, [["swat", "tufek", 4.3, 1.5, -6.0], ["defender_f", "pistol", -3.6, 2.4, 8.0]], [["walker", -0.6, 9.4], ["gunner", 2.6, 14.6], ["walker", -2.6, 12.6]]],
		["avlu", Vector3(3.4, 0.1, 5.6), 205.0, [["defender_f", "tufek", 0.4, 4.0, 215.0]], [["walker", -6.4, -8.4], ["gunner", -1.2, -11.6]]],
		["cadde", Vector3(-9.0, 0.1, 27.0), 95.0, [["swat", "tufek", -7.0, 29.0, 95.0]], [["walker", 4.4, 26.4], ["runner", 8.0, 23.0], ["gunner", 12.0, 28.4]]],
		["kapi-dis", Vector3(1.0, 0.1, 27.5), 188.0, [["swat", "tufek", 3.6, 25.4, 185.0]], [["walker", -0.8, 18.8], ["gunner", 1.6, 9.0]]],
	],
	true: [
		["rihtim", Vector3(0, 0.1, 10.0), 180.0, [["swat", "tufek", 2.6, 7.6, 176.0]], [["walker", -1.4, -4.0], ["gunner", 3.0, -8.0]]],
		["vinc", Vector3(-6.0, 0.1, 2.0), 120.0, [["defender_f", "tufek", -3.6, 2.4, 122.0]], [["walker", 4.0, -4.0], ["runner", 6.0, -2.0]]],
		["konteyner", Vector3(-14.0, 0.1, 18.0), 60.0, [["swat", "tufek", -11.6, 18.0, 64.0]], [["walker", -3.0, 24.0], ["gunner", 2.0, 26.0]]],
	],
}

func _bakis(chapter: int) -> void:
	await _night(chapter, false)
	var d := get_first_node_in_group("director")
	var p: CharacterBody3D = get_first_node_in_group("player")
	var spawner := current_scene.get_node("EnemySpawner")
	var etiket := "bak-%02d-" % chapter
	for row in BAKIS[bool(d.harbor)]:
		for e in get_nodes_in_group("enemies") + get_nodes_in_group("bakis_ekip"):
			e.queue_free()
		for ally in get_nodes_in_group("allies"):
			ally.visible = false
		await frames(2)
		p.global_position = row[1]
		p.rotation.y = deg_to_rad(float(row[2])) + PI
		p.get_node("CameraPivot").rotation.x = deg_to_rad(-2.0)
		for q in row[3]:
			var kisi := Node3D.new()
			kisi.set_script(load("res://scripts/human_model.gd"))
			kisi.set("model", q[0])
			kisi.set("weapon", q[1])
			kisi.set("aiming", true)
			kisi.add_to_group("bakis_ekip")
			current_scene.add_child(kisi)
			kisi.global_position = Vector3(q[2], 0.0, q[3])
			kisi.rotation.y = deg_to_rad(float(q[4])) + PI
		for q in row[4]:
			var e: Node3D = spawner.spawn_one(q[0])
			if e == null:
				continue
			e.set_physics_process(false)
			e.global_position = Vector3(q[1], 0.05, q[2])
			e.look_at(Vector3(p.global_position.x, 0.05, p.global_position.z))
		await create_timer(0.9).timeout
		p.fire(true)
		await create_timer(0.25).timeout
		await shot(etiket + str(row[0]) + "-ekran")
		var katman := root.find_children("*", "CanvasLayer", true, false)
		for layer in katman:
			layer.offset = Vector2(9000, 0)
		await shot(etiket + str(row[0]))
		for layer in katman:
			layer.offset = Vector2.ZERO
	if d.harbor:
		return
	# Yüzler: maskesiz düşmanlar kameranın önünde; soldan sağa sakin, bağıran, konuşan, vurulan.
	for e in get_nodes_in_group("enemies") + get_nodes_in_group("bakis_ekip"):
		e.queue_free()
	p.global_position = Vector3(1.2, 0.1, -14.0)
	var yer := Vector3(-0.4, 0.0, 16.0)
	var sira := []
	var modeller := ["raider_worker", "raider_leather", "raider_punk_f", "raider_denim"]
	for i in range(4):
		var yuz := Node3D.new()
		yuz.set_script(load("res://scripts/human_model.gd"))
		yuz.set("model", modeller[i])
		yuz.set("weapon", ["bat", "pistol", "bat", "tufek"][i])
		current_scene.add_child(yuz)
		yuz.global_position = yer + Vector3(-1.05 + 0.7 * i, 0.0, 0.18 * (i % 2))
		yuz.rotation.y = 0.0
		sira.append(yuz)
	var goz := Camera3D.new()
	goz.fov = 30.0
	current_scene.add_child(goz)
	goz.global_position = yer + Vector3(0.0, 1.62, -3.0)
	goz.look_at(yer + Vector3(0.0, 1.52, 0.0))
	goz.make_current()
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	await create_timer(0.6).timeout
	sira[1].bagir(6.0)
	sira[2].konus(6.0)
	sira[3].trigger_hit()
	await create_timer(0.22).timeout
	await shot(etiket + "yuz")
	await _portraits()

## Çatışma kareleri: oyuncunun kendi kamerası ve yandan bakış.
func _battle(chapter: int) -> void:
	await _night(chapter, false)
	var p: CharacterBody3D = get_first_node_in_group("player")
	var foes := get_nodes_in_group("enemies")
	var tag := "savas-%02d-" % chapter
	p.toggle_focus()
	await create_timer(0.6).timeout
	for i in range(6):
		p.fire(true)
		await physics_frame
		await physics_frame
	Engine.time_scale = 0.04
	p.fire(true)
	await shot(tag + "nisan")
	Engine.time_scale = 1.0
	p.toggle_focus()
	await create_timer(0.5).timeout
	for foe in foes:
		if is_instance_valid(foe) and not foe.dead:
			foe._shot_look(p.global_position + Vector3(randf_range(-1.5, 1.5), 1.2, 0))
	Engine.time_scale = 0.04
	p.fire(true)
	await physics_frame
	await shot(tag + "ates")
	Engine.time_scale = 1.0
	for i in range(2):
		if i < foes.size() and is_instance_valid(foes[i]):
			foes[i].mark_head()
			foes[i].take_damage(9999.0, true, p.global_position)
	await create_timer(0.35).timeout
	await shot(tag + "imha")
	p.toggle_crouch()
	await create_timer(0.7).timeout
	p.fire(true)
	await shot(tag + "egil")
	p.equip_slot(1)
	await create_timer(0.7).timeout
	await shot(tag + "pompali")
	p.fire(true)
	await shot(tag + "pompali-ates")
	p.toggle_crouch()
	p.equip_slot(0)
	await create_timer(0.6).timeout
	# Yandan: hareketlerin duruşu.
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	var cam := Camera3D.new()
	cam.fov = 40.0
	current_scene.add_child(cam)
	cam.make_current()
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	var place := func() -> void:
		cam.global_position = p.global_position + Vector3(-3.1, 1.5, -2.2)
		cam.look_at(p.global_position + Vector3(0, 0.95, 0))
	place.call()
	await shot(tag + "yan-bekle")
	p.fire(true)
	await create_timer(0.12).timeout
	Engine.time_scale = 0.04
	p.fire(true)
	await shot(tag + "yan-ates")
	Engine.time_scale = 1.0
	p.rifle_ammo = 3
	p.reload_rifle()
	await create_timer(0.95).timeout
	await shot(tag + "yan-sarjor")
	await create_timer(1.6).timeout
	Input.action_press("move_forward", 1.0)
	await create_timer(0.7).timeout
	place.call()
	await shot(tag + "yan-kos")
	p.fire(true)
	await create_timer(0.1).timeout
	place.call()
	await shot(tag + "yan-kos-ates")
	p.toggle_crouch()
	await create_timer(0.6).timeout
	place.call()
	await shot(tag + "yan-egil-kos")
	p.toggle_crouch()
	p.stamina = 100.0
	await create_timer(0.3).timeout
	p.roll()
	await create_timer(0.16).timeout
	Engine.time_scale = 0.04
	place.call()
	await shot(tag + "yan-yuvarlan")
	Engine.time_scale = 1.0
	Input.action_release("move_forward")
	await create_timer(0.8).timeout
	p.toggle_crouch()
	p.fire(true)
	await create_timer(0.7).timeout
	p.fire(true)
	place.call()
	await shot(tag + "yan-egil-ates")
	p.toggle_crouch()
	cam.global_position = p.global_position + Vector3(1.2, 1.7, 3.0)
	cam.look_at(p.global_position + Vector3(0, 1.1, 0))
	await create_timer(0.5).timeout
	await shot(tag + "arka")

## Haritayı dolaşan boş kareler (arayüzsüz, insan boyundan).
func _tour(chapter: int) -> void:
	await _night(chapter, true)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	var cam := root.get_camera_3d()
	cam.fov = 66.0
	for lamp in current_scene.get_children():
		if lamp is OmniLight3D:
			lamp.queue_free()
	var rows := [[Vector3(0, 1.8, 9), Vector3(-6, 1.6, -12)], [Vector3(3, 1.8, -8), Vector3(13, 1.6, 6)], [Vector3(-10, 1.8, -4), Vector3(2, 1.8, 12)], [Vector3(-20, 1.8, 24), Vector3(10, 2.6, 27)], [Vector3(18, 1.8, 21), Vector3(-10, 3.0, 26)], [Vector3(-3, 1.8, 28), Vector3(0, 2.2, 8)], [Vector3(14, 1.8, 2), Vector3(24, 1.5, -5)], [Vector3(10, 1.8, 24), Vector3(26, 1.0, 25)]]
	if get_first_node_in_group("director").harbor:
		rows = [[Vector3(0, 1.8, 10), Vector3(0, 2.6, -22)], [Vector3(6, 1.8, -10), Vector3(20, 6, -22)], [Vector3(-8, 1.8, -18), Vector3(8, 5, -34)], [Vector3(0, 1.8, 0), Vector3(3, 1.8, 30)], [Vector3(-14, 1.8, 24), Vector3(20, 2.2, 4)], [Vector3(14, 1.8, -4), Vector3(-22, 3, -4)], [Vector3(-26, 1.8, 12), Vector3(-10, 2, -20)], [Vector3(24, 1.8, 24), Vector3(-6, 3, 10)]]
	for i in range(rows.size()):
		cam.global_position = rows[i][0]
		cam.look_at(rows[i][1])
		if OS.get_cmdline_user_args()[1] == "tani":
			var env: Environment = (current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			env.tonemap_exposure = 1.0
			env.glow_enabled = false
			env.fog_enabled = false
			await shot("tani-%s-%d" % [OS.get_cmdline_user_args()[2], i + 1])
		else:
			await shot("gez-%02d-%d" % [chapter, i + 1])

## Gölgelendiricinin ara değerleri, ton eğrisi olmadan.
func _probe(what: String) -> void:
	var codes := {
		"a": "vec3 q = vec3(0.0);\n#ifdef HARITA\nq = texture(lm_a, UV2).rgb;\n#else\nq = COLOR.rgb;\n#endif\nEMISSION = q;",
		"b": "vec3 q = vec3(0.0);\n#ifdef HARITA\nq = texture(lm_b, UV2).rgb;\n#else\nq = COLOR.aaa;\n#endif\nEMISSION = q;",
		"isik": "EMISSION = isik;", "renk": "EMISSION = renk;", "orm": "EMISSION = m;", "yon": "EMISSION = vec3(0.5 * odak, max(dot(normalize(wn), dogru), 0.0), 0.0);",
		"cikis": "vec3 q = EMISSION; EMISSION = q;"}
	load("res://scripts/gercek_harita.gd").debug_code = codes[what] + ("" if what == "cikis" else "\nALBEDO = vec3(0.0); SPECULAR = 0.0;")
	await _tour(1)

## Yanan arabanın yakınında görülen kara lekenin kaynağı: parçalar tek tek kapatılır.
func _blot() -> void:
	root.get_node("NetworkManager").chapter = 1
	Engine.set_meta("rn_anons_heard", true)
	root.get_node("SaveManager")._busy = true
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(6)
	get_first_node_in_group("director").skip_intro()
	var cam := Camera3D.new()
	cam.fov = 44.0
	current_scene.add_child(cam)
	cam.global_position = Vector3(30.0, 1.15, 31.4)
	cam.look_at(Vector3(22, 1.2, 24.5))
	cam.make_current()
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	await shot("leke-0")
	await frames(20)
	await shot("leke-1")
	await create_timer(4.0).timeout
	await shot("leke-2")
	var env: Environment = (current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	env.glow_enabled = false
	await shot("leke-3-parilti-yok")
	env.glow_enabled = true
	for p in current_scene.find_children("*", "CPUParticles3D", true, false):
		p.visible = false
	await shot("leke-4-parcacik-yok")
	root.msaa_3d = Viewport.MSAA_2X
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	await shot("leke-5-fxaa")
	for p in current_scene.find_children("*", "CPUParticles3D", true, false):
		p.visible = true
		p.restart()
	await frames(10)
	await shot("leke-6-fxaa-parcacik")

## Işık ayarı denemesi: aynı kare, farklı ton eğrisi / pozlama / gök ışığı.
func _tune(chapter: int) -> void:
	var map := get_first_node_in_group("karakol_map")
	var env: Environment = (current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	for row in [[4, 1.4, 2.2], [4, 1.7, 1.6], [4, 1.7, 3.0], [4, 2.1, 2.2]]:
		env.tonemap_mode = row[0]
		env.tonemap_exposure = row[1]
		if map != null and map.gercek != null:
			map.gercek.set_param("gece", row[2])
		await shot("ayar-%02d-%d-%.1f-%.1f" % [chapter, row[0], row[1], row[2]])

## Karakter ekranındaki küçük portreler (characters.jpg içine işlenir).
func _portraits() -> void:
	for id in ["survivor", "defender_f", "swat", "raider_punk_f"]:
		var view := SubViewport.new()
		view.size = Vector2i(736, 504)
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		view.transparent_bg = true
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.3, 0.34, 0.45)
		e.ambient_light_energy = 0.6
		e.tonemap_mode = Environment.TONE_MAPPER_AGX
		e.tonemap_exposure = 1.7
		env.environment = e
		view.add_child(env)
		for row in [[Vector3(-24, 20, 0), Color(1.0, 0.9, 0.8), 1.5], [Vector3(-12, 205, 0), Color(0.55, 0.68, 1.0), 0.8], [Vector3(-8, -150, 0), Color(1.0, 0.3, 0.2), 0.45]]:
			var l := DirectionalLight3D.new()
			l.rotation_degrees = row[0]
			l.light_color = row[1]
			l.light_energy = row[2]
			view.add_child(l)
		var model := Node3D.new()
		model.set_script(load("res://scripts/human_model.gd"))
		model.set("model", id)
		model.set("weapon", "shotgun")
		model.rotation.y = PI - 0.2
		view.add_child(model)
		var cam := Camera3D.new()
		cam.fov = 24.0
		view.add_child(cam)
		await frames(20)
		var head: int = model.skeleton.find_bone("head")
		var at: Vector3 = (model.skeleton.global_transform * model.skeleton.get_bone_global_pose(head)).origin if head >= 0 else Vector3(0, 1.6, 0)
		cam.position = Vector3(at.x, at.y + 0.02, at.z + 1.55)
		cam.look_at(at + Vector3(0, 0.02, 0))
		cam.make_current()
		await frames(6)
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/portre-%s.png" % [out, id])
		print("SHOT portre ", id)
		view.queue_free()

## part 1: 3B modelli sayfalar, 2: öbür sayfalar, 3: yıllar ve brifing, 4: oyun içi pencereler, 0: hepsi.
## Düğmelerin bütün halleri yan yana: boş, basılı, seçili, kapalı.
func _button_states() -> void:
	var skin := load("res://scripts/arayuz.gd")
	var sheet := Control.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.06, 0.96)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.add_child(back)
	sheet.z_index = 100
	current_scene.add_child(sheet)
	var names := ["HAZIR", "BASILI", "SEÇİLİ", "KAPALI"]
	var held: Button
	for row in range(3):
		for col in range(4):
			var b := Button.new()
			b.text = names[col]
			skin.style(b, ["kizil", "celik", "altin"][row], 26)
			skin.set_icon(b, "nisan", 28)
			b.position = Vector2(110 + col * 350, 90 + row * 130)
			b.size = Vector2(310, 84)
			sheet.add_child(b)
			if col == 1:
				b.toggle_mode = true
				b.button_pressed = true
			elif col == 2:
				b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))
				held = b
			elif col == 3:
				b.disabled = true
	for i in range(4):
		var pick: Button = load("res://scripts/menu_parca.gd").Secim.new(Vector2(310, 120), i == 2, func() -> void: pass)
		pick.position = Vector2(110 + i * 350, 500)
		pick.disabled = i == 3
		var note: Label = skin.text(names[i], 24)
		note.autowrap_mode = TextServer.AUTOWRAP_OFF
		note.position = Vector2(24, 40)
		pick.add_child(note)
		if i == 1:
			pick.toggle_mode = true
			pick.button_pressed = true
		sheet.add_child(pick)
	held.grab_focus()
	await create_timer(.4).timeout
	await shot("dugme-halleri")
	sheet.queue_free()

func _screens(part: int) -> void:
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
	if part <= 1:
		await shot("menu-ana")
	# Her sayfa ve düğmelerin bütün halleri: hazır ödül, kilitli silah, alınmış geliştirme.
	var profile := root.get_node("PlayerProfile")
	profile.stats = {"kills": 128, "crates": 11, "waves": 26, "games": 9, "wins": 3, "win_defense": 1}
	profile.daily_progress = {"kills": 15, "crates": 2, "waves": 3}
	profile.daily_claimed = {"waves": true}
	profile.upgrades = {"armor": 1, "ammo": 3, "bat": 1}
	profile.owned["pistol"] = true
	profile.owned["forest"] = true
	profile.xp = 320
	profile.level = 4
	var solid := ["weapons", "equipment", "character", "garage", "profile"]
	var plain := ["market", "messages", "settings", "missions", "achievements", "ranking", "event", "rewards", "coop"]
	for page in {0: solid + plain, 1: solid, 2: plain}.get(part, []):
		current_scene._on_home_action(page)
		await create_timer(1.6 if page in ["weapons", "equipment", "character", "garage", "profile"] else .5).timeout
		await shot("menu-" + page)
	if part <= 1:
		current_scene._show_weapons("makineli")
		await create_timer(1.2).timeout
		await shot("menu-weapons-kilitli")
		current_scene._show_weapons("bat")
		await create_timer(1.2).timeout
		await shot("menu-weapons-sopa")
	if part in [0, 2]:
		for tab in ["kiyafet", "gelistir", "takas"]:
			current_scene._show_market(tab)
			await create_timer(.5).timeout
			await shot("menu-market-" + tab)
		current_scene._show_credits()
		await create_timer(.5).timeout
		await shot("menu-emek")
		await _button_states()
		current_scene._say("Ad kaydedildi.")
	if part in [0, 3]:
		# Basılı düğme.
		current_scene._on_home_action("start")
		await create_timer(.4).timeout
		for b in current_scene._body.find_children("*", "Button", true, false):
			if (b as Button).text == "GÖREVE BAŞLA":
				var at: Vector2 = (b as Button).get_global_rect().get_center()
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = at
				root.push_input(press, true)
		await create_timer(.2).timeout
		await shot("brifing-basili")
		# Önce parmak düğmeden çekilir, sonra bırakılır; yoksa bölüm başlar.
		var slide := InputEventMouseMotion.new()
		slide.position = Vector2(5, 5)
		slide.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(slide, true)
		await frames(2)
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.position = Vector2(5, 5)
		root.push_input(release, true)
		current_scene._show_home()
		await create_timer(.3).timeout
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
	if part not in [0, 4]:
		return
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
	var hud := get_first_node_in_group("hud")
	var bag := (get_first_node_in_group("player") as Node).get_node("InventoryManager")
	for item in [["cloth", 3], ["alcohol", 2], ["scrap_metal", 1], ["wood_plank", 6], ["molotov", 2]]:
		bag.add_item(item[0], item[1])
	await create_timer(1.0, true).timeout
	await shot("oyun-hud")
	# Taret yakından: ayaklar, makineli, namlu alevi.
	var builder := d.get_node("BuildSystem")
	builder._turret(Vector3(3, 0.0, 3), 0.4)
	var bulb := OmniLight3D.new()
	bulb.light_energy = 3.0
	bulb.omni_range = 7.0
	current_scene.add_child(bulb)
	bulb.global_position = Vector3(1.6, 2.6, 4.6)
	var eye := Camera3D.new()
	eye.fov = 45.0
	current_scene.add_child(eye)
	eye.global_position = Vector3(1.3, 1.45, 4.3)
	eye.look_at(Vector3(3, 0.85, 2.9))
	eye.make_current()
	await frames(4)
	builder._turrets.back()["flame"]._left = 9.0
	builder._turrets.back()["flame"].flash(1.1)
	builder._turrets.back()["flame"]._left = 9.0
	await shot("oyun-taret")
	(get_first_node_in_group("player").camera as Camera3D).make_current()
	eye.queue_free()
	bulb.queue_free()
	hud.toggle_inventory()
	await create_timer(.5, true).timeout
	await shot("oyun-canta")
	hud.toggle_inventory()
	hud.toggle_pause()
	await create_timer(.5, true).timeout
	await shot("oyun-duraklat")
	hud._open_store()
	await create_timer(.5, true).timeout
	await shot("oyun-cephanelik")
	hud._close_store()
	hud.toggle_pause()
	d._end(true)
	await create_timer(1.0, true).timeout
	await shot("bitis")

## Gerçek 3B sahne, sabit test konumları. Menü ve her iki harita.
func _radio_test() -> void:
	var profile := root.get_node("PlayerProfile")
	var quality := preload("res://scripts/graphics_quality.gd")
	quality.save_quality(quality.HIGH if OS.get_environment("RN_GRAPHICS") != "medium" else quality.MEDIUM)
	profile.equip_item("durbunlu")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(7)
	current_scene._show_weapons("durbunlu")
	await frames(5)
	await shot("01-gozcu")
	current_scene._show_controls()
	await shot("02-ayar")
	current_scene._show_editor()
	await frames(2)
	current_scene._touch_editor._next()
	current_scene._touch_editor._take(Vector2(110,265),1)
	await shot("02-tuslar")
	if OS.get_environment("RN_VIEWS") == "menu":
		return
	await _night(1, false)
	var p: Node3D = get_first_node_in_group("player")
	var d := get_first_node_in_group("director")
	p.get_node("CameraPivot").rotation.x = deg_to_rad(-1.2)
	p.toggle_focus()
	await frames(9)
	await shot("03-durbun")
	p.toggle_focus()
	var pos: Vector3 = d.lifeline.site
	if not d.lifeline.visible:
		d.lifeline.unpack([1, 78, 0.0, 0, 0, 0], true)
	p.global_position = pos + Vector3(1.3, 0.1, 4.2)
	p.rotation.y = 0.33
	p.get_node("CameraPivot").rotation.x = deg_to_rad(-4.0)
	p.toggle_flashlight()
	await frames(10)
	await shot("04-son-hat")
	p.global_position = pos + Vector3(1.2, 0.05, 1.9)
	p.rotation.y = 0.55
	p.get_node("CameraPivot").rotation.x = deg_to_rad(-7.0)
	await frames(12)
	await shot("05-baglanti")
	profile.equip_item("tufek")
	await _night(4, false)
	p = get_first_node_in_group("player")
	d = get_first_node_in_group("director")
	p.global_position = Vector3(0, 0.10, 6.0)
	p.rotation.y = 0
	p.get_node("CameraPivot").rotation.x = deg_to_rad(-1.0)
	d.stage = 2
	d.wave = d.plan.waves.size()
	d.wave_active = false
	d._show_extract_beacon()
	d._subtitle.text = "DENİZ:  Yolcular güvertede. İskeleye dön, feribotu koru."
	d._subtitle_timer = 5.0
	d.hold_left = float(d.plan.hold) * 0.25
	d._phase_timer = 0.01
	await frames(8)
	await shot("06-safak")
