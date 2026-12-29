extends SceneTree
## Oyun içi doğrulama. Yalnız ayrı bir geçici profil altında çalıştırılır.
var failed := 0
var checked := 0

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checked += 1
	if not value:
		failed += 1
		push_error("Son Hat: " + label)
	else:
		print("OK ", label)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var profile := root.get_node("PlayerProfile")
	var controls := root.get_node("MobileInputManager")
	var save := root.get_node("SaveManager")
	var net := root.get_node("NetworkManager")
	Engine.set_meta("rn_anons_heard", true)
	expect(profile.equip_item("durbunlu") and profile.loadout.primary == "durbunlu", "free marksman preset")
	for chapter in [1, 4]:
		net.chapter = chapter
		change_scene_to_file("res://scenes/Main3D.tscn")
		await scene_changed
		await frames(6)
		var d := get_first_node_in_group("director")
		var p := get_first_node_in_group("player") as CharacterBody3D
		var spawner := current_scene.get_node("EnemySpawner")
		d.skip_intro()
		spawner.timer = 9999.0
		d.set_process(false)
		p.invulnerable = 9999
		var r: Node3D = d.lifeline
		expect(not r.visible and p.rifle_ammo == 6, "start %d" % chapter)
		get_nodes_in_group("loot_containers")[0].searched = true
		d.tick(0.35)
		expect(r.visible and r.remaining > 88 and d.caches_found == 1, "first cache activates radio")
		var spot: Vector3 = r.site + Vector3(1.68, 0.1, 0.0)
		p.global_position = spot
		await frames(8)
		expect(p.global_position.distance_to(spot)<0.23 and p.is_on_floor(), "walkable station")
		if chapter == 1:
			p.toggle_flashlight()
		var score: int = d.score
		var mag: int = p.rifle_reserve
		r.advance(1.6)
		expect(r.receiving and r.exposed == (chapter == 4), "light and patrol state")
		var checkpoint: Dictionary = d.checkpoint()
		var ratio: float = r.charge
		p.global_position += Vector3.RIGHT * 4.0
		r.advance(1.0)
		expect(r.charge < ratio and not r.receiving, "signal decay")
		d.restore_checkpoint(checkpoint)
		expect(is_equal_approx(ratio, r.charge) and r.exposed == (chapter == 4), "checkpoint progression")
		p.global_position = spot
		r.advance(7.0)
		var bonus := 900 if chapter == 1 else 600
		expect(r.bonus() == bonus and d.score == score + bonus and p.rifle_reserve == mag + 6, "rescue reward")
		r.advance(9.0)
		var packed: PackedFloat32Array = r.pack()
		r.unpack(packed)
		expect(d.score == score + bonus and p.rifle_reserve == mag + 6, "no duplicate payout")
		save._busy = false
		expect(save.save_game(), "file save")
		p.rifle_ammo = 0
		expect(save.load_game() and p.rifle_ammo == 6 and p.rifle_reserve == mag + 6 and r.bonus() == bonus, "file reload")
		r.unpack([1,0.1,0.0,0,0,0], true)
		r.advance(0.2)
		expect(not r.visible and r.bonus() == 0 and not d.finished, "expiry without defeat")
		if chapter == 1:
			await _combat(p, spawner, controls, profile)
		d.stage = 2
		d.hold_left = float(d.plan.hold) * 0.25
		d._early_light()
		var world := get_first_node_in_group("karakol_map")
		expect(world.gercek.dawn_fill.x > 0.18, "dawn on both maps")
		world.gercek.ek_isik(Vector3.ONE)
		world.gercek.ek_isik(Vector3.ZERO)
		expect(world.gercek.dawn_fill.x > 0.18, "storm preserves dawn")
		current_scene.queue_free()
		await frames(6)
	print("SON HAT RESULT checks=", checked, " failures=", failed)
	quit(int(failed > 0))

func _combat(p: CharacterBody3D, spawner: Node, controls: Node, profile: Node) -> void:
	p.set_physics_process(false)
	p.set_process(false)
	p.global_position = Vector3(0, 24, 0)
	p.rotation = Vector3.ZERO
	p.get_node("CameraPivot").rotation = Vector3.ZERO
	p.velocity = Vector3.ZERO
	var gun := p.get_node("WeaponPivot/Gun3D")
	var foe: CharacterBody3D = spawner.spawn_one("walker")
	foe.set_physics_process(false)
	foe.global_position = Vector3(0.63,24.4,-9)
	var wall := StaticBody3D.new()
	var cube := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8,3.0,0.18)
	cube.shape = shape
	wall.add_child(cube)
	current_scene.add_child(wall)
	wall.global_position = Vector3(0.54,25,-3.0)
	await frames(3)
	var origin := Vector3(0.63,25.55,1.5)
	var off := Vector3(0.05,0,-1).normalized()
	expect(gun._assist_direction(p,origin,off).is_equal_approx(off), "cover blocks aim assist")
	expect(gun._path(p,origin,Vector3.FORWARD).collider == wall, "solid cover")
	wall.global_position = Vector3(-0.46,25,-0.65)
	await frames(2)
	expect(gun._path(p,origin,Vector3.FORWARD).get("blocked",false), "camera peeks but shoulder blocked")
	wall.queue_free()
	await frames(2)
	expect(gun._path(p,origin,Vector3.FORWARD).collider == foe, "clear lane")
	expect(p.order_focus({"collider":foe}) and p.marker_left > 4 and get_first_node_in_group("allies").priority == foe, "shared focus call")
	foe.investigate(p.global_position, 23.0)
	expect(foe.search_left > 0.0 and foe.last_sound == p.global_position, "heard last position")
	p.toggle_focus()
	p.set_crouch(true)
	expect(p.scoped() and p.aim_spread() < 0.001, "steady focus")
	controls._find_camera()
	controls._apply_gyro(Vector3(0.0,0.0,0.0),0.05)
	expect(is_zero_approx(p.rotation.y), "gyro dead zone")
	controls._apply_gyro(Vector3(0.25,0.6,0),0.05)
	expect(p.rotation.y > 0.0 and p.get_node("CameraPivot").rotation.x > 0.0, "gyro rotation")
	controls.set_scale("aim_scale", 1.35)
	controls.aim_scale = 1.0
	controls._load_settings()
	expect(is_equal_approx(controls.aim_scale, 1.35), "stored sensitivity")
	p.rotation.y = 0.0
	p.get_node("CameraPivot").rotation.x = 0.0
	p.fire(false)
	expect(p.rifle_ammo == 6, "hold does not fire marksman")
	p.fire(true)
	expect(p.rifle_ammo == 5 and foe.dead, "trigger consumes one, actual hit")
	p.reload()
	p._load_magazine(6.0)
	expect(p.rifle_ammo == 6 and p.rifle_reload == 0.0, "reload")
	p.rifle_ammo = 3
	p.rifle_reserve = 20
	profile.equip_item("tufek")
	p.change_loadout()
	profile.equip_item("durbunlu")
	p.change_loadout()
	expect(p.rifle_ammo == 3 and p.rifle_reserve == 20, "switches conserve magazines")
