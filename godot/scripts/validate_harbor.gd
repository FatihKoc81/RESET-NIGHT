extends SceneTree
## Ayrı XDG_DATA_HOME ile çalıştırılır. Üretim kayıtlarına dokunmayın.
var errors := 0
var d: Node
var p: Node3D
var session: Node
var save: Node
var spawner: Node

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")

func check(condition: bool, reason: String) -> void:
	if not condition:
		push_error(reason)
		errors += 1

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func scene_ready() -> void:
	for i in range(60):
		await process_frame
		if current_scene != null and current_scene.has_node("EnemySpawner") and get_first_node_in_group("director") != null:
			break
	await frames(4)
	d = get_first_node_in_group("director")
	p = get_first_node_in_group("player")
	spawner = current_scene.get_node("EnemySpawner")
	spawner.timer = 9999.0
	p.invulnerable = 9999.0
	d.skip_intro()

func finish_wave() -> void:
	await frames(16)
	check(spawner.pending()==0,"Kuyruk dolu")
	check(d._wave_alive()>0,"Dalga boş")
	for enemy in get_nodes_in_group("enemies"):
		enemy.take_damage(9999.0)
	await frames(2)
	d.tick(.3)

## Taretin kurulacağı yeri dolduran cisimler (hata ayıklama çıktısı).
func blockers(p: Node3D) -> Array:
	var f: Vector3 = -p.global_transform.basis.z
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.1, 1.2)
	q.shape = box
	q.transform = Transform3D(Basis(), p.global_position + f * 3.0 + Vector3(0, .7, 0))
	return p.get_world_3d().direct_space_state.intersect_shape(q, 6).map(func(h): return "%s %s" % [h.collider.get_path(), h.collider.global_position])

func _run() -> void:
	session = root.get_node("NetworkManager")
	save = root.get_node("SaveManager")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await frames(5)
	var menu := current_scene
	menu._on_home_action("story")
	await frames(3)
	check(menu._years.visible and menu._years.cards.size()>=10, "Yıl ekranı kayıp")
	check(menu._years.cards[2].disabled, "Kazanılmadan ikinci yıl açık")
	var old_records := ConfigFile.new()
	old_records.load("user://records.cfg")
	old_records.set_value("records","chapter1_done",true)
	old_records.save("user://records.cfg")
	menu._on_home_action("story")
	await frames(3)
	check(menu._years.cards[2].text.contains("LİMAN") and menu._years.cards[2].text.contains("20 TEMMUZ 2026"), "Liman menüsü kayıp")
	check(not menu._years.cards[2].disabled and menu._years.cards[3].disabled, "Yıl kilidi")
	menu._years.cards[2].pressed.emit()
	await frames(3)
	check(menu._chapter == 2,"Bölüm seçimi hatalı")
	menu._set_side("defense")
	menu._start_map("story")
	await scene_ready()
	check(d.harbor and session.chapter==2 and current_scene.find_child("Karadeniz", true, false)!=null, "Harita yanlış")
	check(get_nodes_in_group("loot_containers").size()==3, "İkmal sayısı")
	var builder := get_first_node_in_group("build_system")
	# Panonun (4, 20.5) dışında açık bir yer.
	p.global_position = Vector3(0,.2,24)
	builder.build("turret")
	if builder._turrets.is_empty():
		for hit in blockers(p):
			print("ENGEL ", hit)
	check(builder.points==3 and builder._turrets.size()==1, "Taret kurulamadı")
	for box in get_nodes_in_group("loot_containers"):
		p.global_position = box.global_position + Vector3.UP*.2
		p._auto_search()
		check(box.searching,"Otomatik arama")
		box.search_progress = box.search_time
		await frames(2)
	d.tick(.5)
	check(d.stage == 1 and d.get_objective_position()==d.Harbor.RELAYS[0],"Batı panosu hedefi")
	p.position = d.Harbor.RELAYS[0] + Vector3.UP*.2
	d.tick(4.0)
	p.position = Vector3.ZERO
	d.tick(2.0)
	check(is_equal_approx(d.relay_charge,3.0),"Panodan ayrılınca ilerleme")
	p.position = d.Harbor.RELAYS[0] + Vector3.UP*.2
	d.tick(3.1)
	check(d.wave_active and d.wave==1,"İlk hat")
	await finish_wave()
	check(d.get_objective_position()==d.Harbor.RELAYS[1],"Doğu panosu hedefi")
	check(save.save_game(),"Kayıt yazılamadı")
	session.chapter = 1
	check(save.resume(),"Kayıttan devam çağrısı")
	await scene_ready()
	check(d.harbor and d.wave==1 and d.stage==1 and d.caches_found==3, "Bölüm/dalga kaydı")
	var restored := get_first_node_in_group("build_system")
	check(restored.points==5 and restored._turrets.size()==1, "Taret veya inşa puanı geri gelmedi")
	p.position = d.Harbor.RELAYS[1] + Vector3.UP*.2
	d.tick(6.1)
	await frames(11)
	check(get_nodes_in_group("bosses").size()==1,"Lider kayıp")
	check(save.save_game() and save.resume(),"Dalga kaydı")
	await scene_ready()
	await frames(12)
	check(d.wave==2 and d.wave_active and d._wave_alive()>0,"Aktif dalga yüklenemedi")
	await finish_wave()
	check(d.stage==2 and d.boss_down,"İskele hedefi")
	d.tick(4.0)
	check(d.hold_left==25.0,"Alan dışında ilerledi")
	p.position = d.extract_pos + Vector3.UP*.2
	d.tick(26.0)
	check(d.finished and d.won,"Şafak ekranı")
	var rec := ConfigFile.new()
	rec.load("user://records.cfg")
	check(rec.get_value("records","chapter2_done",false),"Liman başarı kaydı")
	check(not FileAccess.file_exists("user://save_game.dat"),"Bitmiş kayıt silinmedi")
	if errors==0:
		print("LIMAN PASS | menu, loot, relays, waves, turret, resume twice, boss, berth and records")
	paused = false
	current_scene.queue_free()
	await frames(8)
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for stream in root.find_children("*",kind,true,false):
			stream.stop()
	await create_timer(.6).timeout
	quit(1 if errors>0 else 0)
