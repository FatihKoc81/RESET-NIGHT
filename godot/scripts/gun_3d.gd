extends Node3D
## Atış hesabı: her mermi ışınla aranır, kafadan vuruş ayrı sayılır; iz, delik, kan ve toz çizilir.

signal fired
const EFEKT := preload("res://scripts/efekt.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
const LAYER := preload("res://scripts/iz_katmani.gd")
const HEAD_MULT := 2.0
const HEAD_RADIUS := 0.17
@export var damage_per_pellet:= 14.0
@export var pellet_count:= 6
@export var max_distance:= 32.0
@export var spread:= 0.07
@export var aim_assist_dot:= 0.975

var _cooldown:= 0.0
var interval:= 0.8
var id := "standard"
## Kameranın gördüğü nokta ile oyuncunun omuz hizası arasındaki siperi de denetle.
func _path(shooter: CharacterBody3D, origin: Vector3, direction: Vector3) -> Dictionary:
	var space := shooter.get_world_3d().direct_space_state
	var height := 0.91 if shooter.get("crouched") == true else 1.38
	var shoulder := shooter.global_position + Vector3.UP * height + shooter.global_basis.x * 0.20
	var skip := maxf(0.0, (shoulder - origin).dot(direction) - 0.30)
	var q := PhysicsRayQueryParameters3D.create(origin + direction * skip, origin + direction * max_distance, 3)
	q.exclude = [shooter.get_rid()]
	q.hit_from_inside = true
	var hit := space.intersect_ray(q)
	var stop: Vector3 = hit.position if not hit.is_empty() else q.to
	# Namlu karakter animasyonunda duvarın öbür tarafına taşabilir. Başlangıç kapsül içinde.
	q.from = shoulder
	q.to = stop
	q.collision_mask = 1
	var blocker := space.intersect_ray(q)
	if not blocker.is_empty() and blocker.position.distance_to(stop) > 0.04:
		blocker["blocked"] = true
		return blocker
	return hit

func sight(shooter: CharacterBody3D, camera: Camera3D) -> Dictionary:
	return _path(shooter, camera.global_position, -camera.global_basis.z)

func configure(gun_id: String) -> void:
	$Receiver.hide()
	$Barrel.hide()
	id = gun_id
	var g := ARSENAL.gun(gun_id)
	interval = float(g.interval)
	pellet_count = int(g.pellets)
	damage_per_pellet = float(g.damage)
	spread = float(g.spread)
	max_distance = float(g.range)
	aim_assist_dot = 0.985 if bool(g.auto) else 0.975

func _physics_process(delta: float) -> void:
	_cooldown = maxf(-0.02, _cooldown - delta)

func ready_to_fire() -> bool:
	return _cooldown <= 0.0

func fire(shooter: CharacterBody3D, camera: Camera3D, focused:= false) -> bool:
	if NetworkManager.live:
		if _cooldown > 0.0:
			return false
		NetworkManager.team.use(0)
		if not NetworkManager.is_host:
			_cooldown = maxf(0.02, interval + _cooldown)
			_client_streak(shooter, camera, focused)
			fired.emit()
			return true
	return fire_from(shooter,camera.global_position,camera.global_basis,focused)

## Konuk oyuncuda isabeti ev sahibi hesaplar; iz yalnız görüntüdür.
func _client_streak(shooter: CharacterBody3D, camera: Camera3D, focused: bool) -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * max_distance
	var hit := sight(shooter, camera)
	_streak(shooter, to if hit.is_empty() else hit.position)

func fire_from(shooter: CharacterBody3D, origin: Vector3, aim: Basis, focused: bool) -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = maxf(0.02, interval + _cooldown)
	var scene := get_tree().current_scene
	# Sadece ev sahibi veya tek kişilik oyun devriyeleri uyarır.
	for actor in get_tree().get_nodes_in_group("enemies"):
		if actor.has_method("investigate"):
			actor.investigate(shooter.global_position, 31.0 if id == "durbunlu" else (14.0 if id == "pistol" else 23.0))
	var layer: Node = LAYER.of(scene)
	var forward := -aim.z
	if not focused and MobileInputManager.assist and id != "durbunlu" and shooter.has_method("aim_spread"):
		forward = _assist_direction(shooter, origin, forward)
	var cone := (0.0016 if focused and id == "durbunlu" else spread * (0.38 if focused else 1.0))
	if shooter.has_method("aim_spread"):
		cone = shooter.aim_spread()
	var sounded:= false
	var splashes := 0
	var marks := 0
	for pellet in range(pellet_count):
		var jitter:= Vector3(randf_range( - cone, cone), randf_range( - cone * 0.7, cone * 0.7), 0.0)
		var direction:= (forward + aim * jitter).normalized()
		var hit := _path(shooter, origin, direction)
		if hit.is_empty():
			if pellet < 2:
				_streak(shooter, origin + direction * max_distance)
			continue
		var at: Vector3 = hit.position
		if pellet < 3:
			_streak(shooter, at)
		var body: Object = hit.collider
		if body.is_in_group("enemies"):
			var head := _is_head(body, origin, direction)
			if not sounded:
				Sfx.play_at("headshot" if head else "flesh", at, -2.0, 34.0)
				sounded = true
			if splashes < 2:
				EFEKT.blood(scene, at, -direction * 0.5 + Vector3.UP * 0.25, 1.35 if head else 1.0)
				splashes += 1
				if layer != null and randf() < 0.45:
					layer.pool(Vector3(at.x, body.global_position.y + 0.02, at.z) + Vector3(direction.x, 0, direction.z) * randf_range(0.5, 1.3), randf_range(0.35, 0.7))
			if head and body.has_method("mark_head"):
				body.mark_head()
			if body.has_method("vuruldu"):
				body.vuruldu(at, direction, 0.55 if pellet_count > 1 else 0.85)
			body.take_damage(damage_per_pellet * (HEAD_MULT if head else 1.0), true, shooter.global_position)
			if body.has_method("knockback"):
				body.knockback(shooter.global_position, 2.5 if pellet_count > 1 else 0.7)
		else:
			if marks < 3 and not hit.normal.is_zero_approx():
				marks += 1
				if layer != null and body is StaticBody3D:
					layer.hole(at, hit.normal, 0.17 if pellet_count == 1 else 0.12)
				if marks == 1 or pellet % 3 == 0:
					EFEKT.impact(scene, at, hit.normal)
				if marks == 1:
					Sfx.play_at("ricochet" if randf() < 0.2 else "wall", at, -8.0, 26.0)
	fired.emit()
	return true

func _streak(shooter: Node3D, to: Vector3) -> void:
	var layer: Node = LAYER.of(get_tree().current_scene)
	if layer == null:
		return
	var visual := shooter.get_node_or_null("Visual")
	if visual == null and "visual" in shooter:
		visual = shooter.visual
	var from: Vector3 = visual.muzzle_point() if visual != null and visual.has_method("muzzle_point") else global_position
	layer.streak(from, to, Color(1.0, 0.72, 0.34), 0.03 if pellet_count == 1 else 0.022)

func _is_head(enemy: Object, from: Vector3, direction: Vector3) -> bool:
	var visual: Node = enemy.get_node_or_null("Visual")
	if visual == null or not visual.has_method("head_point"):
		return false
	var to: Vector3 = visual.head_point() - from
	return (to - direction * to.dot(direction)).length() < HEAD_RADIUS * float(visual.scale.y)

func _assist_direction(shooter: CharacterBody3D, origin: Vector3, forward: Vector3) -> Vector3:
	# Zaten hedefin üzerindeysek kafadan vuruşu gövdeye indirme.
	var direct := _path(shooter, origin, forward)
	if not direct.is_empty() and (direct.collider as Node).is_in_group("enemies"):
		return forward
	var best:= forward
	var best_dot:= aim_assist_dot
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.get("dead") == true:
			continue
		var target_position: Vector3 = enemy.global_position + Vector3.UP * (0.8 if bool(enemy.get("ducked")) else 1.2)
		var to_enemy:= (target_position - origin).normalized()
		var alignment:= forward.dot(to_enemy)
		if alignment > best_dot and origin.distance_squared_to(target_position) <= minf(32.0, max_distance) ** 2:
			var hit := _path(shooter, origin, to_enemy)
			if hit.get("collider") != enemy:
				continue
			best_dot = alignment
			best = forward.lerp(to_enemy, 0.7).normalized()
	return best
