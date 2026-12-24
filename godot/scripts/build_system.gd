extends Node
## SAVUNMA tarafı kurma sistemi (Bölüm 1, karakol). Sakin anlarda (sandık aşaması ve dalga
## araları) ekranın altında KUM TORBASI / BETON BARİYER / TARET düğmeleri çıkar. Kurulan şey
## oyuncunun 3 m önüne, baktığı yöne konur. Bedeli İNŞA puanıdır: başta 6, her dalga sonunda +2.
## Taret 16 m içindeki, görüş hattındaki en yakın düşmana ateş eder (80 mermi).
## Kayıt, kurulu savunmaların canını ve kalan taret mühimmatını da içerir.

const COSTS := {"sandbag": 1, "barrier": 2, "turret": 3}
const NAMES := {"sandbag": "KUM TORBASI", "barrier": "BETON BARİYER", "turret": "TARET"}

var points := 6
var _layer: CanvasLayer
var _bar: HBoxContainer
var _info: Label
var _buttons := {}
var _director: Node
var _last_wave := 0
var _built: Array[Node3D] = []
var _turrets: Array[Dictionary] = []
var _sand: StandardMaterial3D
var _concrete: StandardMaterial3D
var _metal: StandardMaterial3D
var _bag_mesh: BoxMesh

const HP := {"sandbag": 140.0, "barrier": 240.0, "turret": 100.0}

func _ready() -> void:
	add_to_group("build_system")
	_director = get_parent()
	points = int(_director.plan.build)
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -270
	box.offset_right = 270
	box.offset_top = -150
	box.offset_bottom = -78
	box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(box)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 16)
	_info.add_theme_color_override("font_color", Color("#9fd0ff"))
	_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_info.add_theme_constant_override("outline_size", 5)
	box.add_child(_info)
	_bar = HBoxContainer.new()
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_theme_constant_override("separation", 10)
	box.add_child(_bar)
	for id in ["sandbag", "barrier", "turret"]:
		var b := Button.new()
		b.text = "%s  (%d)" % [NAMES[id], COSTS[id]]
		b.custom_minimum_size = Vector2(160, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.05, 0.1, 0.18, 0.82)
		style.border_color = Color(0.35, 0.6, 1.0, 0.9)
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", style)
		var pressed := style.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(0.15, 0.3, 0.55, 0.95)
		b.add_theme_stylebox_override("pressed", pressed)
		b.add_theme_stylebox_override("hover", style)
		b.pressed.connect(build.bind(id))
		_bar.add_child(b)
		_buttons[id] = b
	_sand = StandardMaterial3D.new()
	_sand.albedo_color = Color(0.47, 0.42, 0.3)
	_sand.roughness = 0.95
	_concrete = StandardMaterial3D.new()
	_concrete.albedo_color = Color(0.5, 0.5, 0.48)
	_concrete.roughness = 0.9
	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.15, 0.16, 0.17)
	_metal.metallic = 0.6
	_metal.roughness = 0.5
	_bag_mesh = BoxMesh.new()
	_bag_mesh.size = Vector3(0.74, 0.3, 0.44)

func _process(delta: float) -> void:
	var wave := int(_director.get("wave"))
	if wave > _last_wave:
		_last_wave = wave
	if bool(_director.get("wave_active")) == false and wave > 0 and wave == _last_wave and not has_meta("rewarded_%d" % wave):
		set_meta("rewarded_%d" % wave, true)
		points += 2
	var calm := bool(_director.allows_trickle()) and not get_tree().paused and not bool(_director.get("finished"))
	_layer.visible = calm
	if calm:
		_info.text = "SAVUNMA HAZIRLIĞI  •  İNŞA PUANI: %d  •  önüne kurulur" % points
		for id in _buttons:
			(_buttons[id] as Button).disabled = points < int(COSTS[id])
	for t in _turrets:
		_turret_tick(t, delta)

