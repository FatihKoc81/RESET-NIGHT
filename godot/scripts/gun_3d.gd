extends Node3D


signal fired
const EFEKT := preload("res://scripts/efekt.gd")
@export var damage_per_pellet:= 14.0
@export var pellet_count:= 6
@export var max_distance:= 32.0
@export var spread:= 0.07
@export var aim_assist_dot:= 0.975

var _cooldown:= 0.0
var interval:= 0.8

func configure(id: String) -> void:
	$Receiver.hide()
	$Barrel.hide()
	interval = 0.32 if id == "pistol" else 0.8
	pellet_count = 1 if id == "pistol" else (8 if id == "breach" else 6)
	damage_per_pellet = 46.0 if id == "pistol" else 14.0
	spread = 0.008 if id == "pistol" else (0.043 if id == "breach" else 0.07)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)

func fire(shooter: CharacterBody3D, camera: Camera3D, focused:= false) -> bool:
	if NetworkManager.live:
		if _cooldown > 0.0:
			return false
		NetworkManager.team.use(0)
		if not NetworkManager.is_host:
			_cooldown = interval
			_muzzle_flash()
			fired.emit()
			return true
	return fire_from(shooter,camera.global_position,camera.global_basis,focused)

func fire_from(shooter: CharacterBody3D, origin: Vector3, aim: Basis, focused: bool) -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = interval
	var forward := -aim.z
	if not focused:
		forward = _assist_direction(origin, forward)
	var cone:= spread * (0.38 if focused else 1.0)
	var sounded:= false
	var splashes := 0
	for pellet in range(pellet_count):
		var jitter:= Vector3(randf_range( - cone, cone), randf_range( - cone * 0.7, cone * 0.7), 0.0)
		var direction:= (forward + aim * jitter).normalized()
		var query:= PhysicsRayQueryParameters3D.create(origin, origin + direction * max_distance)
		query.exclude = [shooter.get_rid()]
		query.collision_mask = 3
		var hit:= shooter.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider.is_in_group("enemies"):
			if not sounded:
				Sfx.play_at("hit", hit.position, -4.0, 28.0)
				sounded = true
			if splashes < 2:
				EFEKT.blood(get_tree().current_scene, hit.position, -direction * 0.4 + Vector3.UP * 0.3)
				splashes += 1
			hit.collider.take_damage(damage_per_pellet, true, shooter.global_position)
			if hit.collider.has_method("knockback"):
				hit.collider.knockback(shooter.global_position, 2.5)
		elif not hit.is_empty() and pellet % 3 == 0:
			EFEKT.impact(get_tree().current_scene, hit.position, hit.normal)
	_muzzle_flash()
	fired.emit()
	return true

func _assist_direction(origin: Vector3, forward: Vector3) -> Vector3:
	var best:= forward
	var best_dot:= aim_assist_dot
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var target_position: Vector3 = enemy.global_position + Vector3.UP * 1.2
		var to_enemy:= (target_position - origin).normalized()
		var alignment:= forward.dot(to_enemy)
		if alignment > best_dot:
			best_dot = alignment
			best = forward.lerp(to_enemy, 0.7).normalized()
	return best

func _muzzle_flash() -> void:
	var dir := -global_transform.basis.z
	EFEKT.muzzle(get_tree().current_scene, global_transform * Vector3(0, 0.02, -0.8), dir)
