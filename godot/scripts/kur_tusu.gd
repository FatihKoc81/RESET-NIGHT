extends Button
## Küçük kurma tuşu: simge, ad ve puan. Silah kartlarının sağında durur.

const UI := preload("res://scripts/arayuz.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")
var sembol := "kalkan"
var ad := ""
var puan := 1

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var on := not disabled
	var a := 1.0 if on else 0.42
	var cut := 10.0
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2(cut, 0), Vector2(w, 0), Vector2(w, h - cut), Vector2(w - cut, h), Vector2(0, h), Vector2(0, cut)])
	draw_colored_polygon(shape, Color(0.24, 0.10, 0.05, 0.9) if button_pressed or is_pressed() else Color(0.05, 0.058, 0.075, 0.74))
	shape.append(shape[0])
	draw_polyline(shape, Color(1.0, 0.71, 0.28, 0.8 * a) if on else Color(0.85, 0.88, 0.92, 0.25), 1.4, true)
	var pic := UI.icon(sembol)
	if pic != null:
		draw_texture_rect(pic, Rect2(Vector2(w * 0.5 - 13.0, 6), Vector2(26, 26)), false, Color(1, 1, 1, a))
	var font := FONTS.body()
	draw_string(font, Vector2(0, h - 9.0), ad, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(0.94, 0.92, 0.88, a))
	draw_string(FONTS.title(), Vector2(w - 22.0, 18.0), str(puan), HORIZONTAL_ALIGNMENT_RIGHT, 14, 15, Color(1.0, 0.75, 0.35, a))
