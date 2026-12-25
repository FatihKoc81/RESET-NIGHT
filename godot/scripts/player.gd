extends CharacterBody3D

const BAT_DAMAGE:= 30.0
const BAT_COOLDOWN:= 0.7
const BAT_RANGE:= 2.8
const STUN_CHANCE:= 0.2
const MAG_SIZE:= 4
const RELOAD_DURATION:= 1.6
const MOLOTOV_SCENE:= preload("res://scenes/weapons/Molotov.tscn")
const FIRST_AID_HEAL:= 45.0
const VANGUARD_VISUAL:= preload("res://scenes/characters/VanguardSurvivor.tscn")
const HUMAN_MODEL_SCRIPT:= preload("res://scripts/human_model.gd")

@export var move_speed:= 5.2
@export var max_health:= 100.0
var health:= 100.0
var stamina:= 100.0
var bat_durability:= 100.0
var shotgun_ammo:= 4
var shotgun_reserve:= 24
var molotov_count:= 3
var bat_timer:= 0.0
var shotgun_timer:= 0.0
const SHELL_TIME:= 0.44
const SCAN_RANGE:= 32.0
const SCAN_COOLDOWN:= 20.0
var focused:= false
var scan_wait:= 0.0
var scan_time:= 0.0
var contacts: Array[Vector3] = []
var reload_timer:= 0.0
var invulnerable:= 0.0
var hud: Node
var flashlight_on:= true
var player_side:= "defense"
var nearby_loot: Node3D
var dead:= false
var bat_damage_mult:= 1.0

var controls_locked:= false
var _shake:= 0.0

var _recoil:= 0.0
var _pivot_base:= Vector3.ZERO


const CAMERA_RETURN_SPEED:= 5.0

const MOVE_ACCEL_FACTOR:= 10.0
var _camera_distance:= -1.0

@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var flashlight: SpotLight3D = $CameraPivot/Flashlight

func _ready() -> void:
	add_to_group("player")

	collision_mask = 3

	if is_instance_valid(camera):
		camera.make_current()

	var camera_arm:= get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	if is_instance_valid(camera_arm):
		camera_arm.add_excluded_object(get_rid())
		camera_arm.spring_length = 2.45
		camera_arm.margin = 0.18
	_apply_saved_character()
	var session_manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(session_manager):
		player_side = str(session_manager.player_side)
	health = max_health
	call_deferred("_find_hud")
	flashlight_on = flashlight.is_on
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input):
		mobile_input.is_flashlight_on = flashlight_on

	var gun:= get_node_or_null("WeaponPivot/Gun3D")
	if gun != null:
		for mesh in gun.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).visible = false
	var pivot:= get_node_or_null("CameraPivot") as Node3D
	if pivot != null:
		_pivot_base = pivot.position
	_apply_profile_upgrades()
	if NetworkManager.in_match:
		max_health = 100.0
		health = 100.0
	$InventoryManager.add_item("spiked_bat", 1)
	$InventoryManager.add_item("molotov", molotov_count)
	$InventoryManager.add_item("first_aid", 1 + _upgrade("medkit"))
	molotov_count = 0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _upgrade(id: String) -> int:
	var profile:= get_node_or_null("/root/PlayerProfile")
	if profile == null:
		return 0
	return int(profile.upgrade_level(id))

func _apply_profile_upgrades() -> void:
	max_health += 20.0 * _upgrade("armor")
	health = max_health
	shotgun_reserve += 8 * _upgrade("ammo")
	molotov_count += _upgrade("molotov")
	bat_damage_mult = 1.0 + 0.15 * _upgrade("bat")


func _apply_saved_character() -> void:
	var config:= ConfigFile.new()
	config.load("user://settings.cfg")
	var character:= str(config.get_value("player", "character", "leader"))

	var models:= {"vanguard": "swat", "sentinel": "defender_f", "scout": "raider_punk_f"}
	models["leader"] = "survivor"
	var old_visual:= get_node_or_null("Visual")
	if is_instance_valid(old_visual):
		remove_child(old_visual)
		old_visual.queue_free()
	var visual: Node3D
	if character == "vanguard":
		visual = VANGUARD_VISUAL.instantiate()
	else:
		visual = Node3D.new()
		visual.set_script(HUMAN_MODEL_SCRIPT)
		visual.set("model", models.get(character, "survivor"))
	var selected:= str(PlayerProfile.loadout.weapon)
	visual.set("weapon", "pistol" if selected == "pistol" else "shotgun")
	visual.set("outfit", PlayerProfile.loadout.outfit)
	visual.set("melee_prop", true)
	var gun = get_node("WeaponPivot/Gun3D")
	gun.configure(selected)
	visual.name = "Visual"
	add_child(visual)

func _find_hud() -> void:
	hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.set_health(health, max_health)

