extends Node
## ENet. Hareket ve dünya özeti sıralı, eylemler ve sonuç bildirimi güvenilir kanaldadır.
const Member := preload("res://scripts/teammate.gd")
const EnemyScene := preload("res://scenes/enemies/Enemy.tscn")
const Bottle := preload("res://scenes/weapons/Molotov.tscn")
const ARSENAL := preload("res://scripts/arsenal.gd")
const KINDS := ["walker","runner","brute","gunner","boss","shield","thrower","sniper"]
const OFFSETS := [Vector3.ZERO,Vector3(-1.7,0,0),Vector3(1.7,0,0),Vector3(0,0,2)]
const PERIOD := 1.0/15.0
var director: Node
var player: CharacterBody3D
var members := {}
var enemies := {}
var crates: Array[Node]
var allies: Array[Node]
var countdown := 0.0
var local_wait := 0.0
var next_foe := 0
var my_id := 0
var origin: Vector3
var last_stage := 0
var active_search := {}
var warmup := true

func setup(spawn: Vector3, yaw: float) -> void:
	director = get_tree().get_first_node_in_group("director")
	player = get_tree().get_first_node_in_group("player")
	crates = get_tree().get_nodes_in_group("loot_containers")
	allies = get_tree().get_nodes_in_group("allies")
	my_id = multiplayer.get_unique_id()
	origin = spawn
	for i in range(NetworkManager.roster.size()):
		var id := NetworkManager.roster[i]
		var spot: Vector3 = spawn+OFFSETS[i]
		if id == my_id:
			player.position = spot
			player.set_meta("team_slot", i)
			continue
		var member := Member.new()
		member.position = spot
		member.rotation.y = yaw
		member.member_id = id
		member.slot = i
		get_parent().add_child(member)
		members[id] = member
	player.controls_locked = true
	director._show_phase("EKİP YÜKLENİYOR…",60.0)
	var spawner := get_parent().get_node("EnemySpawner")
	spawner.set_process(false)
	for ally in allies:
		ally.set_physics_process(false)
	if not NetworkManager.is_host:
		for box in crates:
			box.set_process(false)

func start() -> void:
	if not is_inside_tree() or not NetworkManager.live:
		return
	warmup = false
	director._start_intro()
	director._show_phase("EKİP   /   " + director.chapter_title, 3.5)
	if NetworkManager.is_host:
		get_parent().get_node("EnemySpawner").set_process(true)
		for ally in allies:
			ally.set_physics_process(true)

func remove_member(id: int) -> void:
	if members.has(id):
		var member: Node = members[id]
		member.queue_free()
		members.erase(id)
		if is_instance_valid(player):
			player._notify("Bir ekip arkadaşı ayrıldı.")

func _physics_process(delta: float) -> void:
	if warmup or not NetworkManager.live or director.finished:
		return
	if not NetworkManager.is_host:
		_smooth_foes(delta)
	elif not director.intro_active:
		_survival(delta)
	countdown -= delta
	if countdown > 0:
		return
	countdown = PERIOD
	if NetworkManager.is_host:
		if not director.intro_active:
			_search_near_members()
		if not members.is_empty():
			_send_world()
	elif not director.intro_active:
		NetworkManager.move_member.rpc_id(1,player.global_position,player.rotation.y,player.flashlight_on)

func _survival(delta: float) -> void:
	var living: bool = not player.dead
	for member in members.values():
		if not member.dead:
			living = true
	if not living:
		director._end(false)
		return
	if player.dead:
		if local_wait <= 0:
			local_wait = 9.0
		local_wait -= delta
		if local_wait <= 0:
			_local_life(65.0)
	for member in members.values():
		if member.dead:
			member.respawn_left -= delta
			if member.respawn_left <= 0:
				member.invulnerable = 2.5
				member.set_life(65.0)

func _local_life(hp: float) -> void:
	if hp <= 0 and not player.dead:
		player.dead = true
		player._visual().die()
		player._notify("Yaralandın. Ekip ayakta kalırsa 9 saniye sonra dönersin.")
	elif hp > 0 and player.dead:
		player.dead = false
		player.invulnerable = 2.5
		player._visual().revive()
		player._notify("Ekibe döndün")
	player.health = hp

