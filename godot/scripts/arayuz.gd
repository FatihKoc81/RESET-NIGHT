extends RefCounted
## Bütün düğme, pencere, kart, sürgü ve simgelerin ortak görünüşü: ana menünün çizik çeliği,
## kızıl camı ve altını. Dokular kendi üretimimiz (tools/harita/plaka.py), telefon ekranında
## keskin dursun diye iki kat büyük çizilir. install() varsayılan temayı da değiştirir; böylece
## oyunda hiçbir yerde düz düğme ya da düz kutu kalmaz.

const DIR := "res://assets/arayuz/"
const FONTS := preload("res://scripts/ui_fonts.gd")
const ICONS := preload("res://scripts/hud_icons.gd")
const INK := Color("#f3ede6")
const SOFT := Color("#c3bcb6")
const FAINT := Color("#8e9298")
const GOLD := Color("#ffc65a")
const RED := Color("#ff5a48")
const BLUE := Color("#62b6ff")
const GREEN := Color("#6fd67a")
const MENU_ORDER := ["jeton", "elmas", "kupa", "takvim", "kisi", "saat", "kalkan", "durbun", "tac", "mektup", "muzik", "titresim",
	"parmak", "oto", "konum", "arti", "oynat", "ileri", "simsek", "yelek", "araba", "ag", "cikis", "kalem"]

## Dokuz parçalı plaka: köşeleri bozulmadan her boya uzar, gölge ve parıltısı kutunun dışına taşar.
class Plaka extends StyleBox:
	var doku: Texture2D
	var kose := Vector2(33, 33)
	var pay := 14.0
	var ton := Color.WHITE

	func _draw(ci: RID, rect: Rect2) -> void:
		var out := rect.grow(pay)
		if doku == null or out.size.x <= 0.0 or out.size.y <= 0.0:
			return
		# Kutu iki köşeden darsa köşe payı küçülür, plaka ezilmez.
		var k := minf(1.0, minf(out.size.x / (kose.x * 2.0), out.size.y / (kose.y * 2.0))) * 0.5
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, Vector2(k, k), 0.0, out.position))
		RenderingServer.canvas_item_add_nine_patch(ci, Rect2(Vector2.ZERO, out.size / k), Rect2(Vector2.ZERO, doku.get_size()), doku.get_rid(),
			kose * 2.0, kose * 2.0, RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, ton)
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)

	func _get_draw_rect(rect: Rect2) -> Rect2:
		return rect.grow(pay)

	func _get_minimum_size() -> Vector2:
		return Vector2.ZERO

	func _test_mask(point: Vector2, rect: Rect2) -> bool:
		return rect.has_point(point)

static var _boxes := {}
static var _pics := {}

## Çizimde kullanılan doku elde tutulur; bırakılırsa ekrana beyaz kutu düşer.
static func tex(name: String) -> Texture2D:
	if not _pics.has(name):
		_pics[name] = load(DIR + name + ".png")
	return _pics[name]
static var _icons := {}
static var _icon_sheet: Texture2D

static func plate(texture: String, corner := 33.0, spread := 14.0, side := 18.0, edge := 8.0) -> Plaka:
	var key := "%s/%.0f/%.0f" % [texture, side, edge]
	if _boxes.has(key):
		return _boxes[key]
	var box := Plaka.new()
	box.doku = load(DIR + texture + ".png")
	box.kose = Vector2(corner, corner)
	box.pay = spread
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = edge
	box.content_margin_bottom = edge
	_boxes[key] = box
	return box

static func panel(side := 28.0, edge := 24.0) -> StyleBox:
	return plate("panel", 45, 14, side, edge)

static func card(state := "", side := 18.0, edge := 14.0) -> StyleBox:
	return plate("kart" + ("" if state == "" else "_" + state), 33, 14, side, edge)

static func pill(side := 14.0, edge := 6.0) -> StyleBox:
	return plate("hap", 19, 8, side, edge)