func _unhandled_input(event: InputEvent) -> void:
	if dead or controls_locked:
		return
	if event is InputEventMouseMotion and not OS.has_feature("mobile"):
		var sensitivity:= 0.0015 if focused else 0.003
		rotation.y -= event.relative.x * sensitivity
		$CameraPivot.rotation.x = clampf($CameraPivot.rotation.x - event.relative.y * sensitivity, deg_to_rad(-55), deg_to_rad(35))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		toggle_focus()

func toggle_focus() -> void:
	if dead or controls_locked:
		return
	focused = not focused
	_notify("Hassas nişan" if focused else "Serbest nişan")

func scan_area() -> void:
	if dead or controls_locked or scan_wait > 0.0:
		return
	scan_wait = SCAN_COOLDOWN
	scan_time = 4.0

	contacts.clear()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D and not enemy.is_queued_for_deletion() and global_position.distance_to(enemy.global_position) <= SCAN_RANGE:
			contacts.append(enemy.global_position)
	_notify("TARAMA  •  32 m içinde %d düşman" % contacts.size())

func _load_shell(delta: float) -> void:
	if reload_timer <= 0.0:
		return
	reload_timer = maxf(0.0, reload_timer - delta)
	if reload_timer > 0.0 or shotgun_reserve <= 0 or shotgun_ammo >= MAG_SIZE:
		return
	shotgun_ammo += 1
	shotgun_reserve -= 1
	_sfx("reload", -7.0)
	if shotgun_ammo < MAG_SIZE and shotgun_reserve > 0:
		reload_timer = SHELL_TIME
	else:
		_notify("Pompalı hazır")

func _visual() -> Node:
	return get_node_or_null("Visual")

func _sfx(sound: String, volume_db:= 0.0) -> void:
	var sfx:= get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound, volume_db)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func on_hit_confirmed(kill: bool) -> void:
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director) and director.has_method("hit_marker"):
		director.hit_marker(kill)

func _update_camera_fx(delta: float) -> void:
	var pivot:= get_node_or_null("CameraPivot") as Node3D
	if pivot == null:
		return
	_shake = maxf(0.0, _shake - delta * 2.8)
	var s:= _shake * _shake
	pivot.position = _pivot_base + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * s * 0.12
	_recoil = maxf(0.0, _recoil - delta * 4.5)
	if is_instance_valid(camera):
		camera.rotation.x = deg_to_rad(3.2) * _recoil * _recoil

func _process(delta: float) -> void:
	_smooth_camera_arm(delta)
	_auto_search()


func _smooth_camera_arm(delta: float) -> void:
	var arm:= get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	if arm == null or not is_instance_valid(camera):
		return
	var hit:= arm.get_hit_length()
	if _camera_distance < 0.0 or hit < _camera_distance:
		_camera_distance = hit
	else:
		_camera_distance = lerpf(_camera_distance, hit, 1.0 - exp( - CAMERA_RETURN_SPEED * delta))
	camera.position = Vector3(0.0, 0.0, _camera_distance)

