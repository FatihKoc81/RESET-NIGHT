extends Control
## Telsiz iletisi: küçük haritanın altında, solda durur; karakterin ve düşmanın üstünü örtmez.
## text "KONUŞAN:  söz" biçimindedir (eski altyazı etiketiyle aynı kullanım).

const FONTS := preload("res://scripts/ui_fonts.gd")
const WIDE := 408.0
var _speaker := ""
var _line: Label
var text := "":
	set(value):
		text = value
		_split()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.position = Vector2(46, 21)
	_line.add_theme_font_override("font", FONTS.body())
	_line.add_theme_font_size_override("font_size", 17)
	_line.add_theme_color_override("font_color", Color(0.95, 0.93, 0.89))
	_line.add_theme_constant_override("line_spacing", -3)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	_split()

func _split() -> void:
	if _line == null:
		return
	var at := text.find(":  ")
	_speaker = text.substr(0, at).replace(" (telsiz)", "").replace(" (kaptan)", "") if at > 0 else ""
	_line.text = text.substr(at + 3) if at > 0 else text
	_line.size = Vector2(WIDE - 58.0, 0)
	if is_inside_tree():
		_place_clear_of_trigger()
	queue_redraw()

func _place_clear_of_trigger() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.touch_mode:
		return
	var b: Control = hud._fire_left
	if not is_instance_valid(b):
		return
	position.x = 14.0 + hud.inset_left
	position.y = 206
	if b.visible and b.get_global_rect().grow(5).intersects(Rect2(position,Vector2(WIDE,94))):
		if b.get_global_rect().end.x < 240.0:
			position.x = b.get_global_rect().end.x + 14.0
		else:
			position.y = b.get_global_rect().end.y + 12.0

func _process(_delta: float) -> void:
	if modulate.a > 0.01:
		queue_redraw()

func _draw() -> void:
	if text == "" or modulate.a < 0.01:
		return
	var tall := 30.0 + float(_line.get_line_count()) * 20.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(WIDE, 0), Vector2(WIDE - 14.0, tall), Vector2(0, tall)]), Color(0.03, 0.035, 0.05, 0.62))
	draw_rect(Rect2(0, 0, 3, tall), Color("#ff5a3c"))
	# Ses çubukları: konuşma sürdükçe oynar.
	var t := Time.get_ticks_msec() * 0.001
	for i in range(5):
		var h := 5.0 + 11.0 * absf(sin(t * (5.0 + float(i) * 1.7) + float(i) * 2.0))
		draw_rect(Rect2(12.0 + float(i) * 5.5, tall * 0.5 - h * 0.5, 3.0, h), Color(1.0, 0.72, 0.42, 0.9))
	draw_string(FONTS.body(), Vector2(46, 18), _speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffb648"))
