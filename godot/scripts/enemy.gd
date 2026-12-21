extends CharacterBody3D

const PerformanceTuning := preload("res://scripts/performance_tuning.gd")
## İnsan savaşçı AI. Tür ve karşı fraksiyon spawner tarafından add_child'dan ÖNCE atanır.
## Türler: walker (sopalı), runner (yumruklu, hızlı), brute (iri, sopalı), gunner (tabancalı,
## mesafe korur), boss (Bölüm 1 çete lideri "KASAP": iri, hücum eder).

const KIND_STATS := {
	"walker": {"health": 60.0, "speed": 2.3, "damage": 8.0, "points": 100, "scale": 1.0, "weapon": "bat"},
	"runner": {"health": 40.0, "speed": 3.9, "damage": 6.0, "points": 150, "scale": 0.97, "weapon": "none"},
	"brute": {"health": 190.0, "speed": 1.9, "damage": 18.0, "points": 300, "scale": 1.16, "weapon": "bat"},
	"gunner": {"health": 55.0, "speed": 2.6, "damage": 7.0, "points": 200, "scale": 1.0, "weapon": "pistol"},
	"boss": {"health": 650.0, "speed": 2.4, "damage": 22.0, "points": 1500, "scale": 1.2, "weapon": "bat"}
}
const GUNNER_MIN := 6.5
const GUNNER_MAX := 14.0
const SHOT_COOLDOWN := 1.7
## İnsansı hareket: ani başlayıp duran, anında dönen robot yerine hızlanan/yavaşlayan ve
## başını-gövdesini yumuşakça çeviren insan. Değerler m/s² ve rad/s cinsindendir.
const ACCEL := 12.0
const DECEL := 20.0
const TURN_RATE := 9.0
## Görüş ışını her karede değil bu aralıkla atılır (mobilde akıcılık için).
const LOS_INTERVAL := 0.12

@export var health := 60.0
@export var walk_speed := 2.0
@export var base_detection_range := 7.0
@export var hearing_range := 10.0
var kind := "walker"
var faction := "attack"
var attack_damage := 8.0
var points := 100
var max_health := 60.0
var target: Node3D
var attack_cooldown := 0.0
var shot_cooldown := 1.2
var stun_time := 0.0
var wander_direction := Vector3.ZERO
var wander_timer := 0.0
var pending_hit := -1.0
var knock := Vector3.ZERO
var dead := false
var strafe_sign := 1.0
var strafe_timer := 0.0
var charge_timer := 4.0
var charging := 0.0
var display_name := ""
## Dalga düşmanı: oyuncunun yerini bilir ve doğrudan üstüne gelir.
var hunting := false
var _planar := Vector2.ZERO
var _target_yaw := 0.0
var _los_timer := 0.0
var _los_cached := false
## Takılma denetimi: av peşindeki düşman 4 sn boyunca yerinden kıpırdamazsa görünmeyen
## başka bir noktaya taşınır. Duvar arkasında kalan tek düşman dalgayı sonsuza dek bekletiyordu.
var _stuck_check := 0.0
var _stuck_from := Vector3.ZERO
var _relocations := 0

func _enter_tree() -> void:
	# Görsel kendi _ready'sinde kurulur; türe göre modeli, silahı ve maskeyi önceden ayarla.
	var visual := get_node_or_null("Visual")
	if visual == null or visual.get("model") == null:
		return
	var stats: Dictionary = KIND_STATS.get(kind, KIND_STATS["walker"])
	visual.weapon = str(stats["weapon"])
	if faction == "defense":
		visual.model = "random_defender"
		visual.mask_style = -2
	else:
		visual.mask_style = -1
		match kind:
			"brute":
				visual.model = "raider_worker"
			"gunner":
				visual.model = ["raider_casual", "raider_punk_f", "swat"][randi() % 3]
			"boss":
				visual.model = "boss_suit"
				visual.mask_style = 4
			_:
				visual.model = "random_raider"

