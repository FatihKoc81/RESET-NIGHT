extends Control
const Clock := preload("res://scripts/purge_clock.gd")
## Bölüm seçme ekranı: her kart bir yılın 20 Temmuz gecesi. Yana kaydırılır, kolla da gezilir.

signal chosen(chapter: int)
signal back
signal resume
signal ship_resume

const YEARS := preload("res://scripts/purge_years.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")
const UI := preload("res://scripts/arayuz.gd")
const PICTURES := "res://assets/ui/years/yil-%02d.jpg"
const CARD := Vector2(300, 496)

## Tek kart. Bütün yazıları kendi çizer; böylece 12 kart telefonda 12 basit düğme olur.
class YearCard extends Button:
	var plan := {}
	var open := false
	var done := false
	var current := false
	var stars := 0
	var best := 0
	var picture: Texture2D

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = CARD
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		clip_text = true
		for event in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
			event.connect(queue_redraw)
		button_down.connect(func() -> void: UI.click(self))

	func _line(value: String, y: float, size_px: int, color: Color, title := false, x := 16.0, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		var font := FONTS.title() if title else FONTS.body()
		var room := width if width > 0.0 else size.x - x - 14.0
		while size_px > 11 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > room:
			size_px -= 1
		draw_string(font, Vector2(x, y), value, align, room, size_px, color)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var hot := has_focus() or is_hovered()
		draw_style_box(UI.card("secili" if hot or current else ("" if open else "kapali"), 0, 0), Rect2(0, 0, w, h))
		# Oyunun kendi gecesinden kare, çerçevenin içinde.
		var top := 248.0
		if picture != null:
			var ps := picture.get_size()
			var crop := minf(ps.x / (w - 8), ps.y / (top - 34))
			var part := Vector2(w - 8, top - 34) * crop
			draw_texture_rect_region(picture, Rect2(4, 34, w - 8, top - 34), Rect2((ps - part) * 0.5, part), Color.WHITE if open else Color(0.34, 0.35, 0.38))
		var night := Color("#1d120d") if hot or current else Color("#0f1116")
		for i in range(18):
			draw_rect(Rect2(4, top - 90 + i * 5, w - 8, 5), Color(night, float(i) / 18.0))
		# Takvim yaprağı: kırmızı bant ve yıl.
		var red := Color("#b3221c") if open else Color("#4a2422")
		draw_colored_polygon(PackedVector2Array([Vector2(18, 4), Vector2(w - 9, 4), Vector2(w - 4, 9), Vector2(w - 4, 36), Vector2(4, 36), Vector2(4, 18)]), red)
		draw_rect(Rect2(4, 36, w - 8, 2), Color(0, 0, 0, 0.5))
		_line(YEARS.NIGHT, 27, 21, Color.WHITE if open else Color("#b8a5a3"), false, 0, w, HORIZONTAL_ALIGNMENT_CENTER)
		var ink := Color("#f6efe8") if open else Color("#7d848b")
		draw_string_outline(FONTS.title(), Vector2(0, top + 14), str(plan.year), HORIZONTAL_ALIGNMENT_CENTER, w, 90, 10, Color(0, 0, 0, 0.8))
		draw_string(FONTS.title(), Vector2(0, top + 14), str(plan.year), HORIZONTAL_ALIGNMENT_CENTER, w, 90, ink)
		_line("%d. BÖLÜM   •   %s" % [plan.chapter, YEARS.map_name(plan.chapter)], top + 46, 18, Color("#f5b04a") if open else Color("#7a6a4c"))
		_line(str(plan.name), top + 82, 31, ink, true)
		_line(str(plan.tag), top + 110, 19, Color("#b9c2ca") if open else Color("#666d74"))
		# Tehlike çubuğu.
		_line("TEHLİKE", top + 146, 17, Color("#a5adb4") if open else Color("#5c6369"))
		for i in range(10):
			var lit: bool = i < int(plan.stars)
			var tone := Color("#e8a53a").lerp(Color("#ef2f22"), i / 9.0) if lit else Color("#23282d")
			draw_rect(Rect2(88 + i * 19.5, top + 133, 15, 14), tone if open else tone.darkened(0.55))
		# Durum.
		var y := h - 52
		draw_line(Vector2(16, y), Vector2(w - 16, y), Color("#2a3036"), 1.0)
		if done:
			for i in range(3):
				_star(Vector2(27 + i * 25, y + 26), 10.0, Color("#ffc24d") if i < stars else Color("#343a40"))
			_line("REKOR %d" % best, y + 33, 17, Color("#cfd6dc"), false, 96, w - 112, HORIZONTAL_ALIGNMENT_RIGHT)
		elif open:
			_line("ŞAFAĞA KADAR DAYAN  ›", y + 34, 20, Color("#ff6a56"), false, 16, w - 32, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_lock(Vector2(29, y + 27))
			_line("Önce %d gecesini atlat" % (int(plan.year) - 1), y + 33, 17, Color("#8b9299"), false, 50)
		if is_pressed():
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.3, 0.2, 0.12))

	func _star(c: Vector2, r: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(10):
			var a := -PI / 2 + i * PI / 5
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.44))
		draw_colored_polygon(pts, color)

	func _lock(c: Vector2) -> void:
		var tone := Color("#8b9299")
		draw_arc(c + Vector2(0, -4), 6.0, PI, TAU, 14, tone, 2.6, true)
		draw_rect(Rect2(c + Vector2(-9, -3), Vector2(18, 13)), tone)
		draw_rect(Rect2(c + Vector2(-1.5, 1), Vector2(3, 5)), Color("#0b0d10"))

