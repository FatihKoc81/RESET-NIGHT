extends Control
## Yuvarlak, yarı saydam eylem düğmesi. Her parmak ayrı izlenir (Godot Button yalnız ilk
## dokunuşu alır); dokunuş tüketilir, joystick ve bakış bölgesi onu görmez.

signal triggered

var icon := ""
var radius := 40.0
var badge := ""
var label := ""
## 0..1 arası ilerleme halkası (sandık arama); eksi değer gizler.
var progress := -1.0
var dimmed := false
var accent := Color(0.93, 0.94, 0.96)
## Basılı tutulurken her karede tetiklenir (sopa).
var repeat := false
## Oyun duraklatılmışken de çalışır (çanta düğmesi).
var works_paused := false
var _touch := -1
var _mouse := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_to_group("touch_buttons")
	set_radius(radius)

func set_radius(value: float) -> void:
	radius = value
	size = Vector2(value, value) * 2.0
	pivot_offset = size * 0.5
	queue_redraw()

func place(center: Vector2, value: float) -> void:
	set_radius(value)
	position = center - size * 0.5

## Rozet, sönüklük ve halka yalnız değişince yeniden çizilir.
func refresh(new_badge: String, new_dimmed: bool, new_progress: float = -1.0) -> void:
	if new_badge != badge or new_dimmed != dimmed or absf(new_progress - progress) > 0.004:
		badge = new_badge
		dimmed = new_dimmed
		progress = new_progress
		queue_redraw()

func is_held() -> bool:
	return _touch != -1 or _mouse

func _hit(point: Vector2) -> bool:
	return is_visible_in_tree() and point.distance_to(get_global_rect().get_center()) <= radius * 1.12

func _input(event: InputEvent) -> void:
	# Duraklatmada yeni basış alınmaz, bırakış her zaman işlenir (tuş takılı kalmasın).
	var blocked := get_tree().paused and not works_paused
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if not blocked and _touch == -1 and _hit(touch.position):
				_touch = touch.index
				_press()
				get_viewport().set_input_as_handled()
		elif touch.index == _touch:
			_touch = -1
			queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if (event as InputEventScreenDrag).index == _touch:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		# Dokunuştan türeyen sahte fare olayı ikinci kez basmasın.
		if click.device == InputEvent.DEVICE_ID_EMULATION or click.button_index != MOUSE_BUTTON_LEFT:
			return
		if click.pressed and not blocked and _hit(click.position):
			_mouse = true
			_press()
			get_viewport().set_input_as_handled()
		elif not click.pressed and _mouse:
			_mouse = false
			queue_redraw()

func _press() -> void:
	triggered.emit()
	queue_redraw()

func _process(_delta: float) -> void:
	if repeat and is_held() and is_visible_in_tree() and not get_tree().paused:
		triggered.emit()
	if not is_visible_in_tree() and is_held():
		_touch = -1
		_mouse = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_touch = -1
		_mouse = false

func _draw() -> void:
	var c := size * 0.5
	var held := is_held()
	var r := radius * (0.94 if held else 1.0)
	var alpha := 0.38 if dimmed else 1.0
	draw_circle(c, r, Color(0.02, 0.025, 0.035, 0.5 if held else 0.36))
	if held:
		draw_circle(c, r, Color(1, 1, 1, 0.14))
	draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(accent, (0.9 if held else 0.5) * alpha), 2.0, true)
	if progress >= 0.0:
		draw_arc(c, r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48, Color("#f2b45a"), 4.0, true)
	ICONS.draw_icon(self, icon, c, r * 0.56, Color(accent, 0.92 * alpha))
	var font := ThemeDB.fallback_font
	if badge != "":
		var fs := int(clampf(radius * 0.3, 11.0, 16.0))
		var w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := c + Vector2(r * 0.62 - w * 0.5, r * 0.98)
		draw_string_outline(font, p, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		draw_string(font, p, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.93, 0.8, alpha))
	if label != "":
		var fs2 := 15
		var p2 := c + Vector2(r + 10.0, 5.0)
		draw_string_outline(font, p2, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 4, Color(0, 0, 0, 0.85))
		draw_string(font, p2, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 0.93, 0.82))

const ICONS := preload("res://scripts/hud_icons.gd")