func _physics_process(delta: float) -> void:
	_update_camera_fx(delta)
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= 20.0 * delta
		move_and_slide()
		return
	if controls_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
		move_and_slide()
		var idle_visual:= _visual()
		if idle_visual != null and idle_visual.has_method("locomotion"):
			idle_visual.locomotion(0.0)
		return
	bat_timer = maxf(0.0, bat_timer - delta)
	shotgun_timer = maxf(0.0, shotgun_timer - delta)
	invulnerable = maxf(0.0, invulnerable - delta)
	_load_shell(delta)
	scan_wait = maxf(0.0, scan_wait - delta)
	scan_time = maxf(0.0, scan_time - delta)
	if Input.is_action_just_pressed("focus_aim"):
		toggle_focus()
	if Input.is_action_just_pressed("scan_area"):
		scan_area()
	var input:= Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	var touch_magnitude:= 0.0
	if OS.has_feature("mobile") and is_instance_valid(mobile_input):
		touch_magnitude = mobile_input.move_vector.length()
		if touch_magnitude > 0.01:
			input = mobile_input.move_vector


	var gamepad_sprint: bool = is_instance_valid(mobile_input) and mobile_input.has_method("is_sprint_requested") and mobile_input.is_sprint_requested()
	var wants_sprint: bool = Input.is_key_pressed(KEY_SHIFT) or (OS.has_feature("mobile") and touch_magnitude >= 0.88) or gamepad_sprint
	var sprinting: bool = not focused and wants_sprint and input.length() > 0.08 and stamina > 1.0
	if sprinting:
		stamina = maxf(0.0, stamina - 30.0 * delta)
	else:
		stamina = minf(100.0, stamina + 19.0 * delta)
	var current_speed:= move_speed * (0.58 if focused else (1.55 if sprinting else 1.0))
	if is_instance_valid(camera):
		camera.fov = lerpf(camera.fov, 48.0 if focused else (68.0 if sprinting else 58.0), 1.0 - exp(-9.0 * delta))
	var direction:= (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	if input.length() > 0.08:
		var planar:= Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * current_speed, move_speed * MOVE_ACCEL_FACTOR * delta)
		velocity.x = planar.x
		velocity.z = planar.y
		var gamepad_active: bool = is_instance_valid(mobile_input) and mobile_input.has_gamepad()
		if not OS.has_feature("mobile") and not gamepad_active and not focused:
			rotation.y = lerp_angle(rotation.y, atan2( - direction.x, - direction.z), delta * 8.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_footsteps(delta, sprinting)
	var visual:= _visual()
	if visual != null and visual.has_method("locomotion"):
		visual.locomotion(Vector2(velocity.x, velocity.z).length(), shotgun_timer > 0.45)
	if Input.is_action_just_pressed("attack"):
		use_bat()
	if Input.is_action_just_pressed("throw_molotov"):
		throw_molotov()
	if Input.is_action_just_pressed("fire_shotgun"):
		fire_shotgun()
	if Input.is_action_just_pressed("reload"):
		reload_shotgun()
	if Input.is_action_just_pressed("toggle_flashlight"):
		toggle_flashlight()
	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("use_first_aid"):
		use_first_aid()


var _stride:= 0.0

func _footsteps(delta: float, sprinting: bool) -> void:
	var speed:= Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.6:
		_stride = 0.0
		return
	_stride += speed * delta
	var stride_len:= 1.75 if sprinting else 1.3
	if _stride >= stride_len:
		_stride -= stride_len
		var sfx:= get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("step"):
			sfx.step(-11.0 if sprinting else -14.0)

func add_ammo(amount: int) -> void:
	shotgun_reserve += amount
	_sfx("pickup", -8.0)
	_notify("+%d pompalı kartuşu" % amount)

func add_first_aid(amount: int) -> void:
	var overflow: int = $InventoryManager.add_item("first_aid", amount)
	if overflow < amount:
		_sfx("pickup", -8.0)
		_notify("İlk yardım kiti bulundu")

func add_molotov(amount: int) -> void:
	var overflow: int = $InventoryManager.add_item("molotov", amount)
	if overflow < amount:
		_notify("Molotof bulundu")


const AUTO_SEARCH_DISTANCE:= 1.9

func _auto_search() -> void:
	if dead or controls_locked or (NetworkManager.in_match and not NetworkManager.is_host):
		return
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container) or bool(container.searched) or bool(container.searching):
			continue
		var offset: Vector3 = global_position - container.global_position
		if Vector2(offset.x, offset.z).length() <= AUTO_SEARCH_DISTANCE:
			container.begin_search()
			_notify("Sandık açılıyor... yanında bekle")
			return

func interact() -> void:
	if dead or controls_locked:
		return
	if NetworkManager.live and not NetworkManager.is_host:
		NetworkManager.team.use(4)
		return
	var nearest: Node3D
	var nearest_distance:= 2.8
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container):
			continue
		var offset: Vector3 = global_position - container.global_position
		var distance:= Vector2(offset.x, offset.z).length()
		if distance < nearest_distance:
			nearest = container
			nearest_distance = distance
	if nearest:
		var model:= _visual()
		if model != null and model.has_method("trigger_interact") and not nearest.searched:
			model.trigger_interact()
		if nearest.searched:
			_notify("Bu sandık zaten arandı")
		elif nearest.searching:
			_notify("Sandık aranıyor...")
		else:
			nearest.begin_search()
			_notify("Sandık aranıyor... 2 saniye")
	else:
		_notify("Yakında aranabilir sandık yok")

func use_first_aid() -> void:
	if dead:
		return
	if health >= max_health:
		_notify("Sağlığın zaten dolu")
		return
	var bag:= $InventoryManager
	if bag.consume("first_aid"):
		if NetworkManager.live and not NetworkManager.is_host:
			NetworkManager.team.use(3)
		health = minf(max_health, health + FIRST_AID_HEAL)
		if is_instance_valid(hud):
			hud.set_health(health, max_health)
		_notify("İlk yardım kullanıldı: +45 sağlık")
	else:
		_notify("İlk yardım kitin yok")

func craft_item(recipe_id: String) -> void:
	if $InventoryManager.craft(recipe_id):
		_notify("Üretildi: " + str($InventoryManager.RECIPES[recipe_id].name))
	else:
		_notify("Malzeme yetersiz veya çanta dolu")

func toggle_flashlight() -> void:
	flashlight.toggle()
	flashlight_on = flashlight.is_on
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input):
		mobile_input.is_flashlight_on = flashlight_on
	_notify("Fener açık — düşman görüşü arttı" if flashlight_on else "Fener kapalı — gizlilik aktif")