var _strip: ScrollContainer
var _row: HBoxContainer
var _foot: HBoxContainer
var _title: Label
var _hint: Label
var cards := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.018, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_title = Label.new()
	_title.text = "ARINMA GECESİ   •   20 TEMMUZ   •   " + Clock.WINDOW_LABEL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FONTS.make_title(_title, 38)
	_title.add_theme_color_override("font_color", Color("#f4ebe4"))
	_title.anchor_right = 1.0
	_title.offset_top = 22
	_title.offset_bottom = 72
	add_child(_title)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_color", Color("#c7b7ae"))
	_hint.anchor_right = 1.0
	_hint.offset_top = 74
	_hint.offset_bottom = 102
	add_child(_hint)
	_strip = ScrollContainer.new()
	_strip.name = "YearStrip"
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_strip.follow_focus = true
	_strip.scroll_deadzone = 12
	_strip.anchor_right = 1.0
	_strip.anchor_top = 0.5
	_strip.anchor_bottom = 0.5
	_strip.offset_top = -252
	_strip.offset_bottom = 266
	add_child(_strip)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_theme_constant_override("margin_left", 48)
	pad.add_theme_constant_override("margin_right", 48)
	pad.add_theme_constant_override("margin_top", 14)
	_strip.add_child(pad)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_row.add_theme_constant_override("separation", 18)
	pad.add_child(_row)
	_foot = HBoxContainer.new()
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_foot.add_theme_constant_override("separation", 16)
	_foot.anchor_right = 1.0
	_foot.anchor_top = 1.0
	_foot.anchor_bottom = 1.0
	_foot.offset_top = -80
	_foot.offset_bottom = -26
	add_child(_foot)

func refresh(saved_chapter := 0) -> void:
	for child in _row.get_children() + _foot.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	cards.clear()
	var file := ConfigFile.new()
	file.load(YEARS.RECORDS)
	var top := YEARS.open_until(file)
	_hint.text = "Her yıl bir gece. Her gece bir öncekinden zor.   Sıradaki: %s" % YEARS.date_of(top)
	for chapter in range(1, maxi(YEARS.BUILT.size(), top + 1) + 1):
		var card := YearCard.new()
		card.plan = YEARS.plan(chapter)
		card.open = chapter <= top
		card.current = chapter == top
		card.done = YEARS.is_done(chapter, file)
		card.stars = YEARS.stars_of(chapter, file)
		card.best = YEARS.best_of(chapter, file)
		card.disabled = not card.open
		card.focus_mode = Control.FOCUS_ALL if card.open else Control.FOCUS_NONE
		# Erişilebilirlik ve denetim için kartın adı düğme metninde de durur (görünmez).
		card.text = "%s %s" % [YEARS.title_of(chapter), YEARS.map_name(chapter)]
		card.picture = _picture(chapter)
		card.pressed.connect(func(): chosen.emit(chapter))
		_row.add_child(card)
		cards[chapter] = card
	_foot_button("‹   ANA MENÜ", func(): back.emit(),190)
	_foot_button("MAVİ UFUK  •  GEMİ",func(): chosen.emit(YEARS.SHIP_CHAPTER),230)
	if FileAccess.file_exists("user://save_ship.dat"):
		_foot_button("GEMİ KAYDI",func(): ship_resume.emit(),185)
	if saved_chapter > 0:
		_foot_button("KAYITTAN DEVAM ET   •   %s" % YEARS.date_of(saved_chapter), func(): resume.emit(), 430)
	_show_current.call_deferred(top)

func _picture(chapter: int) -> Texture2D:
	if chapter == YEARS.SHIP_CHAPTER:
		var shot := "res://assets/ship/atrium.jpg"
		return load(shot) as Texture2D if ResourceLoader.exists(shot) else load("res://assets/ship/mini_gemi.jpg") as Texture2D
	var id := chapter
	if chapter > YEARS.BUILT.size():
		id = 9 if chapter % 2 == 1 else 10
	var path := PICTURES % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

func _foot_button(caption: String, action: Callable, width := 230) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 54)
	button.pressed.connect(action)
	UI.style(button)
	_foot.add_child(button)

func _show_current(chapter: int) -> void:
	await get_tree().process_frame
	if not is_visible_in_tree() or not cards.has(chapter):
		return
	var card: Control = cards[chapter]
	_strip.scroll_horizontal = int(card.position.x + 48 - (_strip.size.x - card.size.x) * 0.5)
	card.grab_focus()