func receive_pose(id: int, pos: Vector3, yaw: float, light: bool) -> void:
	if not members.has(id) or not pos.is_finite() or not is_finite(yaw) or director.finished or director.intro_active:
		return
	var m: CharacterBody3D = members[id]
	if m.dead or absf(pos.x)>35 or absf(pos.z)>35 or pos.y < -1 or pos.y > 2:
		return
	m.destination = m.position + (pos-m.position).limit_length(2.3)
	m.heading = yaw
	m.flashlight_on = light

func use(kind: int) -> void:
	if not NetworkManager.live or director.finished or player.controls_locked or player.dead:
		return
	if NetworkManager.is_host:
		NetworkManager.cue.rpc("swing" if kind == 1 else "shot",1,Vector3(ARSENAL.GUNS.keys().find(player.current_gun_id()),0,0))
	else:
		var view: Vector2 = Vector2(player.rotation.y,player.get_node("CameraPivot").rotation.x)
		NetworkManager.action.rpc_id(1,kind,view,player.current_gun_id(),player.focused)

func perform(id: int, kind: int, angle: Vector2, weapon: String, focused: bool) -> void:
	if not members.has(id) or director.intro_active or director.finished or not angle.is_finite():
		return
	var m: CharacterBody3D = members[id]
	if m.dead:
		return
	var yaw := Basis(Vector3.UP,angle.x)
	var aim := yaw * Basis(Vector3.RIGHT,clampf(angle.y,-.96,.62))
	match kind:
		0:
			if not ARSENAL.GUNS.has(weapon):
				return
			if m.gun.id != weapon:
				m.gun.configure(weapon)
				m.visual.set_weapon(str(ARSENAL.GUNS[weapon].model))
			if not m.gun.fire_from(m, m.position+Vector3.UP*1.42+yaw.x*.24,aim,focused):
				return
			m.visual.trigger_shoot()
			Sfx.play_at(str(ARSENAL.GUNS[weapon].sound),m.position+Vector3.UP,-3.0,50.0)
			NetworkManager.cue.rpc("shot",id,Vector3(ARSENAL.GUNS.keys().find(weapon),0,0))
		1:
			if m.bat_wait>0:
				return
			m.bat_wait = .65
			m.visual.trigger_swing()
			NetworkManager.cue.rpc("swing",id,m.position)
			var best: Node3D = null
			var dist := 2.85
			for foe in get_tree().get_nodes_in_group("enemies"):
				var dif: Vector3 = foe.position-m.position
				if dif.length() < dist and (-yaw.z).dot(dif.normalized()) > .15:
					var q := PhysicsRayQueryParameters3D.create(m.position+Vector3.UP,foe.position+Vector3.UP,1)
					if m.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
						dist = dif.length()
						best = foe
			if best:
				best.take_damage(30.0,true)
				best.knockback(m.position,5.0)
		2:
			if m.fire_wait>0:
				return
			m.fire_wait = .8
			var bottle := Bottle.instantiate()
			get_parent().add_child(bottle)
			bottle.position = m.position + Vector3.UP*1.1-yaw.z*.8
			bottle.launch(-yaw.z,16.0)
		3:
			if m.heal_wait<=0:
				m.heal_wait = .5
				m.set_life(minf(100.0,m.health+45.0))
		4:
			_search_near_members(id)
		5:
			if m.scan_wait > 0.0:
				return
			m.scan_wait = 20.0
			var origin := m.position + Vector3.UP * 1.42 + yaw.x * 0.24
			var q := PhysicsRayQueryParameters3D.create(origin, origin - aim.z * 90.0, 3)
			player.order_focus(m.get_world_3d().direct_space_state.intersect_ray(q))

func _search_near_members(manual_id: int = 0) -> void:
	for box in crates:
		if box.searched or box.searching:
			continue
		for member in members.values():
			var range_limit := 2.8 if manual_id == member.member_id else 1.9
			if not member.dead and member.position.distance_to(box.global_position) < range_limit:
				box.begin_search(member)
				break

