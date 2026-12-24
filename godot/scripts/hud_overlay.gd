extends Control


const ICONS:= preload("res://scripts/hud_icons.gd")
const AMBER:= Color("#f2b45a")
const THREAT_RANGE:= 14.0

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
		_draw_objective(camera)
		_draw_threats(camera)
		if not _player.dead:
			_draw_shells()
		_draw_tactics(camera)
	if is_instance_valid(_hud) and not bool(_hud.get("touch_mode")):
		_draw_pad_panel()
		_draw_pad_prompt()

func _draw_shells() -> void:
	var ammo:= int(_player.shotgun_ammo)
	var remaining:= float(_player.reload_timer)
	var capacity:= int(_player.MAG_SIZE)
	var anchor:= Vector2(size.x * 0.5, size.y - 36.0)
	var width:= capacity * 24.0
	var left:= anchor - Vector2(width * 0.5, 0)
	var tint:= AMBER if ammo <= 1 else Color("#ffedd2")
	for slot in range(capacity):
		var pos:= left + Vector2(slot * 24 + 2, 0)
		draw_rect(Rect2(pos, Vector2(20, 9)), Color(0, 0, 0, 0.78))
		if slot < ammo:
			draw_rect(Rect2(pos + Vector2.ONE, Vector2(18, 7)), tint)
		else:
			draw_rect(Rect2(pos, Vector2(20, 9)), Color(1, 1, 1, 0.48), false)
	if remaining > 0.0:
		var progress:= 1.0 - remaining / float(_player.SHELL_TIME)
		draw_rect(Rect2(left + Vector2(0, 13), Vector2(width, 4)), Color.BLACK)
		draw_rect(Rect2(left + Vector2(0, 13), Vector2(width * progress, 4)), AMBER)
		_text(get_theme_default_font(), anchor - Vector2(0, 7), "DOLDURULUYOR", 15, AMBER)
	elif ammo == 0 and int(_player.shotgun_reserve) == 0:
		_text(get_theme_default_font(), anchor - Vector2(0, 7), "FİŞEK BİTTİ", 16, Color("#ff826a"))


func _draw_status() -> void:
	var ratio:= float(_player.get("health")) / maxf(1.0, float(_player.get("max_health")))
	var stamina:= float(_player.get("stamina")) / 100.0
	var low:= ratio < 0.3
	var col:= Color("#4fbf5a")
	if low:
		col = Color("#d9403a").lerp(Color("#ff8070"), 0.5 + 0.5 * sin(_t * 7.0))
	var x:= 40.0
	var y:= size.y - 34.0
	_draw_heart(Vector2(x - 16.0, y - 5.0), col, 1.35)
	var hp:= Rect2(Vector2(x, y - 10.0), Vector2(230, 10))
	draw_rect(hp, Color(0.03, 0.035, 0.04, 0.7), true)
	if _trail > ratio:
		draw_rect(Rect2(hp.position + Vector2(1, 1), Vector2((hp.size.x - 2.0) * clampf(_trail, 0.0, 1.0), hp.size.y - 2.0)), Color(0.95, 0.85, 0.75, 0.55), true)
	draw_rect(Rect2(hp.position + Vector2(1, 1), Vector2((hp.size.x - 2.0) * clampf(ratio, 0.0, 1.0), hp.size.y - 2.0)), col, true)
	draw_rect(hp, Color(0.8, 0.82, 0.84, 0.28), false, 1.0)
	var st:= Rect2(Vector2(x, y + 5.0), Vector2(180, 4))
	draw_rect(st, Color(0.03, 0.035, 0.04, 0.6), true)
	draw_rect(Rect2(st.position, Vector2(st.size.x * clampf(stamina, 0.0, 1.0), st.size.y)), Color(0.92, 0.93, 0.94, 0.85), true)

func _draw_heart(pos: Vector2, c: Color, k:= 1.0) -> void:
	draw_circle(pos + Vector2(-2.4, 0) * k, 3.0 * k, c)
	draw_circle(pos + Vector2(2.4, 0) * k, 3.0 * k, c)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-5.3, 0.8) * k, pos + Vector2(5.3, 0.8) * k, pos + Vector2(0, 6.4) * k]), c)


