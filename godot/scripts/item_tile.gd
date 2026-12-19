extends Control
## Menüdeki ekipman kutusu: vektör simge, altta ad ve sağ altta adet.

const ICONS := preload("res://scripts/hud_icons.gd")
var icon := "bat"
var caption := ""
var count := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.065, 0.075, 0.95)
	box.border_color = Color(0.55, 0.57, 0.6, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var s := minf(size.x, size.y) * 0.36
	ICONS.draw_icon(self, icon, Vector2(size.x * 0.5, size.y * 0.42), s, Color(0.92, 0.93, 0.95))
	var font := get_theme_default_font()
	var fs := int(clampf(size.y * 0.17, 10.0, 22.0))
	if caption != "":
		draw_string(font, Vector2(6, size.y - 6), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.7, fs, Color(0.85, 0.86, 0.88, 0.9))
	if count != "":
		draw_string(font, Vector2(0, size.y - 6), count, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6, fs, Color(1, 1, 1))
