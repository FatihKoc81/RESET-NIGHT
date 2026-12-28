extends SceneTree
## Zorluk benzetimi: orta hünerli bir bot geceyi baştan sona gerçek çatışmayla oynar.
## Kullanım: godot --headless --fixed-fps 60 --script res://scripts/validate_sim.gd -- <bölüm> <tur> <ölümsüz 0/1> <gelişim 0/1> <taraf>
const YEARS := preload("res://scripts/purge_years.gd")
var d: Node
var p: CharacterBody3D
var map: Node
var bag: Node
var yaw := 0.0
var focus: Node3D
var react := 0.0
var side_sign := 1.0
var side_left := 0.0
var last_pos := Vector3.ZERO
var stuck := 0.0
var dodge := 0.0
var warps := 0
var hurt := 0.0
var last_hp := 0.0
var kits := 0
var immortal := false
var built := 0
var clock := 0.0
var far_best := INF
var far_time := 0.0
var quiet := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var chapter := int(args[0])
	var rounds := int(args[1])
	immortal = args[2] == "1"
	var grown := args[3] == "1"
	var side: String = args[4] if args.size() > 4 else "defense"
	var net := root.get_node("NetworkManager")
	var profile := root.get_node("PlayerProfile")
	if grown:
		# Önceki yılları kazanan oyuncunun makul gelişimi.
		var n := chapter - 1
		profile.upgrades = {"armor": mini(3, n / 2), "medkit": mini(2, n / 3), "molotov": mini(2, n / 4), "ammo": mini(3, (n + 1) / 2), "bat": mini(3, n / 3)}
	for turn in range(rounds):
		seed(1000 * chapter + turn)
		net.chapter = chapter
		net.set_player_side(side)
		Engine.set_meta("rn_anons_heard", true)
		paused = false
		root.get_node("SaveManager")._busy = true
		change_scene_to_file("res://scenes/Main3D.tscn")
		await scene_changed
		for i in range(4):
			await physics_frame
		d = get_first_node_in_group("director")
		p = get_first_node_in_group("player")
		map = get_first_node_in_group("karakol_map")
		bag = p.get_node("InventoryManager")
		d.skip_intro()
		yaw = p.rotation.y
		last_hp = p.health
		hurt = 0.0
		kits = 0
		warps = 0
		built = 0
		focus = null
		last_pos = p.global_position
		var limit := 60 * 1100
		var low: float = p.max_health
		var by_stage := [0.0, 0.0, 0.0, 0.0]
		while not d.finished and limit > 0:
			limit -= 1
			_think(1.0 / 60.0)
			await physics_frame
			if d.finished:
				break
			if p.health < last_hp:
				hurt += last_hp - p.health
				by_stage[d.stage] += last_hp - p.health
			if immortal:
				p.health = p.max_health
			low = minf(low, p.health)
			last_hp = p.health
		for action in ["move_forward", "move_back", "move_left", "move_right"]:
			Input.action_release(action)
		print("SIM ", JSON.stringify({"ch": chapter, "turn": turn, "won": d.won, "sec": int(d.elapsed), "hurt": int(hurt), "low": int(low), "kits": kits, "kills": d.kills, "wave": d.wave, "stage": d.stage, "shells": p.shotgun_reserve + p.shotgun_ammo, "rounds": p.rifle_reserve + p.rifle_ammo, "warps": warps, "by": by_stage.map(func(v): return int(v)), "timeout": limit <= 0}))
	paused = false
	current_scene.queue_free()
	for i in range(6):
		await process_frame
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for stream in root.find_children("*", kind, true, false):
			stream.stop()
	await create_timer(.4).timeout
	quit(0)

