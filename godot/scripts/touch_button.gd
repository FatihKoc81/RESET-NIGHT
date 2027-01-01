extends Control
## Yuvarlak eylem düğmesi. Her parmak ayrı izlenir (Godot Button yalnız ilk dokunuşu alır);
## dokunuş tüketilir, joystick ve bakış bölgesi onu görmez.

signal triggered
## Basılı tutulurken her karede (ateş düğmesi). Bağlanmamışsa "repeat" açıkken triggered yinelenir.
signal held

const ICONS := preload("res://scripts/hud_icons.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")
const DIR := "res://assets/arayuz/"
static var _plates := {}

var icon := ""
var radius := 40.0
var badge := ""
var label := ""
## 0..1 arası ilerleme halkası (sandık arama, bekleme); eksi değer gizler.
var progress := -1.0
var dimmed := false
## Seçili kalan düğme (nişan, eğilme, fener).
var active := false
var accent := Color(0.95, 0.96, 0.98)
var repeat := false
## Kırmızı ateş düğmesi.
var fire := false
## Düğmede sürüklenen parmak kamerayı çevirir.
var drag_look := false
## Oyun duraklatılmışken de çalışır (çanta düğmesi).
var works_paused := false
var _touch := -1
var _mouse := false
var _pop := 0.0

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
func refresh(new_badge: String, new_dimmed: bool, new_progress: float = -1.0, new_active := false) -> void:
	if new_badge != badge or new_dimmed != dimmed or new_active != active or absf(new_progress - progress) > 0.004:
		badge = new_badge
		dimmed = new_dimmed
		progress = new_progress
		active = new_active
		queue_redraw()

func set_icon(next: String) -> void:
	if icon != next:
		icon = next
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
			if drag_look and not touch.canceled:
				MobileInputManager.finish_drag()
			_touch = -1
			queue_redraw()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch:
			if drag_look:
				MobileInputManager.look_by(drag.relative)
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
	_pop = 1.0
	triggered.emit()
	queue_redraw()

func _process(delta: float) -> void:
	if is_held() and is_visible_in_tree() and not get_tree().paused:
		held.emit()
		if repeat:
			triggered.emit()
	if not is_visible_in_tree() and is_held():
		_touch = -1
		_mouse = false
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 5.0)
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_touch = -1
		_mouse = false

static func plate(name: String) -> Texture2D:
	if not _plates.has(name):
		_plates[name] = load(DIR + name)
	return _plates[name]

func _draw() -> void:
	var c := size * 0.5
	var down := is_held()
	var r := radius * (0.95 if down else 1.0)
	var alpha := 0.42 if dimmed else 1.0
	# Thin, translucent glass-style buttons preserve thumb targets and contrast.
	var fill := Color(.16,.075,.055,.62) if fire else Color(.025,.043,.060,.44)
	if active: fill = Color(.27,.19,.10,.64)
	if down: fill = Color(.46,.28,.12,.78)
	draw_circle(c,r,Color(fill, fill.a * alpha))
	draw_arc(c,r-1.0,0,TAU,48,Color(.84,.90,.97,.50*alpha) if not fire else Color(1.0,.46,.24,.85*alpha),1.8,true)
	if active or down:
		draw_arc(c,r-5.0,0,TAU,48,Color(1.0,.72,.31,.52*alpha),2.0,true)

	if _pop > 0.0:
		draw_arc(c, r + (1.0 - _pop) * 14.0, 0.0, TAU, 48, Color(1.0, 0.75, 0.4, _pop * 0.6), 2.5, true)
	if progress >= 0.0:
		draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48, Color("#ffb648"), 4.5, true)
	var tint := Color("#ffd391") if active and not down else accent
	ICONS.draw_icon(self, icon, c, r * (0.6 if not fire else 0.58), Color(tint, 0.96 * alpha))
	var font := FONTS.body()
	if badge != "":
		var fs := int(clampf(radius * 0.46, 14.0, 20.0))
		var w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(c + Vector2(r * 0.68, r * 0.66) - Vector2(w * 0.5 + 6.0, fs * 0.5 + 2.0), Vector2(w + 12.0, fs + 4.0))
		draw_rect(box, Color(0.04, 0.045, 0.06, 0.92))
		draw_rect(box, Color(1, 1, 1, 0.22 * alpha), false, 1.0)
		draw_string(font, box.position + Vector2(6.0, fs * 0.92), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.93, 0.8, maxf(alpha, 0.6)))
	if label != "":
		var fs2 := 19
		var w2 := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var at := c + Vector2(r + 8.0, 0)
		draw_rect(Rect2(at - Vector2(0, 14), Vector2(w2 + 18.0, 28)), Color(0.04, 0.045, 0.06, 0.8))
		draw_string(font, at + Vector2(9, 6.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 0.93, 0.82))