func _ready() -> void:
	# Katman 2: kamera kolu (maske 1) saldırganlara çarpıp kamerayı oyuncunun içine itmesin.
	collision_layer = 2
	collision_mask = 3
	add_to_group("enemies")
	add_to_group("human_raiders")
	add_to_group("faction_" + faction)
	target = get_tree().get_first_node_in_group("player")
	var stats: Dictionary = KIND_STATS.get(kind, KIND_STATS["walker"])
	var intensity := 0.0
	var director := get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		intensity = float(director.get_intensity())
	health = float(stats["health"]) * (1.0 + (0.0 if kind == "boss" else intensity * 0.5))
	max_health = health
	walk_speed = float(stats["speed"]) * (1.0 + intensity * 0.2)
	attack_damage = float(stats["damage"])
	points = int(stats["points"])
	hearing_range = 11.0 + intensity * 16.0
	if kind == "boss":
		display_name = "KASAP" if faction == "attack" else "YÜZBAŞI DEMİR"
		add_to_group("bosses")
	var body_scale := float(stats["scale"])
	var visual := get_node_or_null("Visual") as Node3D
	if visual != null:
		visual.scale = Vector3.ONE * body_scale
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is CapsuleShape3D:
		var capsule := (collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		capsule.radius = 0.36 * body_scale
		capsule.height = 1.8 * body_scale
		collision.shape = capsule
		collision.position.y = 0.9 * body_scale
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	shot_cooldown = randf_range(0.8, 2.0)
	_target_yaw = rotation.y
	# Görüş kontrolleri tüm düşmanlarda aynı karede toplanmasın.
	_los_timer = randf_range(0.0, LOS_INTERVAL)

func _visual() -> Node:
	return get_node_or_null("Visual")

func _physics_process(delta: float) -> void:
	if dead:
		if not is_on_floor():
			velocity = Vector3(0, velocity.y - 20.0 * delta, 0)
			move_and_slide()
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	stun_time = maxf(0.0, stun_time - delta)
	wander_timer -= delta
	_los_timer -= delta
	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player")
		return
	var player_dead := bool(target.get("dead"))
	var offset := target.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var shooting := false
	if pending_hit > 0.0:
		pending_hit -= delta
		if pending_hit <= 0.0 and not player_dead and distance <= (2.4 if kind == "boss" else 2.1):
			target.take_damage(attack_damage)
			_sfx_at("punch" if kind == "runner" else "hit", -4.0)
	if stun_time > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
	elif player_dead:
		_wander(delta)
	else:
		var detection_range := base_detection_range
		if target.get("flashlight_on"):
			detection_range *= 1.7
		var aware := hunting or (distance <= detection_range and _has_line_of_sight()) or distance <= hearing_range
		var waypoint := _route_waypoint() if aware else Vector3.INF
		if aware and waypoint != Vector3.INF:
			_go_to(waypoint)
		elif aware and distance > 0.01:
			if kind == "gunner":
				shooting = _gunner_behaviour(delta, offset, distance)
			else:
				_melee_behaviour(delta, offset, distance)
		else:
			_wander(delta)
	# Davranışlar hedef hızı yazar; gövde bu hıza insan gibi kademeli ulaşır ve kademeli durur.
	var desired := Vector2(velocity.x, velocity.z)
	var rate := ACCEL if desired.length() > _planar.length() else DECEL
	_planar = _planar.move_toward(desired, rate * delta)
	velocity.x = _planar.x + knock.x
	velocity.z = _planar.y + knock.z
	rotation.y = lerp_angle(rotation.y, _target_yaw, 1.0 - exp(-TURN_RATE * delta))
	for other in _neighbours():
		if other == self or not is_instance_valid(other):
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		var gap := away.length()
		if gap < 0.9 and gap > 0.001:
			velocity.x += away.x / gap * (0.9 - gap) * 5.0
			velocity.z += away.z / gap * (0.9 - gap) * 5.0
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_check_stuck(delta, distance, player_dead)
	_footsteps(delta, distance)
	var visual := _visual()
	if visual != null and visual.has_method("locomotion"):
		visual.locomotion(_planar.length(), shooting)

const MAG := 6
var _mag := MAG
var _reload_left := 0.0
var _cover := Vector3.INF

## Siper noktası: 9 m içindeki engelin oyuncuya göre arka yanı; yoksa INF.
func _pick_cover() -> Vector3:
	if not _map_checked:
		_map_checked = true
		_map = get_tree().get_first_node_in_group("karakol_map")
	if _map == null or not ("cover_points" in _map) or not is_instance_valid(target):
		return Vector3.INF
	var best := Vector3.INF
	var best_d := 9.0
	for c in _map.cover_points:
		var d := global_position.distance_to(c)
		if d < best_d:
			var away: Vector3 = (c - target.global_position)
			away.y = 0.0
			if away.length() < 3.0:
				continue
			best = c + away.normalized() * 1.5
			best_d = d
	return best

## Karakol duvarı: oyuncu duvarın öbür yanındaysa önce kapıya ya da gediğe yürür.
var _map: Node = null
var _map_checked := false

func _route_waypoint() -> Vector3:
	if not _map_checked:
		_map_checked = true
		_map = get_tree().get_first_node_in_group("karakol_map")
	if _map == null or not is_instance_valid(target):
		return Vector3.INF
	return _map.route(global_position, target.global_position)

func _go_to(point: Vector3) -> void:
	var offset := point - global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist < 0.05:
		return
	var direction := _steer_around_obstacles(offset / dist)
	_face(direction)
	var speed := walk_speed * (1.15 if kind == "runner" else 1.0)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

## Yakındaki düşmanın ayak sesi: arkadan yaklaşanı duyabilmek için. Uzaktakiler ses çıkarmaz.
var _stride := 0.0

func _footsteps(delta: float, distance: float) -> void:
	var speed := _planar.length()
	if distance > 12.0 or speed < 0.8 or not is_on_floor():
		return
	_stride += speed * delta
	if _stride >= 1.45:
		_stride = 0.0
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("step_at"):
			sfx.step_at(global_position, -15.0)

func _check_stuck(delta: float, distance: float, player_dead: bool) -> void:
	var should_close := distance > (GUNNER_MAX + 1.5 if kind == "gunner" else 2.2)
	if not hunting or player_dead or stun_time > 0.0 or not should_close:
		_stuck_check = 0.0
		_stuck_from = global_position
		return
	_stuck_check += delta
	if _stuck_check < 4.0:
		return
	_stuck_check = 0.0
	var moved := global_position.distance_to(_stuck_from)
	_stuck_from = global_position
	if moved >= 0.8:
		return
	var scene := get_tree().current_scene
	var spawner := scene.get_node_or_null("EnemySpawner") if scene != null else null
	var spot := Vector3.INF
	if spawner != null and spawner.has_method("_find_spawn_position") and _relocations < 3:
		if spawner.has_method("_entry_spawn_position"):
			spot = spawner._entry_spawn_position(faction)
		if spot == Vector3.INF:
			spot = spawner._find_spawn_position()
	if spot == Vector3.INF:
		# Yer bulunamazsa sessizce çekilir; dalga bitebilsin.
		remove_from_group("enemies")
		hunting = false
		queue_free()
		return
	_relocations += 1
	global_position = spot
	velocity = Vector3.ZERO
	_planar = Vector2.ZERO
	_stuck_from = spot

## Mermi izi ve kan damlası tüm düşmanlarda aynı ağ ve malzemeyi paylaşır;
## her atışta yeni malzeme oluşturmak telefonda takılma yapıyordu.
static var _tracer_mesh: BoxMesh
static var _blood_mesh: SphereMesh
static var _crowd_frame := -1
static var _crowd: Array[Node] = []

static func _ensure_fx() -> void:
	if _tracer_mesh != null:
		return
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.022, 0.022, 1.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.85, 0.45)
	_tracer_mesh.material = glow
	if not OS.has_feature("play_store"):
		_blood_mesh = SphereMesh.new()
		_blood_mesh.radius = 0.035
		_blood_mesh.height = 0.07
		_blood_mesh.radial_segments = 6
		_blood_mesh.rings = 3
		var blood := StandardMaterial3D.new()
		blood.albedo_color = Color(0.42, 0.02, 0.03)
		_blood_mesh.material = blood

