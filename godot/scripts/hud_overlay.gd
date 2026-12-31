extends Control
## Alt ortada can ve nefes, üstte pusula, hedef işareti, ekran dışı düşman uyarıları, kol ipucu.

const ICONS:= preload("res://scripts/hud_icons.gd")
const FONTS:= preload("res://scripts/ui_fonts.gd")
const AMBER:= Color("#ffb648")
const THREAT_RANGE:= 14.0
const COMPASS:= {0: "K", 45: "KD", 90: "D", 135: "GD", 180: "G", 225: "GB", 270: "B", 315: "KB"}

var _player: Node3D
var _director: Node
var _hud: Node
var _t:= 0.0
var _trail:= 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hud = get_parent()

func _process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group("director")
	if is_instance_valid(_player):
		var ratio:= float(_player.get("health")) / maxf(1.0, float(_player.get("max_health")))
		_trail = ratio if ratio > _trail else move_toward(_trail, ratio, delta * 0.45)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(_player):
		return
	_draw_status()
	var camera:= get_viewport().get_camera_3d()
	if camera != null and not get_tree().paused:
		# Pusula ve kenar göstergeleri aynı karede aynı hedefleri kullanır.
		var enemies := get_tree().get_nodes_in_group("enemies")
		var goal: Vector3 = _director.get_objective_position() if is_instance_valid(_director) else Vector3.INF
		_draw_compass(camera, enemies, goal)
		_draw_objective(camera, goal)
		_draw_threats(camera, enemies)
		_draw_radio(camera)
	if is_instance_valid(_hud) and not bool(_hud.get("touch_mode")):
		_draw_pad_prompt()

func _slab(box: Rect2, cut: float, color: Color) -> void:
	if box.size.x < 1.0:
		return
	var k:= minf(cut, box.size.x)
	draw_colored_polygon(PackedVector2Array([box.position + Vector2(k, 0), Vector2(box.end.x, box.position.y), box.end - Vector2(k, 0) if box.size.x > k else box.end, Vector2(box.position.x, box.end.y)]), color)

## Can: rakiplerdeki gibi alt ortada, silah kartlarının altında. Duruş simgesi solunda.
func _draw_status() -> void:
	var ratio:= clampf(float(_player.get("health")) / maxf(1.0, float(_player.get("max_health"))), 0.0, 1.0)
	var stamina:= clampf(float(_player.get("stamina")) / 100.0, 0.0, 1.0)
	var low:= ratio < 0.3
	var color:= Color("#f2f4f5") if ratio > 0.6 else Color("#ffc65c")
	if low:
		color = Color("#ff4a3a").lerp(Color("#ff9a80"), 0.5 + 0.5 * sin(_t * 7.0))
	var wide:= 360.0
	var x:= size.x * 0.5 - wide * 0.5
	var y:= size.y - 40.0
	_slab(Rect2(x - 3.0, y - 3.0, wide + 6.0, 19.0), 7.0, Color(0.02, 0.025, 0.035, 0.72))
	if _trail > ratio:
		_slab(Rect2(x, y, wide * clampf(_trail, 0.0, 1.0), 13.0), 5.0, Color(1.0, 0.35, 0.22, 0.75))
	_slab(Rect2(x, y, wide * ratio, 13.0), 5.0, color)
	for i in range(1, 4):
		draw_line(Vector2(x + wide * 0.25 * i, y), Vector2(x + wide * 0.25 * i, y + 13.0), Color(0, 0, 0, 0.4), 1.5)
	_slab(Rect2(x, y + 19.0, wide * stamina, 4.0), 2.0, Color(1.0, 0.75, 0.3, 0.9) if stamina > 0.27 else Color(1.0, 0.4, 0.25, 0.9))
	ICONS.draw_icon(self, "egil" if bool(_player.get("crouched")) else "kalk", Vector2(x - 28.0, y + 6.0), 19.0, Color(1, 1, 1, 0.92))
	var text:= str(ceili(float(_player.get("health"))))
	draw_string_outline(FONTS.title(), Vector2(x + wide + 12.0, y + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.7))
	draw_string(FONTS.title(), Vector2(x + wide + 12.0, y + 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)

func _bearing(rel: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(rel.x, -rel.z)), 360.0)