## kind: "kizil" (asıl iş), "altin" (ödül, satın alma), "celik" (geri kalan her şey).
static func style(button: Button, kind := "celik", font_px := 0) -> void:
	var base := "plaka_" + kind
	var px := font_px
	if px <= 0:
		px = 28 if kind == "kizil" and button.custom_minimum_size.y >= 60 else 20
	var titled := kind == "kizil" and px >= 24
	button.add_theme_font_override("font", FONTS.title() if titled else FONTS.body())
	button.add_theme_font_size_override("font_size", px)
	button.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.015, 0.85))
	button.add_theme_constant_override("outline_size", 5 if kind != "celik" else 3)
	button.add_theme_constant_override("h_separation", 10)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var on := plate(base + "_secili")
	button.add_theme_stylebox_override("normal", plate(base))
	button.add_theme_stylebox_override("hover", on if not DisplayServer.is_touchscreen_available() else plate(base))
	button.add_theme_stylebox_override("pressed", on if button.toggle_mode else plate(base + "_basili"))
	button.add_theme_stylebox_override("hover_pressed", on if button.toggle_mode else plate(base + "_basili"))
	button.add_theme_stylebox_override("disabled", plate(base + "_kapali"))
	button.add_theme_stylebox_override("focus", focus_ring())
	for key in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, Color.WHITE)
	for key in ["icon_normal_color", "icon_focus_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		button.add_theme_color_override(key, Color(1, 1, 1, 0.94))
	button.add_theme_color_override("font_disabled_color", Color("#8d9196"))
	button.add_theme_color_override("icon_disabled_color", Color("#767a80"))
	if not button.has_meta("bas"):
		button.set_meta("bas", true)
		button.button_down.connect(_press.bind(button, 0.97))
		button.button_up.connect(_press.bind(button, 1.0))

## Basınca düğme hafif içeri çöker.
static func _press(button: Button, to: float) -> void:
	if not button.is_inside_tree():
		return
	if to < 1.0:
		click(button)
	button.pivot_offset = button.size * 0.5
	button.create_tween().set_process_mode(Tween.TWEEN_PROCESS_IDLE).tween_property(button, "scale", Vector2(to, to), 0.06)

## Düğme sesi: gerçek mekanik tık (assets/audio/gercek).
static func click(node: Node) -> void:
	var sfx := node.get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("button", -9.0)

## Seçim halkası yalnız kol ya da klavye bağlıyken görünür; parmakla oynayana fazlalık olur.
static func focus_ring() -> StyleBox:
	if DisplayServer.is_touchscreen_available() and Input.get_connected_joypads().is_empty():
		return StyleBoxEmpty.new()
	return plate("odak", 32, 12)

static func icon(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var part := AtlasTexture.new()
	var at := MENU_ORDER.find(name)
	if at >= 0:
		part.atlas = load(DIR + "menu_ikon.png")
		part.region = Rect2(at % 6 * 128, at / 6 * 128, 128, 128)
	else:
		at = ICONS.ORDER.find(str(ICONS.ALIAS.get(name, name)))
		part.atlas = load(ICONS.SHEET)
		part.region = Rect2(at % 6 * 192, at / 6 * 192, 192, 192)
	part.filter_clip = true
	_icons[name] = part
	return part

static func gun_icon(model: String) -> Texture2D:
	if model in ["kartal50","mt76"]:
		return ICONS.fictional_icon(model)
	if model == "durbunlu":
		return ICONS.scope_icon()
	var key := "silah/" + model
	if not _icons.has(key):
		var part := AtlasTexture.new()
		var at := maxi(0, ICONS.GUN_ORDER.find(model))
		part.atlas = load(ICONS.GUNS)
		part.region = Rect2(at % 2 * 384, at / 2 * 144, 384, 144)
		part.filter_clip = true
		_icons[key] = part
	return _icons[key]

static func set_icon(button: Button, name: String, px := 26) -> void:
	button.icon = icon(name)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", px)

static func picture(texture: Texture2D, box: Vector2, tint := Color.WHITE) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = box
	view.modulate = tint
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return view

static func text(value: String, px := 20, color := INK, title := false, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := true) -> Label:
	# Telefonda okunmayacak kadar küçük yazı olmaz.
	px = maxi(px, 18)
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	if title:
		FONTS.make_title(label, px)
	else:
		label.add_theme_font_override("font", FONTS.body())
		label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	return label

## Altıgen çelik rozet, ortasında simge ya da sayı.
class Rozet extends Control:
	var simge := ""
	var yazi := ""
	var kizil := false
	var renk := Color.WHITE

	func _init(icon_name := "", caption := "", red := false, px := 52.0) -> void:
		simge = icon_name
		yazi = caption
		kizil = red
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := size * 0.5
		var ui: GDScript = load("res://scripts/arayuz.gd")
		var plate_tex: Texture2D = ui.tex("rozet_kizil" if kizil else "rozet")
		draw_texture_rect(plate_tex, Rect2(c - Vector2(s, s) * 0.58, Vector2(s, s) * 1.16), false)
		if yazi != "":
			var px := int(s * 0.46)
			draw_string(FONTS.title(), Vector2(0, c.y + px * 0.42), yazi, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, renk)
		elif simge != "":
			draw_texture_rect(ui.icon(simge), Rect2(c - Vector2(s, s) * 0.25, Vector2(s, s) * 0.5), false, renk)

## Dolan çubuk: "kizil", "altin", "mavi", "yesil".
class Cubuk extends Control:
	var oran := 0.0:
		set(value):
			oran = clampf(value, 0.0, 1.0)
			queue_redraw()
	var tur := "altin"
	var bolme := 0

	func _init(value := 0.0, kind := "altin", height := 14.0, parts := 0) -> void:
		tur = kind
		bolme = parts
		custom_minimum_size = Vector2(60, height)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		oran = value

	func _draw() -> void:
		var ui := load("res://scripts/arayuz.gd")
		var count := maxi(1, bolme)
		var gap := 5.0 if count > 1 else 0.0
		var wide := (size.x - gap * (count - 1)) / count
		for i in range(count):
			var box := Rect2(i * (wide + gap), 0, wide, size.y)
			draw_style_box(ui.plate("yol", 10, 3), box)
			var part := clampf(oran * count - i, 0.0, 1.0)
			if part > 0.02:
				draw_style_box(ui.plate("dolu_" + tur, 10, 3), Rect2(box.position, Vector2(maxf(size.y, box.size.x * part), size.y)))

## Kart: içine yerleşim konur; basılabilir hali Button'dur.
static func make_card(state := "", side := 18.0, edge := 14.0) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", card(state, side, edge))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	return box

static func column(gap := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	return box

static func line(gap := 12) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	return box

static func slider(low: float, high: float, step: float, value: float) -> HSlider:
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.value = value
	bar.custom_minimum_size = Vector2(160, 44)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar

## Açma kapama anahtarı: çelik topuz, açıkken kızıl yuva.
class Salter extends Button:
	func _init(value := false) -> void:
		toggle_mode = true
		button_pressed = value
		custom_minimum_size = Vector2(92, 46)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for s in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		toggled.connect(func(_on: bool) -> void: queue_redraw())

	func _draw() -> void:
		draw_texture_rect(load("res://scripts/arayuz.gd").tex("salter_acik" if button_pressed else "salter_kapali"), Rect2(Vector2(0, (size.y - 46) * 0.5), Vector2(92, 46)), false)

static func _half(texture: String) -> Texture2D:
	var image := (load(DIR + texture + ".png") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.resize(image.get_width() * 3 / 4, image.get_height() * 3 / 4, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)

## Varsayılan tema: elle biçim verilmemiş her denetim de aynı görünür.
static func install() -> void:
	var theme := ThemeDB.get_default_theme()
	if theme == null or theme.has_meta("reset_night"):
		return
	theme.set_meta("reset_night", true)
	for state in [["normal", ""], ["hover", "_secili"], ["pressed", "_basili"], ["hover_pressed", "_basili"], ["disabled", "_kapali"]]:
		theme.set_stylebox(state[0], "Button", plate("plaka_celik" + state[1]))
	theme.set_stylebox("focus", "Button", focus_ring())
	theme.set_font_size("font_size", "Button", 20)
	theme.set_stylebox("panel", "PanelContainer", panel())
	theme.set_stylebox("panel", "Panel", card())
	theme.set_stylebox("normal", "LineEdit", plate("giris", 20, 8, 18, 8))
	theme.set_stylebox("read_only", "LineEdit", plate("giris", 20, 8, 18, 8))
	theme.set_stylebox("focus", "LineEdit", plate("giris_odak", 20, 8, 18, 8))
	theme.set_font_size("font_size", "LineEdit", 21)
	theme.set_color("font_placeholder_color", "LineEdit", Color("#868b92"))
	theme.set_stylebox("slider", "HSlider", plate("yol", 10, 3, 6, 8))
	theme.set_stylebox("grabber_area", "HSlider", plate("dolu_kizil", 10, 3, 6, 8))
	theme.set_stylebox("grabber_area_highlight", "HSlider", plate("dolu_kizil", 10, 3, 6, 8))
	var knob := _half("topuz")
	theme.set_icon("grabber", "HSlider", knob)
	theme.set_icon("grabber_highlight", "HSlider", _half("topuz_basili"))
	theme.set_icon("grabber_disabled", "HSlider", knob)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0.02, 0.022, 0.028, 0.7)
	rail.set_corner_radius_all(4)
	rail.content_margin_left = 4
	rail.content_margin_right = 4
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("#b3261d")
	grab.set_corner_radius_all(4)
	theme.set_stylebox("scroll", "VScrollBar", rail)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", grab)