## Kalabalık listesi karede bir kez alınır; her düşmanın ayrı ayrı istemesi gereksizdi.
func _neighbours() -> Array[Node]:
	var frame := Engine.get_physics_frames()
	if frame != _crowd_frame:
		_crowd_frame = frame
		_crowd = get_tree().get_nodes_in_group("enemies")
	return _crowd

func _hunters_left() -> int:
	var count := 0
	for other in _neighbours():
		if is_instance_valid(other) and bool(other.get("hunting")) and not bool(other.get("dead")):
			count += 1
	return count

func _face(direction: Vector3) -> void:
	_target_yaw = atan2(-direction.x, -direction.z)

func _melee_behaviour(delta: float, offset: Vector3, distance: float) -> void:
	var direction := offset / distance
	_face(direction)
	var speed := walk_speed
	if kind == "boss":
		charge_timer -= delta
		if charging > 0.0:
			charging -= delta
			speed = walk_speed * 2.6
		elif charge_timer <= 0.0 and distance > 4.0 and distance < 16.0:
			charge_timer = randf_range(5.0, 8.0)
			charging = 1.1
			_sfx_at("horn", -10.0)
	if distance > (1.7 if kind == "boss" else 1.45):
		direction = _steer_around_obstacles(direction)
		_face(direction)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		charging = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_cooldown <= 0.0:
			attack_cooldown = 1.6 if kind == "boss" else 1.25
			pending_hit = 0.45 if kind == "boss" else 0.38
			var visual := _visual()
			if visual != null and visual.has_method("trigger_swing"):
				visual.trigger_swing()
			_sfx_at("swing", -6.0)

