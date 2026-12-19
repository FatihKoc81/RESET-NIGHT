extends Control
## Menü ekranı görseli: resmi ekrana sığdırır (kaplar ya da tamamen gösterir) ve resmin
## üzerindeki bölgelere (orijinal resim pikseli cinsinden) düğme ve denetim yerleştirir.
## Resimdeki hazır düğmelerin üstüne görünmez ama odaklanabilir düğmeler konur: dokunma,
## kol ve klavye resimdeki düğmeyi kullanıyormuş gibi çalışır.

var texture: Texture2D
## Bölge koordinatlarının ölçüldüğü resim boyutu (çözünürlükten bağımsız).
var design_size := Vector2(1000, 450)
## true: resmin tamamı görünür (kenarlarda koyu boşluk kalabilir); false: ekranı kaplar.
var contain := false
var dim := 0.0
var _items: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)

func setup(tex: Texture2D, size_px: Vector2, show_all := false) -> void:
	texture = tex
	design_size = size_px
	contain = show_all
	dim = 0.0
	clear()
	queue_redraw()

func clear() -> void:
	for item in _items:
		var node: Control = item[0]
		if is_instance_valid(node):
			node.queue_free()
	_items.clear()

func image_rect() -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2(Vector2.ZERO, size)
	var sx := size.x / design_size.x
	var sy := size.y / design_size.y
	var k := minf(sx, sy) if contain else maxf(sx, sy)
	var shown := design_size * k
	return Rect2((size - shown) * 0.5, shown)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03), true)
	if texture != null:
		draw_texture_rect(texture, image_rect(), false)
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, dim), true)

## Resim üzerinde bir bölgeye denetim yerleştirir.
func place(control: Control, area: Rect2) -> Control:
	add_child(control)
	_items.append([control, area])
	_layout()
	return control

## Resimdeki hazır düğmenin üstüne görünmez, odaklanabilir düğme.
func hotspot(area: Rect2, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.flat = true
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _frame(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35)))
	button.add_theme_stylebox_override("pressed", _frame(Color(1.0, 0.2, 0.18, 0.18), Color(1.0, 0.35, 0.3, 0.9)))
	button.add_theme_stylebox_override("focus", _frame(Color(1, 1, 1, 0.04), Color(1.0, 0.86, 0.8, 0.85)))
	button.pressed.connect(action)
	place(button, area)
	return button

func _frame(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	return box

func _layout() -> void:
	var rect := image_rect()
	var k := rect.size.x / design_size.x
	for item in _items:
		var node: Control = item[0]
		var area: Rect2 = item[1]
		if is_instance_valid(node):
			node.position = rect.position + area.position * k
			node.size = area.size * k
	queue_redraw()

func scale_factor() -> float:
	return image_rect().size.x / design_size.x