func _sees(who: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.4, who.global_position + Vector3.UP * 1.1, 1)
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _pick() -> Node3D:
	var best: Node3D = null
	var cost := 26.0
	for e in get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var far: float = p.global_position.distance_to(e.global_position)
		if far > 26.0:
			continue
		if e.kind == "shield" and far > 4.0:
			far += 7.0
		if e.kind in ["thrower", "sniper"]:
			far -= 4.0
		if e == focus:
			far -= 1.5
		if far < cost and _sees(e):
			best = e
			cost = far
	return best

func _goal() -> Vector3:
	var at: Vector3 = d.get_objective_position()
	if d.stage == 1 and d.wave_active:
		# Uzun süre kimse görünmezse kalanları ara; yoksa haritanın ortasına yakın dur.
		if quiet > 6.0:
			var near: Node3D = null
			for e in get_nodes_in_group("enemies"):
				if e.hunting and not e.dead and (near == null or p.global_position.distance_to(e.global_position) < p.global_position.distance_to(near.global_position)):
					near = e
			if near != null:
				return near.global_position
		return Vector3(0, 0, 0) if not d.harbor else Vector3(1, 0, -3)
	return at if at != Vector3.INF else Vector3(0, 0, 1)

func _think(delta: float) -> void:
	if p.dead:
		return
	react -= delta
	clock += delta
	side_left -= delta
	dodge -= delta
	if side_left <= 0.0:
		side_left = randf_range(0.9, 2.2)
		side_sign = -side_sign
	if react <= 0.0:
		var next := _pick()
		react = 0.12 if next == focus else 0.38
		focus = next
	if not is_instance_valid(focus) or focus.dead:
		focus = null
	if p.health < p.max_health - 48.0 and int(bag.inventory["first_aid"]) > 0 and not immortal:
		p.use_first_aid()
		kits += 1
	if d.allows_trickle() and d.stage == 1 and built < 3 and focus == null:
		var builder := get_first_node_in_group("build_system")
		if builder != null:
			var had: int = builder.points
			builder.build("turret" if builder.points >= 3 else "sandbag")
			if builder.points < had:
				built += 1
	quiet = 0.0 if focus != null and p.global_position.distance_to(focus.global_position) < 15.0 else quiet + delta
	var goal := _goal()
	var to := goal - p.global_position
	to.y = 0.0
	var hop: Vector3 = map.route(p.global_position, goal)
	if hop != Vector3.INF:
		to = hop - p.global_position
		to.y = 0.0
	var walk := Vector3.ZERO
	var hold_radius := 1.0 if d.stage == 0 or not d.wave_active else 5.0
	if d.stage == 2:
		hold_radius = 1.5
	if to.length() > hold_radius:
		walk = to.normalized()
	# Bot yol bulamıyor: 14 sn hedefe yaklaşamazsa hedefin yanına konur (insan oyuncu dolaşırdı).
	var left := p.global_position.distance_to(goal)
	if left < far_best - 0.7 or left < hold_radius + 0.5 or absf(left - far_best) > 9.0:
		far_best = left
		far_time = 0.0
	elif quiet > 1.0 or not d.wave_active:
		far_time += delta
	if far_time > 14.0:
		far_time = 0.0
		far_best = INF
		warps += 1
		p.global_position = Vector3(goal.x, 0.3, goal.z)
	if focus != null:
		var off := focus.global_position - p.global_position
		off.y = 0.0
		var far := off.length()
		var dir := off / maxf(0.01, far)
		var side := Vector3(-dir.z, 0, dir.x) * side_sign
		var want := atan2(-dir.x, -dir.z)
		yaw = rotate_toward(yaw, want + randfn(0.0, 0.03), 5.5 * delta)
		p.get_node("CameraPivot").rotation.x = lerp_angle(p.get_node("CameraPivot").rotation.x, 0.0, 0.2)
		if p.shotgun_reserve + p.shotgun_ammo + p.rifle_ammo + p.rifle_reserve == 0:
			# Fişek bitti: sopayla üstüne git.
			walk = dir if far > 2.2 else side * 0.6
		elif far < 5.0:
			walk = (walk * 0.3 - dir * 0.9 + side * 0.5)
		elif walk == Vector3.ZERO or d.wave_active:
			walk = walk * 0.6 + side * 0.7
		var aligned := absf(angle_difference(yaw, want)) < 0.09
		if far < 2.7 and absf(angle_difference(yaw, want)) < 0.9:
			p.rotation.y = yaw
			p.use_bat()
		elif aligned and far < 15.0:
			if focus.kind == "shield" and focus._guards_against(p.global_position) and far > 3.0 and p.rifle_reserve < 60:
				pass
			else:
				p.rotation.y = yaw
				p.force_update_transform()
				# İnsan gibi: yakında pompalı, uzakta kısa seriler.
				if p.rifle_ammo + p.rifle_reserve == 0 or (far < 4.5 and p.weapon_slot == 1 and p.shotgun_ammo > 0):
					p.fire_shotgun()
				else:
					p.equip_slot(0)
					if fmod(clock, 0.95) < 0.5:
						p.fire(true)
		if far > 6.0 and far < 13.0 and int(bag.inventory["molotov"]) > 0 and aligned:
			var crowd := 0
			for e in get_nodes_in_group("enemies"):
				if e.global_position.distance_to(focus.global_position) < 4.0:
					crowd += 1
			if crowd >= 3 and randf() < 0.05:
				p.throw_molotov()
	else:
		if walk != Vector3.ZERO:
			yaw = rotate_toward(yaw, atan2(-walk.x, -walk.z), 5.0 * delta)
		if p.weapon_slot == 0 and p.rifle_ammo < 14:
			p.reload_rifle()
		elif p.weapon_slot == 1 and p.shotgun_ammo < p.MAG_SIZE:
			p.reload_shotgun()
	# Ateşten çık, lazerden kaç.
	for node in current_scene.get_children():
		if node is Area3D and "hostile" in node and node.hostile:
			var fire: Vector3 = node._mark.global_position if is_instance_valid(node._mark) else node.global_position
			var away := p.global_position - fire
			away.y = 0.0
			if away.length() < 3.2 and randf() < 0.9:
				walk = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	for e in get_nodes_in_group("enemies"):
		if e.kind == "sniper" and e._aim_left > 0.0 and e._aim_left < 1.0:
			var line: Vector3 = (e.global_position - p.global_position).normalized()
			walk = Vector3(-line.z, 0, line.x) * side_sign
	stuck += delta
	if stuck > 1.6:
		stuck = 0.0
		if p.global_position.distance_to(last_pos) < 0.7 and walk.length() > 0.2 and to.length() > hold_radius:
			if dodge > -4.0 and dodge <= 0.0:
				warps += 1
				p.global_position = Vector3(goal.x, 0.3, goal.z) if hop == Vector3.INF else Vector3(hop.x, 0.3, hop.z)
			dodge = 1.0
		last_pos = p.global_position
	if walk.length() > 0.05:
		walk = _around(walk.normalized())
		if dodge > 0.0:
			walk = Vector3(-walk.z, 0, walk.x) * side_sign
	p.rotation.y = yaw
	var local := Basis(Vector3.UP, yaw).inverse() * walk
	_axis("move_right", "move_left", local.x)
	_axis("move_back", "move_forward", local.z)

func _axis(plus: String, minus: String, value: float) -> void:
	if value > 0.1:
		Input.action_press(plus, clampf(value, 0.0, 1.0))
		Input.action_release(minus)
	elif value < -0.1:
		Input.action_press(minus, clampf(-value, 0.0, 1.0))
		Input.action_release(plus)
	else:
		Input.action_release(plus)
		Input.action_release(minus)

func _around(dir: Vector3) -> Vector3:
	var from := p.global_position + Vector3.UP * 0.7
	var space := p.get_world_3d().direct_space_state
	for angle in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var turned := dir.rotated(Vector3.UP, angle * side_sign)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + turned * 1.6, 1, [p.get_rid()])).is_empty():
			return turned
	return -dir