func use_bat() -> void:
	if dead or controls_locked or bat_timer > 0.0:
		return
	bat_timer = BAT_COOLDOWN
	var visual:= get_node_or_null("Visual")
	if is_instance_valid(visual) and visual.has_method("trigger_swing"):
		visual.trigger_swing()
	_sfx("swing", -3.0)
	if NetworkManager.live:
		NetworkManager.team.use(1)
		if not NetworkManager.is_host:
			return
	var target:= _nearest_enemy(BAT_RANGE, true)
	var damage:= BAT_DAMAGE * bat_damage_mult
	if bat_durability <= 0.0:
		damage = 8.0
	if target:
		target.take_damage(damage, true)
		if target.has_method("knockback"):
			target.knockback(global_position, 5.0)
		var was_intact:= bat_durability > 0.0
		bat_durability = maxf(0.0, bat_durability - 0.5)
		if randf() < STUN_CHANCE:
			target.stun(1.0)
		_sfx("hit" if was_intact else "punch", -1.0)
		shake(0.35)

		if was_intact and bat_durability <= 0.0:
			_notify("Sopa kırıldı — yumruk: 8 hasar")

func throw_molotov() -> void:
	if dead:
		return
	if not $InventoryManager.consume("molotov"):
		_notify("Molotof kalmadı")
		return
	if NetworkManager.live and not NetworkManager.is_host:
		NetworkManager.team.use(2)
		return
	var bottle:= MOLOTOV_SCENE.instantiate()
	get_tree().current_scene.add_child(bottle)
	bottle.global_position = global_position + Vector3(0, 1.1, 0) - global_transform.basis.z * 0.8
	bottle.launch( - global_transform.basis.z, 16.0)
	_sfx("swing", -6.0)

func fire_shotgun() -> void:
	if dead or controls_locked or shotgun_timer > 0.0 or (reload_timer > 0.0 and shotgun_ammo == 0):
		return
	if shotgun_ammo <= 0:
		if shotgun_reserve > 0:
			reload_shotgun()
		else:
			_notify("Mermi bitti!")
		return
	var gun:= get_node_or_null("WeaponPivot/Gun3D")
	if not is_instance_valid(gun) or not gun.fire(self, camera, focused):
		return
	var was_reloading:= reload_timer > 0.0
	reload_timer = 0.0
	shotgun_timer = gun.interval
	shotgun_ammo -= 1
	var visual:= _visual()
	if visual != null and visual.has_method("trigger_shoot"):
		visual.trigger_shoot()
	_sfx("pistol" if PlayerProfile.loadout.weapon == "pistol" else "shotgun", 0.0)
	shake(0.38 if focused else 0.75)
	_recoil = 1.0
	if shotgun_ammo == 0 and not was_reloading:
		reload_shotgun()

func reload_shotgun() -> void:
	if dead or reload_timer > 0.0 or shotgun_ammo >= MAG_SIZE or shotgun_reserve <= 0:
		return
	reload_timer = SHELL_TIME
	var reload_visual:= _visual()
	if reload_visual != null and reload_visual.has_method("trigger_reload"):
		reload_visual.trigger_reload()
	_sfx("reload", -6.0)
	_notify("Dolduruluyor…")

func take_damage(amount: float, source:= Vector3.INF) -> void:
	if dead or invulnerable > 0.0:
		return
	health = maxf(0.0, health - amount)
	invulnerable = 0.65
	if not is_instance_valid(hud):
		_find_hud()
	if is_instance_valid(hud):
		hud.set_health(health, max_health)
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		director.on_player_hit(amount)
		if source.is_finite():
			director.show_attack_direction(source - global_position)
	shake(0.5)
	if health <= 0.0:
		_die()
		return
	var visual:= _visual()
	if visual != null and visual.has_method("trigger_hit") and randf() < 0.5:
		visual.trigger_hit()
	var saver:= get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver):
		saver.request_save()

func _die() -> void:
	dead = true
	_notify("ARINMA SENİ ALDI")
	var visual:= _visual()
	if visual != null and visual.has_method("die"):
		visual.die()
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		director.player_died()

func _nearest_enemy(max_range: float, frontal: bool = false) -> Node:
	var nearest: Node
	var best:= max_range
	var forward:= - global_transform.basis.z
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var to_enemy: Vector3 = enemy.global_position - global_position
		to_enemy.y = 0.0
		var distance:= to_enemy.length()
		if distance >= best:
			continue
		if frontal and distance > 0.6 and forward.dot(to_enemy / distance) < 0.2:
			continue
		best = distance
		nearest = enemy
	return nearest

func _notify(message: String) -> void:
	if not is_instance_valid(hud):
		_find_hud()
	if is_instance_valid(hud):
		hud.show_message(message)
