extends CharacterBody3D
## Müttefik asker (Bölüm 1): oyuncunun tarafından. Oyuncuyu kendi yerinde (sağ arka, sol arka,
## arka) izler, duvarı kapı/gediklerden dolaşır; 20 m içinde görüş hattındaki en yakın düşmana
## kısa seriler hâlinde ateş eder. Düşman nişancılar yakındaki müttefike de ateş eder; canı biten
## müttefik ölmez, yaralanıp yere çöker ve 15 sn sonra yarım canla yeniden kalkar.

const EFEKT := preload("res://scripts/efekt.gd")
const HUMAN_RAIDER := preload("res://scenes/enemies/HumanRaider.tscn")
## Oyuncunun yanlarında (kamerayı kapatmasınlar diye arkasında değil).
const SLOTS := [Vector3(2.8, 0, 0.6), Vector3(-2.8, 0, 0.6), Vector3(4.8, 0, 1.6), Vector3(-4.8, 0, 1.6)]
const RANGE := 20.0
const DAMAGE := 13.0
const MAX_HEALTH := 100.0
const RECOVER_TIME := 15.0

var slot := 0
var side := "defense"
var callsign := "ASKER"
var _player: Node3D
var _map: Node
var _visual: Node3D
var _planar := Vector2.ZERO
var _yaw := 0.0
var _scan := 0.0
var _cooldown := 1.0
var _burst := 0
var _enemy: Node3D
var _shot_flash := 0.0
var _tracer_mesh: BoxMesh
var _tracer_mat: StandardMaterial3D
var health := MAX_HEALTH
var downed := false
var _down_left := 0.0
var _tag: Label3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("allies")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.88
	add_child(shape)
	_visual = HUMAN_RAIDER.instantiate() as Node3D
	_visual.name = "Visual"
	_visual.set("model", "swat" if side == "attack" else "random_defender")
	_visual.set("mask_style", -2)
	_visual.set("weapon", "shotgun")
	add_child(_visual)
	var tag := Label3D.new()
	_tag = tag
	tag.text = callsign
	tag.font_size = 26
	tag.pixel_size = 0.004
	tag.visibility_range_begin = 6.0
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color("#6fb4ff") if side == "defense" else Color("#ff6a5c")
	tag.outline_size = 6
	tag.position = Vector3(0, 2.15, 0)
	tag.no_depth_test = false
	add_child(tag)
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.02, 0.02, 1.0)
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.85, 0.5)
	_cooldown = randf_range(0.6, 1.4)
	_yaw = rotation.y

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		_map = get_tree().get_first_node_in_group("karakol_map")
		return
	if downed:
		_down_left -= delta
		velocity = Vector3(0, 0.0 if is_on_floor() else velocity.y - 20.0 * delta, 0)
		move_and_slide()
		if _visual != null and _visual.has_method("locomotion"):
			_visual.locomotion(0.0, false)
		if _down_left <= 0.0:
			_recover()
		return
	_cooldown -= delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.3
		_enemy = _pick_enemy()
	var goal := _slot_position()
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() > 32.0:
		global_position = goal + Vector3.UP * 0.2
		to_goal = Vector3.ZERO
	var waypoint := Vector3.INF
	if _map != null and _map.has_method("route"):
		waypoint = _map.route(global_position, goal)
	var move_to := to_goal if waypoint == Vector3.INF else (waypoint - global_position) * Vector3(1, 0, 1)
	var desired := Vector2.ZERO
	var dist := move_to.length()
	var shooting := is_instance_valid(_enemy)
	if dist > 1.1:
		var speed := 5.6 if dist > 7.0 else 4.0
		if shooting:
			speed *= 0.6
		desired = Vector2(move_to.x, move_to.z) / dist * speed
	_planar = _planar.move_toward(desired, (14.0 if desired.length() > _planar.length() else 18.0) * delta)
	velocity.x = _planar.x
	velocity.z = _planar.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	# Yüz: çatışmada düşmana, yürürken gidiş yönüne, dururken oyuncunun baktığı yöne.
	var face := Vector3.ZERO
	if shooting:
		face = _enemy.global_position - global_position
	elif _planar.length() > 0.4:
		face = Vector3(_planar.x, 0, _planar.y)
	else:
		face = -_player.global_transform.basis.z
	face.y = 0.0
	if face.length() > 0.01:
		_yaw = lerp_angle(_yaw, atan2(-face.x, -face.z), 1.0 - exp(-9.0 * delta))
		rotation.y = _yaw
	if shooting and _cooldown <= 0.0:
		_fire()
	if _visual != null and _visual.has_method("locomotion"):
		_visual.locomotion(_planar.length(), shooting)