## Pusula şeridi: yönler, hedef ve az önce ateş eden düşmanlar.
func _draw_compass(camera: Camera3D, enemies: Array, goal: Vector3) -> void:
	var facing:= _bearing(-camera.global_basis.z)
	var c:= Vector2(size.x * 0.5, 20.0)
	var half:= 210.0
	var span:= 62.0
	var font:= FONTS.body()
	for i in range(14):
		var shade:= 0.42 * (1.0 - absf(float(i) - 6.5) / 7.0)
		draw_rect(Rect2(c.x - half + half * 2.0 * float(i) / 14.0, c.y - 16.0, half * 2.0 / 14.0 + 0.5, 34.0), Color(0.02, 0.025, 0.035, shade))
	for step in range(0, 360, 15):
		var off:= wrapf(float(step) - facing, -180.0, 180.0)
		if absf(off) > span:
			continue
		var x:= c.x + off / span * half
		var fade:= 1.0 - pow(absf(off) / span, 2.0)
		if COMPASS.has(step):
			var main:= step % 90 == 0
			_text(font, Vector2(x, c.y + 7.0), COMPASS[step], 21 if main else 16, Color(AMBER if step == 0 else Color.WHITE, fade))
		else:
			draw_line(Vector2(x, c.y - 3.0), Vector2(x, c.y + 6.0), Color(1, 1, 1, 0.55 * fade), 1.6)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 19), c + Vector2(6, 19), c + Vector2(0, 11)]), AMBER)
	for enemy in enemies:
		if not is_instance_valid(enemy) or bool(enemy.dead):
			continue
		var age:= float(Engine.get_physics_frames() - int(enemy.last_shot_frame)) / 110.0
		if age > 1.0:
			continue
		var off:= wrapf(_bearing(enemy.global_position - _player.global_position) - facing, -180.0, 180.0)
		var x:= c.x + clampf(off / span, -1.0, 1.0) * half
		draw_circle(Vector2(x, c.y - 9.0), 4.0, Color(1.0, 0.27, 0.2, 1.0 - age))
	if goal != Vector3.INF:
		var off:= wrapf(_bearing(goal - _player.global_position) - facing, -180.0, 180.0)
		_diamond(Vector2(c.x + clampf(off / span, -1.0, 1.0) * half, c.y - 10.0), 5.5, AMBER)

func _draw_radio(camera: Camera3D) -> void:
	if not is_instance_valid(_director) or _director.finished:
		return
	var radio: Node3D = _director.lifeline
	if radio.visible:
		var tint := Color("#ffbc59") if radio.exposed else Color("#54e6de")
		var base := Vector2(212.0 + float(_hud.inset_left), 114.0)
		var box := Rect2(base, Vector2(224, 34))
		_slab(box, 6.0, Color(0.02, 0.065, 0.09, 0.87))
		draw_line(base + Vector2(15, 11), base + Vector2(15, 23), tint, 3.0)
		draw_line(base + Vector2(9, 17), base + Vector2(21, 17), tint, 3.0)
		_text(FONTS.body(), base + Vector2(122, 23), radio.status(_player), 17, tint)
		_slab(Rect2(base + Vector2(0, 32), Vector2(221.0 * radio.charge, 3)), 1.5, tint)
		if not _player.scoped() and _player.global_position.distance_to(radio.site) > 3.0:
			_pin(camera, radio.site + Vector3.UP * 2.45, tint, true)
	if _player.marker_left > 0.0:
		_pin(camera, _player.squad_marker + Vector3.UP * 2.25, Color("#ff6843"), false)

func _pin(camera: Camera3D, at: Vector3, tint: Color, rescue: bool) -> void:
	var area := Rect2(Vector2(320, 195), size - Vector2(655, 418))
	var p := camera.unproject_position(at) if not camera.is_position_behind(at) else Vector2.INF
	if not area.has_point(p):
		var dir := _flat_dir(camera, at - _player.global_position)
		p = _edge(area, dir)
		var right := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([p + dir * 21.0, p + dir * 12 + right * 6, p + dir * 12 - right * 6]), tint)
	if p.distance_to(size * 0.5) < 38:
		p.y -= 48.0
	draw_circle(p, 11.0, Color(0.018, 0.07, 0.09, 0.85))
	draw_arc(p, 10.0, 0, TAU, 22, tint, 2.0, true)
	if rescue:
		draw_line(p - Vector2(5, 0), p + Vector2(5, 0), tint, 3.0)
		draw_line(p - Vector2(0, 5), p + Vector2(0, 5), tint, 3.0)
	else:
		_diamond(p, 5, tint)
	_text(FONTS.body(), p + Vector2(0, 29), "%d m" % roundi(_player.global_position.distance_to(at)), 16, tint)

