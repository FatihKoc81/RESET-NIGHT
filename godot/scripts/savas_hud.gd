extends Control
## Ekran ortası: dağılımla açılan hedef işareti, isabet çarpısı, imha yazısı; sağ üstte imha satırları.

const FONTS := preload("res://scripts/ui_fonts.gd")
const ICONS := preload("res://scripts/hud_icons.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
const WHITE := Color(0.96, 0.97, 0.98)
const RED := Color("#ff3b2f")
const AMBER := Color("#f5b84a")

var _gap := 14.0
var _hit := 0.0
var _hit_kill := false
var _hit_head := false
var _rows := []
var _shout := ""
var _shout_sub := ""
var _shout_left := 0.0
var _streak := 0
var _streak_left := 0.0
var _player: Node3D
var _on_enemy := false
var _probe := 0.0
var _meters := -1
var _blocked := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func hit(is_kill: bool, head: bool) -> void:
	_hit = 0.42 if is_kill else 0.2
	_hit_kill = is_kill
	_hit_head = head

func kill(who: String, head: bool, points: int) -> void:
	_streak = _streak + 1 if _streak_left > 0.0 else 1
	_streak_left = 3.2
	_shout = "KAFADAN" if head else ["", "", "İKİLİ", "ÜÇLÜ", "DÖRTLÜ"][mini(_streak, 4)]
	if _streak > 4:
		_shout = "SERİ x%d" % _streak
	_shout_sub = "%s  +%d" % [who, points]
	_shout_left = 1.5
	_rows.push_front([who, head, 4.5, _held_model()])
	if _rows.size() > 4:
		_rows.pop_back()

func _held_model() -> String:
	if not is_instance_valid(_player):
		return "tufek"
	if float(_player.get("bat_timer")) > 0.0:
		return "sopa"
	return str(ARSENAL.gun(str(_player.current_gun_id())).model)

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	_hit = maxf(0.0, _hit - delta)
	_shout_left = maxf(0.0, _shout_left - delta)
	_streak_left = maxf(0.0, _streak_left - delta)
	for i in range(_rows.size() - 1, -1, -1):
		_rows[i][2] -= delta
		if float(_rows[i][2]) <= 0.0:
			_rows.remove_at(i)
	var camera := get_viewport().get_camera_3d()
	if camera != null and _player.has_method("aim_spread"):
		var open: float = _player.aim_spread()
		var want := clampf(tan(open) / tan(deg_to_rad(camera.fov) * 0.5) * size.y * 0.5, 5.0, 60.0)
		_gap = lerpf(_gap, want, 1.0 - exp(-22.0 * delta))
		_probe -= delta
		if _probe <= 0.0:
			_probe = 0.08
			_look(camera)
	queue_redraw()

## İşaret düşmanın üstündeyse kızarır (kendiliğinden ateş de buna bakar).
func _look(camera: Camera3D) -> void:
	var gun := _player.get_node("WeaponPivot/Gun3D")
	var found: Dictionary = gun.sight(_player, camera)
	_meters = -1 if found.is_empty() else roundi(_player.global_position.distance_to(found.position))
	_blocked = bool(found.get("blocked", false))
	_on_enemy = not found.is_empty() and (found.collider as Node).is_in_group("enemies") and found.collider.get("dead") != true

func on_enemy() -> bool:
	return _on_enemy

func _draw() -> void:
	if not is_instance_valid(_player) or bool(_player.get("dead")) or bool(_player.get("controls_locked")):
		_draw_rows()
		return
	var c := size * 0.5
	var tint := RED if _on_enemy else WHITE
	var focused: bool = _player.focused
	var scope: bool = _player.scoped() and not LocalGamepad.active
	if scope:
		_scope(c, tint)
	if _blocked and focused:
		_center(FONTS.body(), c + Vector2(0, -46), "SİPER", 16, AMBER)
	var arm := 7.0 if not focused else 5.0
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = c + axis * _gap
		var b: Vector2 = c + axis * (_gap + arm)
		draw_line(a, b, Color(0, 0, 0, 0.55), 4.0)
		draw_line(a, b, Color(tint, 0.95), 2.0)
	draw_circle(c, 2.4, Color(0, 0, 0, 0.5))
	draw_circle(c, 1.5, tint)
	if focused and not scope:
		draw_arc(c, _gap + 14.0, 0, TAU, 48, Color(0, 0, 0, 0.35), 3.0, true)
		draw_arc(c, _gap + 14.0, 0, TAU, 48, Color(tint, 0.5), 1.2, true)
	if _hit > 0.0:
		var total := 0.42 if _hit_kill else 0.2
		var k := _hit / total
		var near := 7.0 + (1.0 - k) * 4.0
		var far := near + (13.0 if _hit_kill else 9.0)
		var col := RED if _hit_kill else (AMBER if _hit_head else WHITE)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n: Vector2 = (d as Vector2).normalized()
			draw_line(c + n * near, c + n * far, Color(0, 0, 0, 0.6 * k), 5.0, true)
			draw_line(c + n * near, c + n * far, Color(col, minf(1.0, k * 1.6)), 2.6, true)
	if _shout_left > 0.0:
		var alpha := clampf(_shout_left / 0.5, 0.0, 1.0)
		var rise := (1.5 - _shout_left) * 10.0
		var at := c + Vector2(0, size.y * 0.115 - rise)
		if _shout != "":
			_center(FONTS.title(), at, _shout, 26, Color(AMBER, alpha))
		_center(FONTS.body(), at + Vector2(0, 24), _shout_sub, 19, Color(1, 1, 1, alpha))
	_draw_rows()

## Ekranın kenarı açık kalır. Dürbünün içi ikinci bir 3B sahne gerektirmez.
func _scope(c: Vector2, tint: Color) -> void:
	var r := size.y * 0.284
	var ink := Color(0.008, 0.016, 0.022, 0.9)
	var cold := Color(0.56, 0.94, 0.91, 0.88)
	for ring in 4:
		draw_arc(c, r + ring * 6.0, 0, TAU, 112, Color(ink, 0.54 - ring * 0.12), 6.4, true)
	draw_arc(c, r, 0, TAU, 112, ink, 5.0, true)
	draw_arc(c, r - 3.2, 0, TAU, 112, Color(cold, 0.7), 1.2, true)
	for i in 60:
		var a := Vector2.from_angle(i * TAU / 60.0)
		draw_line(c + a * (r - 4.0), c + a * (r - (15.0 if i % 5 == 0 else 9.0)), ink, 1.6, true)
	for axis in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var side: Vector2 = axis.orthogonal()
		draw_line(c + axis * 20, c + axis * (r - 8), ink, 1.6, true)
		draw_line(c + axis * (r * 0.66), c + axis * (r - 6), ink, 4.0, true)
		for n in range(2, 9):
			var mark: Vector2 = c + axis * (r * 0.07 * n)
			var w := 6 if n % 2 == 0 else 3
			draw_line(mark - side * w, mark + side * w, ink, 1.6)
	draw_circle(c, 2.3, RED if tint == RED else cold)
	var p := c + Vector2(0, r * 0.75)
	draw_rect(Rect2(p - Vector2(57, 14), Vector2(114, 28)), ink)
	_center(FONTS.body(), p + Vector2(0, 6), "3×    /    " + ("%d m" % _meters if _meters >= 0 else "90+ m"), 18, cold)

func _draw_rows() -> void:
	var font := FONTS.body()
	var y := 100.0
	for row in _rows:
		var alpha := clampf(float(row[2]) / 0.6, 0.0, 1.0)
		# SEN [silah] [kafa] KİM
		var who := str(row[0]).to_upper()
		var a := font.get_string_size("SEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var b := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var head := 26.0 if bool(row[1]) else 0.0
		var wide := a + b + head + 92.0
		var x := size.x - wide - 40.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6.0, y - 20.0), Vector2(x + wide + 12.0, y - 20.0), Vector2(x + wide + 12.0, y + 9.0), Vector2(x - 14.0, y + 9.0)]), Color(0.03, 0.035, 0.045, 0.66 * alpha))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6.0, y - 20.0), Vector2(x - 2.0, y - 20.0), Vector2(x - 10.0, y + 9.0), Vector2(x - 14.0, y + 9.0)]), Color(RED, alpha))
		draw_string(font, Vector2(x + 4.0, y + 1.0), "SEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(AMBER, alpha))
		ICONS.draw_gun(self, str(row[3]), Rect2(x + a + 12.0, y - 19.0, 66.0, 26.0), Color(1, 1, 1, alpha))
		if head > 0.0:
			ICONS.draw_icon(self, "nisan", Vector2(x + a + 96.0, y - 6.0), 10.0, Color(RED, alpha))
		draw_string(font, Vector2(x + a + 86.0 + head, y + 1.0), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.96, 0.92, alpha))
		y += 34.0

func _center(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var p := at - Vector2(wide * 0.5, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