func _slot_position() -> Vector3:
	var basis := Basis(Vector3.UP, _player.rotation.y)
	return _player.global_position + basis * (SLOTS[slot % SLOTS.size()] as Vector3)

func _pick_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := RANGE
	var space := get_world_3d().direct_space_state
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node3D
		if enemy == null or not is_instance_valid(enemy) or bool(enemy.get("dead")):
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d >= best_d:
			continue
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.4, enemy.global_position + Vector3.UP * 1.1)
		q.exclude = [get_rid(), (enemy as CollisionObject3D).get_rid()]
		q.collision_mask = 1
		if not space.intersect_ray(q).is_empty():
			continue
		best = enemy
		best_d = d
	return best

func _fire() -> void:
	if _burst <= 0:
		_burst = randi_range(2, 3)
	_burst -= 1
	_cooldown = 0.22 if _burst > 0 else randf_range(1.3, 2.1)
	if _visual != null and _visual.has_method("trigger_shoot"):
		_visual.trigger_shoot()
	var d := global_position.distance_to(_enemy.global_position)
	var muzzle := global_position + Vector3.UP * 1.35 - global_transform.basis.z * 0.6
	var aim := _enemy.global_position + Vector3.UP * 1.1
	var hit := randf() < clampf(0.7 - d * 0.02, 0.3, 0.65)
	if hit and _enemy.has_method("take_damage"):
		_enemy.take_damage(DAMAGE, false, global_position)
	else:
		aim += Vector3(randf_range(-0.9, 0.9), randf_range(-0.3, 0.7), randf_range(-0.9, 0.9))
	_tracer(muzzle, aim)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_at("pistol", muzzle, -9.0, 40.0)

func _tracer(from: Vector3, to: Vector3) -> void:
	EFEKT.muzzle(get_tree().current_scene, from, (to - from).normalized(), 0.8, false)
	var line := MeshInstance3D.new()
	line.mesh = _tracer_mesh
	line.material_override = _tracer_mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(line)
	var length := from.distance_to(to)
	line.global_position = (from + to) * 0.5
	line.look_at_from_position(line.global_position, to, Vector3.UP)
	line.scale = Vector3(1, 1, length)
	get_tree().create_timer(0.06).timeout.connect(line.queue_free)

func take_damage(amount: float) -> void:
	if downed:
		return
	health -= amount
	if _visual != null and _visual.has_method("trigger_hit"):
		_visual.trigger_hit()
	if health <= 0.0:
		_go_down()

func _go_down() -> void:
	downed = true
	health = 0.0
	_enemy = null
	_planar = Vector2.ZERO
	_down_left = RECOVER_TIME
	if _visual != null:
		var tween := create_tween()
		tween.tween_property(_visual, "rotation:x", -1.35, 0.35).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(_visual, "position:y", 0.18, 0.35)
	if _tag != null:
		_tag.text = callsign + " • YARALI"
		_tag.modulate = Color("#ff4a42")
	var director := get_tree().get_first_node_in_group("director")
	if director != null and director.has_method("say"):
		director.say(callsign + " (telsiz)", "Vuruldum! Biraz toparlanayım, siz devam edin!", 3.5)

func _recover() -> void:
	downed = false
	health = MAX_HEALTH * 0.5
	_cooldown = 1.0
	if _visual != null:
		var tween := create_tween()
		tween.tween_property(_visual, "rotation:x", 0.0, 0.45).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(_visual, "position:y", 0.0, 0.45)
	if _tag != null:
		_tag.text = callsign
		_tag.modulate = Color("#6fb4ff") if side == "defense" else Color("#ff6a5c")