func _draw_objective(camera: Camera3D) -> void:
	if not is_instance_valid(_director) or not _director.has_method("get_objective_position"):
		return
	var target: Vector3 = _director.get_objective_position()
	if target == Vector3.INF:
		return
	var world:= target + Vector3(0, 1.5, 0)
	var flat:= target - _player.global_position
	flat.y = 0.0
	var dist:= flat.length()
	var font:= get_theme_default_font()
	var text:= "%d m" % int(round(dist))

	var area:= Rect2(Vector2(70, 110), size - Vector2(140, 410))
	var p:= Vector2.ZERO
	var visible_on_screen:= not camera.is_position_behind(world)
	if visible_on_screen:
		p = camera.unproject_position(world)
		visible_on_screen = area.has_point(p)
	var bob:= sin(_t * 3.0) * 2.0
	if visible_on_screen:
		var a:= clampf((dist - 1.5) / 3.0, 0.0, 1.0)
		if a <= 0.0:
			return
		var c:= Color(AMBER, 0.9 * a)
		p.y += bob
		_diamond(p, 8.0, c)
		_text(font, p + Vector2(0, 24), text, 13, Color(1, 0.95, 0.86, 0.9 * a))
		return
	var dir:= _flat_dir(camera, target - _player.global_position)
	var edge:= _edge(area, dir)
	var tip:= edge + dir * 12.0
	var side:= Vector2( - dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, edge - dir * 4.0 + side * 9.0, edge - dir * 4.0 - side * 9.0]), Color(AMBER, 0.92))
	var mark:= edge - dir * 20.0
	_diamond(mark, 6.0, Color(AMBER, 0.8))
	_text(font, mark - dir * 22.0 + Vector2(0, 5), text, 12, Color(1, 0.95, 0.86, 0.85))


func _draw_threats(camera: Camera3D) -> void:
	var center:= size * 0.5
	var ring:= minf(size.x, size.y) * 0.24
	var view:= Rect2(Vector2.ZERO, size).grow(-24.0)
	var shown:= 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if shown >= 6:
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
		var dir:= _flat_dir(camera, rel)
		var a:= clampf(1.15 - dist / THREAT_RANGE, 0.3, 1.0) * (0.75 + 0.25 * sin(_t * 9.0))
		var tip:= center + dir * (ring + 22.0)
		var base:= center + dir * ring
		var side:= Vector2( - dir.y, dir.x)
		var shape:= PackedVector2Array([tip, base + side * 17.0, base + dir * 7.0, base - side * 17.0])
		draw_colored_polygon(shape, Color(1.0, 0.24, 0.2, a))
		shape.append(tip)
		draw_polyline(shape, Color(0.0, 0.0, 0.0, a * 0.6), 1.5, true)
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
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, - r * 1.25), p + Vector2(r, 0), p + Vector2(0, r * 1.25), p + Vector2( - r, 0)]), c)
	draw_polyline(PackedVector2Array([p + Vector2(0, - r * 1.25 - 3.0), p + Vector2(r + 3.0, 0), p + Vector2(0, r * 1.25 + 3.0), p + Vector2( - r - 3.0, 0), p + Vector2(0, - r * 1.25 - 3.0)]), Color(c, c.a * 0.45), 1.0, true)

func _text(font: Font, p: Vector2, text: String, font_size: int, c: Color) -> void:
	var w:= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at:= p - Vector2(w * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, c.a * 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)


func _draw_pad_panel() -> void:
	var font:= get_theme_default_font()
	var bag:= _player.get_node_or_null("InventoryManager")
	var molotovs:= 0
	var kits:= 0
	if is_instance_valid(bag):
		molotovs = int(bag.inventory.get("molotov", 0))
		kits = int(bag.inventory.get("first_aid", 0))
	var base:= Vector2(size.x - 34.0, size.y - 34.0)
	var white:= Color(0.94, 0.94, 0.95, 0.92)
	ICONS.draw_icon(self, "bat", base + Vector2(-18, -14), 22.0, white)
	var gun_x:= base.x - 150.0
	ICONS.draw_icon(self, "shotgun", Vector2(gun_x, base.y - 18.0), 26.0, white)
	_text(font, Vector2(gun_x, base.y + 8.0), "%d / %d" % [int(_player.get("shotgun_ammo")), int(_player.get("shotgun_reserve"))], 15, Color(1, 0.94, 0.84, 0.95))
	ICONS.draw_icon(self, "molotov", Vector2(base.x - 236.0, base.y - 16.0), 14.0, Color(white, 0.92 if molotovs > 0 else 0.35))
	_text(font, Vector2(base.x - 236.0, base.y + 8.0), "x%d" % molotovs, 13, Color(1, 0.94, 0.84, 0.9))
	ICONS.draw_icon(self, "medkit", Vector2(base.x - 290.0, base.y - 14.0), 13.0, Color(white, 0.92 if kits > 0 else 0.35))
	_text(font, Vector2(base.x - 290.0, base.y + 8.0), "x%d" % kits, 13, Color(1, 0.94, 0.84, 0.9))