func _draw_objective(camera: Camera3D, target: Vector3) -> void:
	if target == Vector3.INF:
		return
	var world:= target + Vector3(0, 1.5, 0)
	var flat:= target - _player.global_position
	flat.y = 0.0
	var dist:= flat.length()
	var font:= FONTS.body()
	var text:= "%d m" % int(round(dist))
	var area:= Rect2(Vector2(300, 110), size - Vector2(640, 340))
	var p:= Vector2.ZERO
	var visible_on_screen:= not camera.is_position_behind(world)
	if visible_on_screen:
		p = camera.unproject_position(world)
		visible_on_screen = area.has_point(p)
	if visible_on_screen:
		var a:= clampf((dist - 1.5) / 3.0, 0.0, 1.0)
		if a <= 0.0:
			return
		if not MobileInputManager.low_motion:
			p.y += sin(_t * 3.0) * 2.0
		_diamond(p, 9.0, Color(AMBER, 0.95 * a))
		_text(font, p + Vector2(0, 28), text, 17, Color(1, 0.95, 0.86, 0.95 * a))
		return
	var dir:= _flat_dir(camera, target - _player.global_position)
	var edge:= _edge(area, dir)
	var tip:= edge + dir * 12.0
	var side:= Vector2( - dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, edge - dir * 4.0 + side * 9.0, edge - dir * 4.0 - side * 9.0]), Color(AMBER, 0.95))
	var mark:= edge - dir * 20.0
	_diamond(mark, 6.5, Color(AMBER, 0.85))
	_text(font, mark - dir * 24.0 + Vector2(0, 5), text, 16, Color(1, 0.95, 0.86, 0.9))

## Ekran dışındaki yakın düşman: ortanın çevresinde yumuşak kızıl yay.
func _draw_threats(camera: Camera3D, enemies: Array) -> void:
	var center:= size * 0.5
	var ring:= minf(size.x, size.y) * 0.25
	var view:= Rect2(Vector2.ZERO, size).grow(-24.0)
	var shown:= 0
	for enemy in enemies:
		if shown >= 5:
			break
		if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.get("dead") == true:
			continue
		var rel: Vector3 = (enemy as Node3D).global_position - _player.global_position
		var dist:= Vector2(rel.x, rel.z).length()
		if dist > THREAT_RANGE:
			continue
		var head: Vector3 = (enemy as Node3D).global_position + Vector3(0, 1.3, 0)
		if not camera.is_position_behind(head) and view.has_point(camera.unproject_position(head)):
			continue
		var angle:= _flat_dir(camera, rel).angle()
		var a:= clampf(1.15 - dist / THREAT_RANGE, 0.3, 1.0)
		for band in range(4):
			draw_arc(center, ring + float(band) * 2.4, angle - 0.16 + band * 0.022, angle + 0.16 - band * 0.022, 14, Color(1.0, 0.24, 0.16, a * (0.85 - band * 0.18)), 2.8, true)
		var dir:= Vector2.from_angle(angle)
		var side:= Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([center + dir * (ring + 21.0), center + dir * (ring + 12.0) + side * 7.0, center + dir * (ring + 12.0) - side * 7.0]), Color(1.0, 0.36, 0.22, a))
		shown += 1


func _flat_dir(camera: Camera3D, rel: Vector3) -> Vector2:
	var forward:= - camera.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = Vector3(0, 0, -1)
	forward = forward.normalized()
	var right:= forward.cross(Vector3.UP)
	var dir:= Vector2(rel.dot(right), - rel.dot(forward))
	if dir.length() < 0.01:
		return Vector2(0, 1)
	return dir.normalized()

func _edge(area: Rect2, dir: Vector2) -> Vector2:
	var center:= area.get_center()
	var half:= area.size * 0.5
	var t:= INF
	if absf(dir.x) > 0.0001:
		t = minf(t, half.x / absf(dir.x))
	if absf(dir.y) > 0.0001:
		t = minf(t, half.y / absf(dir.y))
	return center + dir * t

func _diamond(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, - r * 1.25 - 2.0), p + Vector2(r + 2.0, 0), p + Vector2(0, r * 1.25 + 2.0), p + Vector2( - r - 2.0, 0)]), Color(0, 0, 0, c.a * 0.65))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, - r * 1.25), p + Vector2(r, 0), p + Vector2(0, r * 1.25), p + Vector2( - r, 0)]), c)

func _text(font: Font, p: Vector2, text: String, font_size: int, c: Color) -> void:
	var w:= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at:= p - Vector2(w * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, c.a * 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)

func _draw_pad_prompt() -> void:
	var target = _hud.get("search_target")
	if target == null or not is_instance_valid(target):
		return
	var font:= FONTS.body()
	var p:= Vector2(size.x * 0.5, size.y * 0.5 + 92.0)
	var searching:= bool(target.get("searching"))
	var caption:= "SANDIK AÇILIYOR…" if searching else "SANDIĞI AÇ"
	var w:= font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var start:= p - Vector2((w + 34.0) * 0.5, 0)
	_slab(Rect2(start - Vector2(14, 24), Vector2(w + 62.0, 36)), 9.0, Color(0.03, 0.035, 0.045, 0.75))
	draw_circle(start + Vector2(11, -6), 12.0, Color(0.25, 0.75, 0.35, 0.95))
	draw_string(font, start + Vector2(6, -0.5), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	draw_string(font, start + Vector2(32, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.94, 0.84))
	if searching:
		var ratio:= float(target.get("search_progress")) / maxf(0.1, float(target.get("search_time")))
		_slab(Rect2(p + Vector2(-70, 18), Vector2(140.0 * clampf(ratio, 0.0, 1.0), 5)), 2.0, AMBER)
