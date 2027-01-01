extends RefCounted
## Menü sayfalarının hazır parçaları: afiş, seçim kartı, bilgi satırı, değer çubuğu, ürün kartı.

const UI := preload("res://scripts/arayuz.gd")
const FONTS := preload("res://scripts/ui_fonts.gd")

## Gecenin afişi: kutuyu dolduran resim, altta kararma, üstünde yıl ve bölüm bilgisi.
class Afis extends Control:
	var picture: Texture2D
	var plan := {}
	var map_name := ""
	var chapter := 1

	func _init() -> void:
		clip_contents = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var inner := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		draw_style_box(UI.card("", 0, 0), Rect2(Vector2.ZERO, size))
		if picture != null:
			var ps := picture.get_size()
			var k := maxf(inner.size.x / ps.x, inner.size.y / ps.y)
			var part := inner.size / k
			# Kesik köşeli çerçevenin içine: pahlar aynı açıda.
			var from := (ps - part) * Vector2(0.5, 0.35)
			var cut := 17.0
			var small := 7.0
			var e := inner.end
			var p := inner.position
			var shape := PackedVector2Array([p + Vector2(cut, 0), Vector2(e.x - small, p.y), Vector2(e.x, p.y + small), Vector2(e.x, e.y - cut), Vector2(e.x - cut, e.y), Vector2(p.x + small, e.y), Vector2(p.x, e.y - small), p + Vector2(0, cut)])
			var uv := PackedVector2Array()
			var tone := PackedColorArray()
			for v in shape:
				uv.append((from + (v - p) / k) / ps)
				tone.append(Color.WHITE)
			draw_polygon(shape, tone, uv, picture)
			var top := size.y * 0.3
			var dark := PackedColorArray([Color(0.02, 0.022, 0.03, 0.0), Color(0.02, 0.022, 0.03, 0.0), Color(0.02, 0.022, 0.03, 0.96), Color(0.02, 0.022, 0.03, 0.96)])
			draw_polygon(PackedVector2Array([Vector2(p.x, top), Vector2(e.x, top), Vector2(e.x, e.y - 130), Vector2(p.x, e.y - 130)]), dark)
			draw_polygon(PackedVector2Array([Vector2(p.x, e.y - 130.5), Vector2(e.x, e.y - 130.5), Vector2(e.x, e.y - cut), Vector2(e.x - cut, e.y), Vector2(p.x + small, e.y), Vector2(p.x, e.y - small)]), PackedColorArray([dark[2]]))
		# Kırmızı tarih şeridi.
		var tag := "ÖZEL GÖREV" if plan.get("ship",false) else "20 TEMMUZ %d" % int(plan.get("year", 2025))
		var body := FONTS.body()
		var wide := body.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 34
		draw_colored_polygon(PackedVector2Array([Vector2(24, 20), Vector2(24 + wide, 20), Vector2(14 + wide, 52), Vector2(14, 52)]), Color("#c5231b"))
		draw_string(body, Vector2(32, 43), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
		var bottom := size.y - 22
		var room := size.x - 52
		var big := FONTS.title()
		var px := 46
		var title := str(plan.get("name", ""))
		while px > 24 and big.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 2
		var lines := body.get_multiline_string_size(str(plan.get("news", "")), HORIZONTAL_ALIGNMENT_LEFT, room, 20).y
		var y := bottom - 34 - lines
		draw_string_outline(big, Vector2(26, y - 38), title, HORIZONTAL_ALIGNMENT_LEFT, room, px, 8, Color(0, 0, 0, 0.7))
		draw_string(big, Vector2(26, y - 38), title, HORIZONTAL_ALIGNMENT_LEFT, room, px, UI.INK)
		draw_string(body, Vector2(26, y - 10), "MAVİ UFUK   •   AÇIK DENİZ" if plan.get("ship",false) else "%d. BÖLÜM   •   %s   •   %s" % [chapter, map_name, str(plan.get("tag", ""))], HORIZONTAL_ALIGNMENT_LEFT, room, 20, UI.GOLD)
		draw_multiline_string(body, Vector2(26, y + 18), str(plan.get("news", "")), HORIZONTAL_ALIGNMENT_LEFT, room, 20, -1, Color("#dcd5ce"))
		draw_string(body, Vector2(26, bottom + 1), "TEHLİKE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.SOFT)
		var danger := int(plan.get("stars", 1))
		for i in range(10):
			var x := 92 + i * 21.0
			var bar := PackedVector2Array([Vector2(x + 4, bottom - 13), Vector2(x + 19, bottom - 13), Vector2(x + 15, bottom + 2), Vector2(x, bottom + 2)])
			draw_colored_polygon(bar, Color("#f0a53a").lerp(Color("#ff2f20"), i / 9.0) if i < danger else Color(1, 1, 1, 0.13))

## Basılabilir kart: içindeki yazı ve simgeler kartın çocuklarıdır, basışı kart alır.
class Secim extends Button:
	var body: HBoxContainer

	func _init(box: Vector2, chosen: bool, action: Callable) -> void:
		custom_minimum_size = box
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_PASS
		add_theme_stylebox_override("normal", UI.card("secili" if chosen else "", 14, 8))
		add_theme_stylebox_override("hover", UI.card("secili" if chosen else "", 14, 8))
		add_theme_stylebox_override("pressed", UI.card("secili", 14, 8))
		add_theme_stylebox_override("hover_pressed", UI.card("secili", 14, 8))
		add_theme_stylebox_override("disabled", UI.card("kapali", 14, 8))
		add_theme_stylebox_override("focus", UI.focus_ring())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		clip_text = true
		body = HBoxContainer.new()
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_theme_constant_override("separation", 12)
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_left = 14
		body.offset_right = -14
		body.offset_top = 6
		body.offset_bottom = -6
		add_child(body)
		button_down.connect(func() -> void: UI.click(self))
		pressed.connect(action)

## "HASAR ▮▮▮▮▯" satırı.
static func meter(caption: String, value: float, shown: String, kind := "kizil") -> VBoxContainer:
	var box := UI.column(3)
	var head := UI.line(6)
	box.add_child(head)
	var name := UI.text(caption, 18, UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	head.add_child(UI.text(shown, 19, UI.INK, false, HORIZONTAL_ALIGNMENT_RIGHT, false))
	box.add_child(UI.Cubuk.new(value, kind, 12.0))
	return box

## Simge + sayı + ad: sayfa üstündeki küçük bilgi kutusu.
static func fact(icon: String, value: String, caption: String, color := Color("#f3ede6")) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.pill(12, 7))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := UI.line(10)
	box.add_child(line)
	line.add_child(UI.picture(UI.icon(icon), Vector2(30, 30), color))
	var words := UI.column(-4)
	line.add_child(words)
	words.add_child(UI.text(value, 23, color, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	words.add_child(UI.text(caption, 15, UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	return box

## Bölüm başlığı: kırmızı çentik ve ince çizgi.
class Baslik extends Control:
	var words := ""

	func _init(value: String) -> void:
		words = value
		custom_minimum_size = Vector2(0, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var body := FONTS.body()
		draw_colored_polygon(PackedVector2Array([Vector2(6, 5), Vector2(13, 5), Vector2(7, 23), Vector2(0, 23)]), Color("#e23a2b"))
		draw_string(body, Vector2(20, 21), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.INK)
		var x := 32 + body.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		if x < size.x - 10:
			draw_line(Vector2(x, 15), Vector2(size.x, 15), Color(1, 1, 1, 0.13), 1.0)

## Yazı + açıklama sütunu.
static func words(title: String, desc: String, title_px := 22, desc_px := 18, color := Color("#f3ede6")) -> VBoxContainer:
	var box := UI.column(1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(UI.text(title, title_px, color))
	if desc != "":
		box.add_child(UI.text(desc, desc_px, UI.SOFT))
	return box

## Göreve girerken: gecenin resmi tam ekran, adı ve bir ipucu. Oyun açılırken ekranda bu durur.
class Yukleme extends Control:
	const TIPS := ["Kafadan vuruş iki kat can yakar.", "Eğilince nişanın toparlanır, siperin arkasında kalırsın.", "Kalkanlıya yandan ateş et ya da kalkanını sopayla kır.",
		"Kumaş ve alkolle çantandan molotof üretirsin.", "Dalga arası kısadır: şarjörünü doldur, tabyanı kur.", "Lazer çizgisi görürsen yerinden kalk: nişancı seni seçti."]
	var picture: Texture2D
	var plan := {}
	var map_name := ""
	var tip := ""

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tip = TIPS[randi() % TIPS.size()]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#08090c"))
		if picture != null:
			var ps := picture.get_size()
			var k := maxf(size.x / ps.x, size.y / ps.y)
			draw_texture_rect_region(picture, Rect2(Vector2.ZERO, size), Rect2((ps - size / k) * Vector2(0.5, 0.4), size / k), Color(0.86, 0.84, 0.86))
		var clear := Color(0.02, 0.022, 0.03, 0.0)
		var dark := Color(0.02, 0.022, 0.03, 0.97)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.35), Vector2(size.x, size.y * 0.35), size, Vector2(0, size.y)]), PackedColorArray([clear, clear, dark, dark]))
		var left := 70.0
		var y := size.y - 150.0
		draw_colored_polygon(PackedVector2Array([Vector2(left + 8, y - 74), Vector2(left + 17, y - 74), Vector2(left + 3, y + 22), Vector2(left - 6, y + 22)]), Color("#e23a2b"))
		draw_string(FONTS.body(), Vector2(left + 34, y - 52), "%s   •   %s" % [str(plan.get("date", "")), map_name], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.GOLD)
		draw_string_outline(FONTS.title(), Vector2(left + 32, y + 18), str(plan.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 200, 64, 10, Color(0, 0, 0, 0.6))
		draw_string(FONTS.title(), Vector2(left + 32, y + 18), str(plan.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 200, 64, UI.INK)
		draw_string(FONTS.body(), Vector2(left + 34, y + 62), tip, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.6, 22, Color("#d9d2cb"))
		draw_string(FONTS.body(), Vector2(size.x - 420, y + 62), "GECE HAZIRLANIYOR", HORIZONTAL_ALIGNMENT_RIGHT, 350, 22, UI.SOFT)
