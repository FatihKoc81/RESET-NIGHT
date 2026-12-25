extends Control
## Adı ve ilerlemesi olan ince şerit çubuk: lider canı, bölge tutma, görev ilerlemesi.

const FONTS := preload("res://scripts/ui_fonts.gd")
const ICONS := preload("res://scripts/hud_icons.gd")
var title := ""
var icon := ""
var ratio := 0.0
var tint := Color("#ff4a3a")
var pieces := 4
var _trail := 0.0
var _key := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_trail = ratio if ratio > _trail else move_toward(_trail, ratio, delta * 0.35)
	var key := "%s%.3f%.3f%s" % [title, ratio, _trail, tint.to_html()]
	if key != _key:
		_key = key
		queue_redraw()

func _slab(box: Rect2, color: Color) -> void:
	if box.size.x < 1.0:
		return
	var k := minf(8.0, box.size.x)
	draw_colored_polygon(PackedVector2Array([box.position + Vector2(k, 0), Vector2(box.end.x, box.position.y), Vector2(maxf(box.end.x - k, box.position.x), box.end.y), Vector2(box.position.x, box.end.y)]), color)

func _draw() -> void:
	var font := FONTS.title()
	var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var x := (size.x - wide) * 0.5
	draw_string_outline(font, Vector2(x, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color(0, 0, 0, 0.75))
	draw_string(font, Vector2(x, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE.lerp(tint, 0.25))
	if icon != "":
		ICONS.draw_icon(self, icon, Vector2(x - 20.0, 12.0), 12.0, tint)
	var bar := Rect2(0, 27, size.x, 12)
	_slab(bar.grow(3.0), Color(0.02, 0.025, 0.035, 0.78))
	_slab(Rect2(bar.position, Vector2(bar.size.x * clampf(_trail, 0.0, 1.0), bar.size.y)), Color(1, 1, 1, 0.45))
	_slab(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), tint)
	_slab(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), 4.0)), Color(1, 1, 1, 0.22))
	for i in range(1, pieces):
		var at := bar.position.x + bar.size.x * float(i) / float(pieces)
		draw_line(Vector2(at, bar.position.y), Vector2(at - 4.0, bar.end.y), Color(0, 0, 0, 0.5), 2.0)