func build(id: String) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or points < int(COSTS[id]):
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var pos := player.global_position + forward * 3.0
	pos.y = 0.0
	var yaw := atan2(-forward.x, -forward.z)
	var size := Vector3(3.0, 1.1, 0.7) if id != "turret" else Vector3(1.2, 1.4, 1.2)
	if not _free(pos, yaw, size, player):
		_notify("Buraya kurulamaz: önün dolu.")
		return
	points -= int(COSTS[id])
	_place(id,pos,yaw)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("pickup", -6.0)
	_notify("%s kuruldu." % NAMES[id])

func _free(pos: Vector3, yaw: float, size: Vector3, player: Node3D) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y - 0.3, size.z)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, size.y * 0.5 + 0.2, 0))
	q.exclude = [(player as CollisionObject3D).get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _body(pos: Vector3, yaw: float, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	get_tree().current_scene.add_child(body)
	return body

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, rot := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _sandbags(pos: Vector3, yaw: float) -> Node3D:
	var body := _body(pos, yaw, Vector3(3.0, 1.0, 0.6))
	for row in range(3):
		var count := 4 if row % 2 == 0 else 3
		for i in range(count):
			var x := (float(i) - float(count - 1) * 0.5) * 0.76
			_mesh(body, _bag_mesh, _sand, Vector3(x, 0.17 + row * 0.31, 0.0), 0.06 * float((i + row) % 3 - 1))
	return body

func _barrier(pos: Vector3, yaw: float) -> Node3D:
	var body := _body(pos, yaw, Vector3(3.0, 1.1, 0.7))
	var low := BoxMesh.new()
	low.size = Vector3(3.0, 0.4, 0.7)
	var high := BoxMesh.new()
	high.size = Vector3(3.0, 0.7, 0.34)
	_mesh(body, low, _concrete, Vector3(0, 0.2, 0))
	_mesh(body, high, _concrete, Vector3(0, 0.75, 0))
	return body

func _turret(pos: Vector3, yaw: float) -> Node3D:
	var body := _body(pos, yaw, Vector3(1.0, 1.3, 1.0))
	var leg := BoxMesh.new()
	leg.size = Vector3(0.08, 1.0, 0.08)
	for a in [0.0, 2.1, 4.2]:
		var mi := MeshInstance3D.new()
		mi.mesh = leg
		mi.material_override = _metal
		mi.position = Vector3(sin(a) * 0.35, 0.45, cos(a) * 0.35)
		mi.rotation = Vector3(cos(a) * 0.35, 0, -sin(a) * 0.35)
		body.add_child(mi)
	var head := Node3D.new()
	head.position = Vector3(0, 1.05, 0)
	body.add_child(head)
	var box := BoxMesh.new()
	box.size = Vector3(0.36, 0.3, 0.7)
	_mesh(head, box, _metal, Vector3.ZERO)
	var barrel := BoxMesh.new()
	barrel.size = Vector3(0.08, 0.08, 0.7)
	_mesh(head, barrel, _metal, Vector3(0, 0.02, -0.65))
	var lamp := StandardMaterial3D.new()
	lamp.emission_enabled = true
	lamp.emission = Color(0.2, 1.0, 0.4)
	lamp.albedo_color = Color(0.2, 1.0, 0.4)
	var dot := BoxMesh.new()
	dot.size = Vector3(0.06, 0.06, 0.06)
	_mesh(head, dot, lamp, Vector3(0, 0.18, 0.2))
	_turrets.append({"body": body, "head": head, "ammo": 80, "cool": 0.5, "lamp": lamp})
	return body

func _turret_tick(t: Dictionary, delta: float) -> void:
	var body := t["body"] as Node3D
	if not is_instance_valid(body) or int(t["ammo"]) <= 0:
		return
	t["cool"] = float(t["cool"]) - delta
	var head := t["head"] as Node3D
	var muzzle := head.global_position
	var best: Node3D = null
	var best_d := 16.0
	var space := body.get_world_3d().direct_space_state
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node3D
		if enemy == null or bool(enemy.get("dead")):
			continue
		var d := muzzle.distance_to(enemy.global_position)
		if d < best_d:
			best = enemy
			best_d = d
	if best == null:
		return
	var aim := best.global_position + Vector3.UP * 1.1
	var flat := aim - muzzle
	head.global_rotation.y = lerp_angle(head.global_rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-8.0 * delta))
	if float(t["cool"]) > 0.0:
		return
	var q := PhysicsRayQueryParameters3D.create(muzzle, aim)
	q.exclude = [(body as CollisionObject3D).get_rid(), (best as CollisionObject3D).get_rid()]
	q.collision_mask = 1
	if not space.intersect_ray(q).is_empty():
		t["cool"] = 0.3
		return
	t["cool"] = 0.45
	t["ammo"] = int(t["ammo"]) - 1
	if randf() < 0.6 and best.has_method("take_damage"):
		best.take_damage(8.0, true, muzzle)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play_at("pistol", muzzle, -10.0, 35.0)
	if int(t["ammo"]) <= 0:
		(t["lamp"] as StandardMaterial3D).emission = Color(1.0, 0.15, 0.1)
		(t["lamp"] as StandardMaterial3D).albedo_color = Color(1.0, 0.15, 0.1)

## Düşmanlar yollarındaki siperleri döverek yıkar. Yarı canın altında siper çöker gibi alçalır.
func damage(node: Node3D, amount: float) -> void:
	if not is_instance_valid(node) or not node.has_meta("hp"):
		return
	var hp := float(node.get_meta("hp")) - amount
	node.set_meta("hp", hp)
	var ratio := hp / maxf(1.0, float(node.get_meta("max_hp")))
	for child in node.get_children():
		if child is Node3D and not (child is CollisionShape3D):
			(child as Node3D).scale.y = clampf(0.55 + ratio * 0.45, 0.55, 1.0)
	var sfx := get_node_or_null("/root/Sfx")
	if hp > 0.0:
		if sfx != null and sfx.has_method("play_at"):
			sfx.play_at("hit", node.global_position, -8.0, 30.0)
		return
	if sfx != null and sfx.has_method("play_at"):
		sfx.play_at("explosion", node.global_position, -14.0, 40.0)
	var map := get_tree().get_first_node_in_group("karakol_map")
	if map != null and "cover_points" in map:
		map.cover_points.erase(node.global_position)
	for t in _turrets:
		if t["body"] == node:
			_turrets.erase(t)
			break
	_built.erase(node)
	_notify("%s yıkıldı!" % NAMES.get(str(node.get_meta("build_id")), "Siper"))
	node.queue_free()

func _notify(text: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("_notify"):
		player._notify(text)


func _place(id: String,pos: Vector3,yaw: float) -> Node3D:
	var node: Node3D
	match id:
		"sandbag":
			node = _sandbags(pos, yaw)
		"barrier":
			node = _barrier(pos, yaw)
		_:
			node = _turret(pos, yaw)
	_built.append(node)
	node.add_to_group("built_cover")
	node.set_meta("build_id", id)
	node.set_meta("hp", float(HP.get(id, 120.0)))
	node.set_meta("max_hp", float(HP.get(id, 120.0)))
	var map := get_tree().get_first_node_in_group("karakol_map")
	if map != null and "cover_points" in map:
		map.cover_points.append(pos)
	return node

func checkpoint() -> Dictionary:
	var structures := []
	for node in _built:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var ammo := 0
		for t in _turrets:
			if is_instance_valid(t.body) and t.body == node:
				ammo = t.ammo
		structures.append([node.get_meta("build_id"),node.position.x,node.position.z,node.rotation.y,node.get_meta("hp"),ammo])
	return {"points":points,"items":structures}

func restore(data: Dictionary, complete: int) -> void:
	points = clampi(int(data.get("points",6)),0,20)
	for w in range(1,complete+1):
		set_meta("rewarded_%d" % w,true)
	for row in data.get("items",[]):
		if row is Array and row.size()==6 and COSTS.has(row[0]):
			var node := _place(row[0],Vector3(row[1],0,row[2]),float(row[3]))
			node.set_meta("hp",clampf(float(row[4]),1.0,HP[row[0]]))
			if row[0] == "turret":
				_turrets.back().ammo = clampi(int(row[5]),0,80)
