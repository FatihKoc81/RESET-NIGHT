extends Control
## Alt ortadaki iki silah kartı: silüet, şarjör, yedek. Karta dokununca o silaha geçilir.

signal chosen(slot: int)
const ICONS := preload("res://scripts/hud_icons.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
const AMBER := Color("#ffb648")
const WIDE := Vector2(190, 58)
const GAP := 8.0
var _player: Node
var _key := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("touch_buttons")
	size = Vector2(WIDE.x * 2.0 + GAP, WIDE.y)

func _rect(slot: int) -> Rect2:
	return Rect2(Vector2((WIDE.x + GAP) * slot, 0), WIDE)

func _hit(point: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(point)

func _input(event: InputEvent) -> void:
	var at := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		at = event.position
	if at == Vector2.INF or get_tree().paused or not _hit(at):
		return
	chosen.emit(0 if at.x < get_global_rect().get_center().x else 1)
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		return
	var a: Array = _player.ammo_state(0)
	var b: Array = _player.ammo_state(1)
	var key := "%s%s%d" % [a, b, _player.weapon_slot]
	if key != _key:
		_key = key
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(_player):
		return
	for slot in range(2):
		var on: bool = int(_player.weapon_slot) == slot
		var gun := ARSENAL.gun(_player.primary_id if slot == 0 else _player.secondary_id)
		var state: Array = _player.ammo_state(slot)
		var box := _rect(slot)
		var cut := 12.0
		var shape := PackedVector2Array([box.position + Vector2(cut, 0), Vector2(box.end.x, box.position.y), box.end - Vector2(0, cut), box.end - Vector2(cut, 0), Vector2(box.position.x, box.end.y), box.position + Vector2(0, cut)])
		draw_colored_polygon(shape, Color(0.05, 0.058, 0.075, 0.84 if on else 0.5))
		if on:
			draw_colored_polygon(PackedVector2Array([box.position + Vector2(0, 40), box.position + Vector2(box.size.x, 26), box.end - Vector2(0, cut), box.end - Vector2(cut, 0), Vector2(box.position.x, box.end.y)]), Color(1.0, 0.5, 0.15, 0.13))
		shape.append(shape[0])
		draw_polyline(shape, Color(AMBER, 0.95) if on else Color(0.85, 0.88, 0.92, 0.32), 2.0 if on else 1.2, true)
		var alpha := 1.0 if on else 0.62
		ICONS.draw_gun(self, str(gun.model), Rect2(box.position + Vector2(6, 5), Vector2(108, 48)), Color(0.96, 0.97, 0.98, alpha))
		var low := int(state[0]) <= maxi(1, int(state[1]) / 5)
		var mag := str(state[0])
		var font := FONTS.title()
		var fs := 27
		var wide := font.get_string_size(mag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := box.end.x - 12.0
		var rest := "/%d" % int(state[2])
		var body := FONTS.body()
		var rest_wide := body.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string(body, Vector2(x - rest_wide, box.position.y + 34.0), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.8, 0.83, 0.86, alpha))
		draw_string(font, Vector2(x - rest_wide - wide - 1.0, box.position.y + 35.0), mag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("#ff6a4d") if low else Color.WHITE, alpha))
		var caption := str(gun.short)
		var name_wide := body.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(body, Vector2(x - name_wide, box.position.y + 51.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.86, 0.66, alpha * 0.85))
		if float(state[3]) >= 0.0:
			draw_rect(Rect2(box.position + Vector2(cut, box.size.y - 5.0), Vector2((box.size.x - cut * 2.0) * clampf(float(state[3]), 0.0, 1.0), 3.5)), AMBER)