## Tabancalı: 6.5–14 m arası kalır, yana kayar, görüş varsa ateş eder. Ateş ediyorsa true.
func _gunner_behaviour(delta: float, offset: Vector3, distance: float) -> bool:
	var direction := offset / distance
	# Şarjör bitince siper alıp doldurur: en yakın engelin oyuncuya göre arka yanına koşar.
	if _reload_left > 0.0:
		_reload_left -= delta
		if _cover != Vector3.INF and Vector2(global_position.x - _cover.x, global_position.z - _cover.z).length() > 0.7:
			_go_to(_cover)
		else:
			_face(direction)
			velocity.x = 0.0
			velocity.z = 0.0
		return false
	_face(direction)
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = randf_range(1.2, 2.6)
		strafe_sign = -strafe_sign
	var side := Vector3(-direction.z, 0.0, direction.x) * strafe_sign
	var move := Vector3.ZERO
	var sees := _has_line_of_sight()
	# Dalganın son kalanları uzakta oyalanmaz, oyuncunun üstüne gelir.
	var max_range := GUNNER_MAX
	if hunting and _hunters_left() <= 2:
		max_range = GUNNER_MIN + 1.5
	if distance > max_range or not sees:
		move = _steer_around_obstacles(direction)
	elif distance < GUNNER_MIN:
		move = (-direction * 0.8 + side * 0.4).normalized()
	else:
		move = side * 0.55
	velocity.x = move.x * walk_speed
	velocity.z = move.z * walk_speed
	if sees and distance <= GUNNER_MAX + 4.0 and shot_cooldown <= 0.0:
		shot_cooldown = SHOT_COOLDOWN + randf_range(-0.3, 0.5)
		_fire_at_target(distance)
		_mag -= 1
		if _mag <= 0:
			_mag = MAG
			_reload_left = randf_range(1.8, 2.4)
			_cover = _pick_cover()
			_sfx_at("reload", -9.0)
		return true
	return distance <= GUNNER_MAX and sees