func _stats() -> PackedFloat32Array:
	var data := PackedFloat32Array([director.stage,director.wave,int(director.wave_active),director.wave_break,
		director.elapsed,director.hold_left,director.relay_charge,int(director._in_zone),int(director._contested),
		director.score,director.kills,int(director.boss_down),int(director.rush_sent),int(director.intro_active),director.task_mask,director.rushes])
	for box in crates:
		data.append(1.0 if box.searched else (clampf(box.search_progress/box.search_time,.01,.99) if box.searching else 0.0))
	data.append_array(director.lifeline.pack())
	return data

func _send_world() -> void:
	var people := PackedFloat32Array()
	var soldiers := PackedFloat32Array()
	var hostile := PackedFloat32Array()
	for id in NetworkManager.roster:
		var actor: CharacterBody3D = player if id == 1 else members.get(id)
		if actor == null:
			continue
		# Lejantta kullanılan sıra numarası korunur. ENet'in 32 bit kimliğini float'a dönüştürme.
		var slot: int = 0 if id == 1 else actor.slot
		people.append_array(PackedFloat32Array([slot,actor.position.x,actor.position.y,actor.position.z,actor.rotation.y,actor.health]))
	for bot in allies:
		soldiers.append_array(PackedFloat32Array([bot.position.x,bot.position.y,bot.position.z,bot.rotation.y,bot.health]))
	for foe in get_tree().get_nodes_in_group("enemies"):
		if not foe.has_meta("net_id"):
			next_foe += 1
			foe.set_meta("net_id", next_foe)
		hostile.append_array(PackedFloat32Array([foe.get_meta("net_id"),KINDS.find(foe.kind),foe.position.x,foe.position.y,
			foe.position.z,foe.rotation.y,foe.health,foe.max_health,int(foe.hunting),2 if foe._aim_left>0 else (3 if foe.ducked else int(foe.pending_hit>0 or foe._throw_left>0))]))
	NetworkManager.snapshot.rpc(_stats(),people,soldiers,hostile)

func apply_stats(s: PackedFloat32Array) -> void:
	if s.size()<16+crates.size():
		return
	if s[13]==0 and director.intro_active:
		director.skip_intro()
	director.stage = int(s[0])
	director.wave = int(s[1])
	director.wave_active = s[2]>0
	director.wave_break = s[3]
	director.elapsed = s[4]
	director.hold_left = s[5]
	director.relay_charge = s[6]
	director._in_zone = s[7]>0
	director._contested = s[8]>0
	director.score = int(s[9])
	director.kills = int(s[10])
	director.boss_down = s[11]>0
	director.rush_sent = s[12]>0
	director.task_mask = int(s[14])
	director.rushes = int(s[15])
	for i in range(crates.size()):
		var box := crates[i]
		var f := s[16+i]
		if f>=1 and not box.searched:
			box.searched = true
			box._open_lid()
			box._distribute_loot(player)
		box.searching = f>0 and f<1
		box.search_progress = f * box.search_time
	if s.size() >= 22 + crates.size():
		director.lifeline.unpack(s.slice(16 + crates.size()))
	if director.stage == 2:
		director._show_extract_beacon()
		director._update_hold_bar(director._in_zone)
	director._update_objective()
	director._update_alarm()

