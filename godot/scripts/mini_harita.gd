extends Control
## Yuvarlak küçük harita: gerçek haritanın kuşbakışı çizimi, oyuncunun baktığı yöne döner.
## Ateş eden düşman kısa süre, tarama ise dört saniye boyunca kırmızı nokta bırakır.

const WORLD := 48.0
const RANGE := 27.0
const AMBER := Color("#ffb648")
const RED := Color("#ff4a3a")
const FONTS := preload("res://scripts/ui_fonts.gd")

var radius := 84.0
var _player: Node3D
var _director: Node
var _map: Texture2D
var _heading := 0.0
var _tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func setup(value: float) -> void:
	radius = value
	size = Vector2(value, value) * 2.0

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group("director")
	if _map == null and is_instance_valid(_director):
		_map = load("res://assets/ship/mini_gemi.jpg") if _director.plan.get("ship",false) else load("res://assets/arayuz/mini_%s.jpg" % ("liman" if bool(_director.harbor) else "karakol"))
	_tick -= delta
	if _tick <= 0.0:
		# Saniyede 30 çizim yeter.
		_tick = 0.033
		queue_redraw()

func _spot(at: Vector3) -> Vector2:
	var d := at - _player.global_position
	return Vector2(d.x, d.z).rotated(_heading) * radius / RANGE

func _draw() -> void:
	if not is_instance_valid(_player) or _map == null:
		return
	_heading = _player.global_rotation.y
	var c := size * 0.5
	var at := _player.global_position
	draw_circle(c, radius + 5.0, Color(0.02, 0.025, 0.035, 0.75))
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in range(48):
		var dir := Vector2.from_angle(TAU * float(i) / 48.0)
		points.append(c + dir * radius)
		var w := dir.rotated(-_heading) * RANGE + Vector2(at.x, at.z)
		uvs.append(w / (WORLD * 2.0) + Vector2(0.5, 0.5))
	draw_colored_polygon(points, Color(1.25, 1.3, 1.35, 0.92), uvs, _map)
	# Görüş konisi
	var cone := PackedVector2Array([c])
	for i in range(9):
		cone.append(c + Vector2.UP.rotated(deg_to_rad(-34.0 + 8.5 * i)) * radius * 0.96)
	draw_colored_polygon(cone, Color(0.75, 0.88, 1.0, 0.13))
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if is_instance_valid(container) and not bool(container.searched):
			_mark(c + _spot(container.global_position), AMBER, 4.5, true)
	for ally in get_tree().get_nodes_in_group("allies") + get_tree().get_nodes_in_group("teammates"):
		if is_instance_valid(ally):
			_mark(c + _spot(ally.global_position), Color("#62c6ff"), 3.8)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or bool(enemy.dead):
			continue
		var p := _spot(enemy.global_position)
		var near := p.length() < radius * 0.42 and bool(enemy.hunting)
		var loud := 1.0 - clampf(float(Engine.get_physics_frames() - int(enemy.last_shot_frame)) / 110.0, 0.0, 1.0)
		if near or loud > 0.0:
			var q := c + p.limit_length(radius - 6.0)
			draw_circle(q, 4.4, Color(RED, 1.0 if near else loud))
			if loud > 0.0:
				draw_arc(q, 4.0 + (1.0 - loud) * 13.0, 0, TAU, 20, Color(RED, loud * 0.8), 1.6, true)
	if _player.marker_left > 0.0:
		var mark := c + _spot(_player.squad_marker).limit_length(radius - 10.0)
		draw_arc(mark, 9.0, 0, TAU, 24, Color.WHITE, 2.0, true)
		_mark(mark, Color("#ff5033"), 5.0, true)
	if float(_player.scan_time) > 0.0:
		var k: float = _player.scan_time
		var mint := Color("#7dffd4")
		draw_arc(c, radius * fmod(4.0 - k, 1.0), 0, TAU, 48, Color(mint, 0.7), 2.0, true)
		for point in _player.contacts:
			draw_circle(c + _spot(point).limit_length(radius - 6.0), 4.4, Color(1.0, 0.35, 0.2, minf(1.0, k)))
	if is_instance_valid(_director):
		if _director.lifeline.visible:
			var point := c + _spot(_director.lifeline.site).limit_length(radius - 10.0)
			var tint := Color("#52e5dd")
			draw_circle(point, 8.0, Color("#092c39"))
			draw_arc(point, 7, 0, TAU, 20, tint, 1.5, true)
			draw_line(point + Vector2.LEFT * 4, point + Vector2.RIGHT * 4, tint, 2.4)
			draw_line(point + Vector2.UP * 4, point + Vector2.DOWN * 4, tint, 2.4)
		var goal: Vector3 = _director.get_objective_position()
		if goal != Vector3.INF:
			_mark(c + _spot(goal).limit_length(radius - 9.0), AMBER, 7.0, true)
	draw_arc(c, radius, 0, TAU, 72, Color(0.85, 0.89, 0.93, 0.75), 2.4, true)
	draw_arc(c, radius + 4.0, 0, TAU, 72, Color(0.85, 0.89, 0.93, 0.16), 1.2, true)
	var north := c + Vector2.UP.rotated(_heading) * (radius - 1.0)
	draw_circle(north, 9.0, Color(0.05, 0.06, 0.08, 0.95))
	draw_string(FONTS.body(), north + Vector2(-4.2, 5.2), "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ff8a5c"))
	var arrow := PackedVector2Array([c + Vector2(0, -9.5), c + Vector2(6.8, 7.0), c + Vector2(0, 3.2), c + Vector2(-6.8, 7.0)])
	draw_colored_polygon(arrow, Color.WHITE)
	arrow.append(arrow[0])
	draw_polyline(arrow, Color(0, 0, 0, 0.7), 1.4, true)

func _mark(p: Vector2, color: Color, r: float, diamond := false) -> void:
	if p.distance_to(size * 0.5) > radius - 3.0:
		return
	if diamond:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r - 1.5), p + Vector2(r + 1.5, 0), p + Vector2(0, r + 1.5), p + Vector2(-r - 1.5, 0)]), Color(0, 0, 0, 0.7))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), color)
	else:
		draw_circle(p, r + 1.3, Color(0, 0, 0, 0.7))
		draw_circle(p, r, color)