func _fire_at_target(distance: float) -> void:
	var visual := _visual()
	if visual != null and visual.has_method("trigger_shoot"):
		visual.trigger_shoot()
	var muzzle := global_position + Vector3.UP * 1.35 - global_transform.basis.z * 0.55
	var victim := _shot_victim(distance, muzzle)
	if victim != target:
		distance = global_position.distance_to(victim.global_position)
	var aim := victim.global_position + Vector3.UP * 1.1
	var player_speed := 0.0
	if target is CharacterBody3D:
		player_speed = Vector2((target as CharacterBody3D).velocity.x, (target as CharacterBody3D).velocity.z).length()
	var hit_chance := clampf(0.78 - distance * 0.03 - player_speed * 0.05, 0.18, 0.75)
	var hit := randf() < hit_chance
	var end_point := aim
	if not hit:
		end_point += Vector3(randf_range(-1.2, 1.2), randf_range(-0.4, 0.9), randf_range(-1.2, 1.2))
	_tracer(muzzle, end_point)
	_sfx_at("pistol", -2.0)
	if hit:
		victim.take_damage(attack_damage)

## Oyuncudan belirgin biçimde daha yakında, görüş hattında ve ayakta bir müttefik varsa
## atışların yarısı ona gider.
func _shot_victim(player_distance: float, muzzle: Vector3) -> Node3D:
	if randf() > 0.5:
		return target
	var best: Node3D = null
	var best_d := player_distance - 2.0
	for a in get_tree().get_nodes_in_group("allies"):
		var ally := a as Node3D
		if ally == null or not is_instance_valid(ally) or bool(ally.get("downed")):
			continue
		var d := global_position.distance_to(ally.global_position)
		if d < best_d:
			best = ally
			best_d = d
	if best == null:
		return target
	var q := PhysicsRayQueryParameters3D.create(muzzle, best.global_position + Vector3.UP * 1.1)
	q.exclude = [get_rid(), (best as CollisionObject3D).get_rid()]
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return target
	return best

func _tracer(from: Vector3, to: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var length := from.distance_to(to)
	if length < 0.1:
		return
	_ensure_fx()
	var line := MeshInstance3D.new()
	line.mesh = _tracer_mesh
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(line)
	line.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	line.scale = Vector3(1.0, 1.0, length)
	get_tree().create_timer(0.07).timeout.connect(line.queue_free)
	if PerformanceTuning.is_mobile():
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.7, 0.35)
	flash.light_energy = 4.0
	flash.omni_range = 6.0
	scene.add_child(flash)
	flash.global_position = from
	get_tree().create_timer(0.06).timeout.connect(flash.queue_free)

func _steer_around_obstacles(direction: Vector3) -> Vector3:
	# Keep melee opponents from walking directly into walls, wrecks and barricades.
	var origin := global_position + Vector3.UP * 0.9
	var state := get_world_3d().direct_space_state
	var forward_query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.45)
	forward_query.exclude = [get_rid()]
	var forward_hit := state.intersect_ray(forward_query)
	if forward_hit.is_empty() or forward_hit.collider == target:
		return direction
	if attack_cooldown <= 0.0 and forward_hit.collider is Node and (forward_hit.collider as Node).is_in_group("built_cover"):
		var builder := get_tree().get_first_node_in_group("build_system")
		if builder != null:
			attack_cooldown = 1.1
			var visual := _visual()
			if visual != null and visual.has_method("trigger_swing"):
				visual.trigger_swing()
			builder.damage(forward_hit.collider, 45.0 if kind == "boss" else (28.0 if kind == "brute" else 16.0))
	var left := Vector3(-direction.z, 0.0, direction.x).normalized()
	var right := -left
	var left_query := PhysicsRayQueryParameters3D.create(origin, origin + left * 1.8)
	var right_query := PhysicsRayQueryParameters3D.create(origin, origin + right * 1.8)
	left_query.exclude = [get_rid()]
	right_query.exclude = [get_rid()]
	var left_clear := state.intersect_ray(left_query).is_empty()
	var right_clear := state.intersect_ray(right_query).is_empty()
	if left_clear and not right_clear:
		return (direction * 0.35 + left * 0.94).normalized()
	if right_clear and not left_clear:
		return (direction * 0.35 + right * 0.94).normalized()
	if left_clear and right_clear:
		return (direction * 0.35 + (left if strafe_sign > 0.0 else right) * 0.94).normalized()
	# Both sides are tight: slide along the nearer edge rather than pushing into the obstacle.
	return left if strafe_sign > 0.0 else right