func apply_state(s: PackedFloat32Array, people: PackedFloat32Array, soldiers: PackedFloat32Array, hostile: PackedFloat32Array) -> void:
	apply_stats(s)
	for i in range(0,people.size(),6):
		var slot := int(people[i])
		var pos := Vector3(people[i+1],people[i+2],people[i+3])
		var hp := people[i+5]
		if slot==player.get_meta("team_slot",-1):
			_local_life(hp)
			if player.position.distance_to(pos)>3.0:
				player.position = pos
			continue
		for m in members.values():
			if m.slot == slot:
				m.destination = pos
				m.heading = people[i+4]
				m.set_life(hp)
	for i in range(mini(allies.size(),soldiers.size()/5)):
		var bot := allies[i]
		var k := i*5
		var pos := Vector3(soldiers[k],soldiers[k+1],soldiers[k+2])
		bot._visual.locomotion(pos.distance_to(bot.position)/PERIOD)
		bot.position = pos
		bot.rotation.y = soldiers[k+3]
		if soldiers[k+4]<=0 and not bot.downed:
			bot._go_down()
		elif soldiers[k+4]>0 and bot.downed:
			bot._recover()
		bot.health = soldiers[k+4]
	var seen := {}
	for i in range(0,hostile.size(),10):
		var id := int(hostile[i])
		seen[id] = true
		var pos := Vector3(hostile[i+2],hostile[i+3],hostile[i+4])
		if not enemies.has(id):
			var body := EnemyScene.instantiate()
			body.kind = KINDS[int(hostile[i+1])]
			body.faction = NetworkManager.get_opposing_side()
			body.position = pos
			get_parent().add_child(body)
			body.set_physics_process(false)
			enemies[id] = [body,pos,hostile[i+5],false]
		var row: Array = enemies[id]
		var foe: CharacterBody3D = row[0]
		row[1] = pos
		row[2] = hostile[i+5]
		if foe.health > hostile[i+6]:
			foe._visual().trigger_hit()
		foe.health = hostile[i+6]
		foe.max_health = hostile[i+7]
		foe.hunting = hostile[i+8]>0
		if hostile[i+9]==1 and not row[3]:
			foe._visual().trigger_swing()
		row[3] = hostile[i+9]==1
		foe.ducked = hostile[i+9]==3
		foe._visual().crouched = foe.ducked
		if hostile[i+9]==2:
			foe.laser_to(foe.global_position + Vector3.UP*1.2 - foe.global_basis.z*26.0,false)
		else:
			foe._laser_off()
	for id in enemies.keys():
		if not seen.has(id):
			var body: CharacterBody3D = enemies[id][0]
			body.remove_from_group("enemies")
			body.dead = true
			body.collision_layer = 0
			body._laser_off()
			body._visual().die()
			body.create_tween().tween_interval(2.0).finished.connect(body.queue_free)
			enemies.erase(id)

func _smooth_foes(delta: float) -> void:
	var t := 1.0-exp(-18.0*delta)
	for row in enemies.values():
		var foe: CharacterBody3D = row[0]
		var target: Vector3 = row[1]
		foe._visual().locomotion(minf(7.0,foe.position.distance_to(target)/PERIOD))
		foe.position = foe.position.lerp(target,t)
		foe.rotation.y = lerp_angle(foe.rotation.y,row[2],t)

func receive_cue(event: String, number: int, pos: Vector3) -> void:
	match event:
		"focus":
			player.show_marker(pos)
		"hurt":
			director.on_player_hit(number)
			director.show_attack_direction(pos-player.position)
			player.shake(.5)
		"shot","swing":
			if members.has(number):
				var m: CharacterBody3D = members[number]
				if event=="shot":
					# Atanın silahı da gelir: herkes elinde doğru silahı görür.
					var gun: String = ARSENAL.GUNS.keys()[clampi(int(pos.x),0,ARSENAL.GUNS.size()-1)]
					m.visual.set_weapon(str(ARSENAL.GUNS[gun].model))
					m.visual.trigger_shoot()
					Sfx.play_at(str(ARSENAL.GUNS[gun].sound),m.position+Vector3.UP,-3.0,50.0)
					var layer: Node = preload("res://scripts/iz_katmani.gd").of(get_tree().current_scene)
					if layer != null:
						layer.streak(m.visual.muzzle_point(),m.visual.muzzle_point()-m.global_basis.z*26.0,Color(1.0,0.72,0.34),0.028)
				else:
					m.visual.trigger_swing()
		"foe":
			if enemies.has(number):
				enemies[number][0].show_shot(pos)
		"reward":
			var bonus := PlayerProfile.reward_kill(number)
			director.kill_credits += bonus.y
		"fire":
			var bottle := Bottle.instantiate()
			get_parent().add_child(bottle)
			bottle.global_position = pos
			bottle._ignite()
