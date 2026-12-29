extends SceneTree
## Çalıştırıcı her eş için ayrı bir kullanıcı klasörü verir.
var net: Node
var host := false
var errors := 0
var count := 2
var port := 2479
var limit := 0

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		errors += 1
		push_error(label)

func wait_until(condition: Callable, seconds: int, label: String) -> void:
	limit = Time.get_ticks_msec()+seconds*1000
	while not condition.call():
		if Time.get_ticks_msec()>limit:
			push_error("TIMEOUT "+label+"  "+net.status_text)
			quit(1)
			return
		await process_frame

func _run() -> void:
	net = root.get_node("NetworkManager")
	var args := OS.get_cmdline_user_args()
	host = args[0] == "host"
	count = int(args[1])
	port = int(args[2])
	var expected := 4 if args.size() > 3 and args[3] == "later" else 2
	if host and expected == 4:
		var years := preload("res://scripts/purge_years.gd")
		years.open_all()
	Engine.set_meta("rn_anons_heard",not host)
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	for i in range(4): await process_frame
	current_scene._show_coop()
	await process_frame
	if host:
		check(net.host_game(port)==OK,"Host")
		print("HOST READY")
		await wait_until(func(): return net.connected_peers.size()==count-1,65,"lobby")
		for i in range(expected - 1):
			current_scene._toggle_lobby_chapter()
		current_scene._set_side("defense")
		current_scene._start_coop()
	else:
		check(net.join_game("127.0.0.1",port)==OK,"Join")
	await wait_until(func(): return net.live and is_instance_valid(net.team) and not net.team.warmup,70,"load")
	var team: Node = net.team
	var d: Node = team.director
	var p: CharacterBody3D = team.player
	var spawner := current_scene.get_node("EnemySpawner")
	spawner.timer = 300
	check(net.chapter==expected and d.harbor,"Wrong level")
	check(team.members.size()==count-1,"Player replicas")
	check(get_nodes_in_group("allies").size()==4-count,"Bot count")
	print("LEVEL READY ",team.my_id," roster ",net.roster)
	if host:
		await create_timer(2.0).timeout
		d.skip_intro()
		for ally in get_nodes_in_group("allies"):
			ally.set_physics_process(false)
		var enemy: CharacterBody3D = spawner.spawn_one("runner")
		enemy.set_physics_process(false)
		enemy.position = Vector3(-1.5,.02,2)
		enemy.health = 12
		for crate in team.crates:
			crate.search_time = .35
		team.members[net.roster[1]].take_damage(11,enemy.position)
		await wait_until(func(): return d.kills>=1,22,"remote shot")
		print("REMOTE HIT OK")
		await wait_until(func(): return d.caches_found>=1,22,"remote crate")
		print("REMOTE LOOT OK")
		if expected == 4:
			await wait_until(func(): return d.lifeline.visible, 3, "Radio signal")
			p.global_position = d.lifeline.site + Vector3(1.8,0.1,0)
			p.toggle_flashlight()
			d.lifeline.advance(5.1)
			check(d.lifeline.bonus()==900, "Silent transmission")
			await create_timer(.55).timeout
		for crate in team.crates:
			crate.searched = true
		d.tick(.3)
		await create_timer(.65).timeout
		check(d.stage==1, "Relay stage")
		var friend: CharacterBody3D = team.members[net.roster[1]]
		friend.invulnerable = 0.0
		friend.take_damage(150,Vector3.ZERO)
		await create_timer(.4).timeout
		check(friend.dead and not d.finished,"Party wipe too soon")
		friend.respawn_left = .08
		await create_timer(.6).timeout
		check(not friend.dead, "Respawn")
		d.stage = 2
		p.global_position = d.extract_pos
		d.tick(float(d.plan.hold) + 1.0)
		await create_timer(1.0).timeout
	else:
		await process_frame
		check(d.intro_active and p.controls_locked, "Erken maç başlangıcı")
		await wait_until(func(): return not d.intro_active and team.enemies.size()>=1,20,"shared enemy")
		check(not spawner.is_processing(),"Client simulates bots")
		if p.get_meta("team_slot")==1:
			await wait_until(func(): return p.health==89.0,8,"host damage")
			await create_timer(1.8).timeout
			p.rotation.y = 0
			p.get_node("CameraPivot").rotation.x = -.06
			p.fire_shotgun()
			await wait_until(func(): return d.kills>0,15,"shared shot")
			# Seçili sandığa normal hız aralığında git, sunucu aramayı kendi başlatır.
			p.controls_locked = true
			var goal: Vector3 = team.crates[1].global_position
			for i in range(220):
				if p.position.distance_to(goal)<1.2:
					break
				p.position = p.position.move_toward(goal,.088)
				await physics_frame
			p.controls_locked = false
		await wait_until(func(): return d.stage==1,35,"shared relay")
		if expected == 4:
			check(d.lifeline.bonus()==900, "Shared radio rescue")
		check(d.caches_found==3 and p.shotgun_reserve>=35,"Shared supplies")
		if p.get_meta("team_slot")==1:
			await wait_until(func(): return p.dead,6,"downed")
			await wait_until(func(): return not p.dead,6,"recovered")
		await wait_until(func(): return d.finished,10,"result")
	check(d.won and d.finished,"No victory")
	if not host:
		await create_timer(0.12*int(p.get_meta("team_slot"))).timeout
	check(not FileAccess.file_exists("user://save_game.dat"),"Solo save overwritten")
	# Bitiş ekranında bağlantı kapanırsa dönüş düğmesi yine lobiyi açmalı.
	net.close_session(false)
	d._restart()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path == net.MENU and current_scene._lobby_status != null, "Lobiye dönüş")
	check(not paused and not root.get_node("SaveManager")._busy,"Kayıt kilidi")
	if errors==0:
		print("COOP PASS ",args[0]," ",count," players / ",4-count," allies")
	current_scene.queue_free()
	for i in range(6): await process_frame
	quit(0 if errors==0 else 1)