func _draw_pad_prompt() -> void:
	var target = _hud.get("search_target")
	if target == null or not is_instance_valid(target):
		return
	var font:= get_theme_default_font()
	var p:= Vector2(size.x * 0.5, size.y * 0.5 + 92.0)
	var searching:= bool(target.get("searching"))
	var caption:= "SANDIK AÇILIYOR…" if searching else "SANDIĞI AÇ"
	var w:= font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var start:= p - Vector2((w + 34.0) * 0.5, 0)
	draw_circle(start + Vector2(11, -6), 12.0, Color(0.25, 0.75, 0.35, 0.95))
	draw_string(font, start + Vector2(6, -0.5), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_string_outline(font, start + Vector2(32, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.85))
	draw_string(font, start + Vector2(32, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.94, 0.84))
	if searching:
		var ratio:= float(target.get("search_progress")) / maxf(0.1, float(target.get("search_time")))
		var bar:= Rect2(p + Vector2(-70, 12), Vector2(140, 4))
		draw_rect(bar, Color(0, 0, 0, 0.6), true)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), AMBER, true)

func _draw_tactics(camera: Camera3D) -> void:
	if _player.dead or _player.controls_locked:
		return
	var center:= size * 0.5
	var mint:= Color("#69ffcb")
	if _player.focused:
		var radius:= 19.0 + 12.0 * float(_player.shotgun_timer)
		for i in range(4):
			var angle:= PI * 0.25 + i * PI * 0.5
			draw_arc(center, radius, angle - 0.34, angle + 0.34, 10, mint, 2.0, true)
	if _player.focused or _player.reload_timer > 0.0:
		for i in range(4):
			var p:= center + Vector2(i * 9 - 16, 40)
			draw_rect(Rect2(p, Vector2(6, 11)), Color(0, 0, 0, 0.75))
			if i < _player.shotgun_ammo:
				draw_rect(Rect2(p + Vector2.ONE, Vector2(4, 9)), AMBER)
	if _player.scan_time <= 0.0:
		return
	var r:= clampf(size.y * 0.115, 54.0, 105.0)
	var origin:= Vector2(32 + r, size.y * 0.31)
	mint.a = minf(1.0, _player.scan_time * 2.0)
	draw_circle(origin, r, Color(0.01, 0.06, 0.08, 0.78 * mint.a))
	draw_arc(origin, r, 0, TAU, 64, mint, 1.5, true)
	draw_arc(origin, r * 0.5, 0, TAU, 48, Color(mint, mint.a * 0.35), 1.0, true)
	draw_arc(origin, r * fmod(4.0 - _player.scan_time, 1.0), 0, TAU, 48, Color(mint, mint.a * 0.55), 2.0, true)
	draw_colored_polygon(PackedVector2Array([origin + Vector2(0, -7), origin + Vector2(-5, 5), origin + Vector2(5, 5)]), mint)
	var right:= camera.global_basis.x
	var forward:= Vector3.UP.cross(right)
	for point in _player.contacts:
		var d: Vector3 = point - _player.global_position
		var pos: Vector2 = origin + Vector2(d.dot(right), - d.dot(forward)).limit_length(_player.SCAN_RANGE) * r / _player.SCAN_RANGE
		draw_circle(pos, 4.0, Color(1, 0.32, 0.18, mint.a))
	_text(ThemeDB.fallback_font, origin + Vector2(-42, r + 18), "SON KONUM", 12, mint)