func _has_line_of_sight() -> bool:
	if _los_timer > 0.0:
		return _los_cached
	_los_timer = LOS_INTERVAL
	_los_cached = _cast_line_of_sight()
	return _los_cached

func _cast_line_of_sight() -> bool:
	var from := global_position + Vector3.UP * 1.25
	var to := target.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.collider == target

func _wander(_delta: float) -> void:
	if wander_timer <= 0.0:
		wander_timer = randf_range(1.5, 3.5)
		# Gerçek biri sürekli yürümez: arada durup etrafı kollar.
		if randf() < 0.35:
			wander_direction = Vector3.ZERO
		else:
			var angle := randf() * TAU
			wander_direction = Vector3(cos(angle), 0, sin(angle))
	velocity.x = wander_direction.x * walk_speed * 0.35
	velocity.z = wander_direction.z * walk_speed * 0.35
	if wander_direction.length() > 0.1:
		_target_yaw = atan2(-wander_direction.x, -wander_direction.z)

func take_damage(amount: float) -> void:
	if dead:
		return
	health -= amount
	hunting = hunting or amount > 0.0
	if amount >= 3.0:
		_hit_fx()
		var visual := _visual()
		if visual != null and visual.has_method("trigger_hit") and kind != "boss":
			visual.trigger_hit()
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and player.has_method("on_hit_confirmed"):
		player.on_hit_confirmed(health <= 0.0)
	if health <= 0.0:
		_die()

func stun(duration: float) -> void:
	stun_time = maxf(stun_time, duration * (0.4 if kind == "boss" else 1.0))

func knockback(from_position: Vector3, force: float) -> void:
	var away := global_position - from_position
	away.y = 0.0
	if away.length() > 0.01:
		var resist := 0.35 if kind == "brute" else (0.15 if kind == "boss" else 1.0)
		knock = away.normalized() * force * resist

func _sfx_at(sound: String, volume_db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_at(sound, global_position + Vector3.UP, volume_db)

func _hit_fx() -> void:
	if OS.has_feature("play_store"):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var splash := CPUParticles3D.new()
	splash.one_shot = true
	splash.amount = 16
	splash.lifetime = 0.55
	splash.explosiveness = 1.0
	splash.direction = Vector3.UP
	splash.spread = 70.0
	splash.initial_velocity_min = 2.0
	splash.initial_velocity_max = 4.5
	splash.gravity = Vector3(0, -12, 0)
	_ensure_fx()
	splash.mesh = _blood_mesh
	scene.add_child(splash)
	splash.global_position = global_position + Vector3(0, 1.3, 0)
	splash.emitting = true
	get_tree().create_timer(1.0).timeout.connect(splash.queue_free)

func _die() -> void:
	if dead:
		return
	dead = true
	_planar = Vector2.ZERO
	knock = Vector3.ZERO
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	var saver := get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver):
		saver.register_enemy_kill()
	var director := get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		director.register_kill(points)
		if kind == "boss" and director.has_method("on_boss_down"):
			director.on_boss_down()
	_drop_loot()
	_sfx_at("death", -3.0)
	var visual := _visual()
	if visual != null and visual.has_method("die"):
		visual.die()
	var tween := create_tween()
	tween.tween_interval(4.0)
	if visual is Node3D:
		tween.tween_property(visual, "position:y", -0.6, 1.2)
	tween.tween_callback(queue_free)

func _drop_loot() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(player):
		return
	if kind == "boss":
		player.add_ammo(8)
		player.add_first_aid(1)
		return
	var roll := randf()
	var bonus := 0.12 if kind == "brute" else (0.18 if kind == "gunner" else 0.0)
	if roll < 0.24 + bonus:
		player.add_ammo(4 if kind == "brute" else 2)
	elif roll < 0.33 + bonus:
		player.add_first_aid(1)
	elif roll < 0.40 + bonus:
		player.add_molotov(1)
