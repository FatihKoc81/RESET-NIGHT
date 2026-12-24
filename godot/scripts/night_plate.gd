extends Control

const START:= preload("res://assets/ui/menu/home/btn_start.png")
const ICONS:= preload("res://scripts/hud_icons.gd")
var primary:= false
var button: Button

func _ready() -> void :
	button = get_parent() as Button
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for event in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited, button.button_down, button.button_up]:
		event.connect(queue_redraw)

func _draw() -> void :
	if not is_instance_valid(button) or size.x < 60:
		return
	var w:= size.x
	var h:= size.y
	var hot:= (button.has_focus() or button.is_hovered()) and not button.disabled
	var down:= button.is_pressed()
	var shade:= 0.48 if button.disabled else (0.68 if down else (1.18 if hot else 1.0))
	var tint:= Color(shade, shade, shade)
	if primary:

		var cap:= roundf(h * 0.56)
		draw_texture_rect_region(START, Rect2(0, 0, cap, h), Rect2(0, 0, 78, 140), tint)
		draw_texture_rect_region(START, Rect2(w - cap, 0, cap, h), Rect2(490, 0, 78, 140), tint)
		var span:= w - 2.0 * cap
		var top:= roundf(h * 0.25)
		var bottom:= roundf(h * 0.72)
		draw_texture_rect_region(START, Rect2(cap, 0, span, top), Rect2(78, 0, 412, 35), tint)
		draw_texture_rect_region(START, Rect2(cap, top, span, bottom - top), Rect2(78, 26, 412, 9), tint.darkened(0.24))
		draw_texture_rect_region(START, Rect2(cap, bottom, span, h - bottom), Rect2(78, 101, 412, 39), tint)
		if w > 350:
			var x:= cap + 14
			draw_colored_polygon(PackedVector2Array([Vector2(x, h * 0.31), Vector2(x + 0.29 * h, h * 0.5), Vector2(x, h * 0.69)]), Color.WHITE)
	else:
		var edge:= Color("#fd5544") if hot else Color("#77818b")
		var shape:= PackedVector2Array([Vector2(1, 13), Vector2(13, 1), Vector2(w - 1, 1), Vector2(w - 1, h - 13), Vector2(w - 13, h - 1), Vector2(1, h - 1), Vector2(1, 13)])
		draw_colored_polygon(shape.slice(0, 6), Color("#311719") if hot else Color("#14181c") * tint)
		draw_polyline(shape, edge * tint, 1.6, true)
		draw_line(Vector2(14, 2), Vector2(w * 0.31, 2), Color("#dbe1e4") * tint, 1.5)
		draw_line(Vector2(w - 46, h - 2), Vector2(w - 13, h - 2), Color("#e33829") * tint, 2)
		var icons:= {"ÇANTA": "bag", "CEPHANELİK": "shotgun"}
		if icons.has(button.text) and w > 190:
			ICONS.draw_icon(self, icons[button.text], Vector2(29, h * 0.5), 16, Color("#eee4da"))
