extends Control
## Ana menünün ön yüzü (sahibin gönderdiği son menü görseline göre). Arkada gerçek 3B karakol
## sahnesi döner; bu katman profil, kredi/elmas, sol sütun, alt sıra, sağdaki mod kartları,
## OYUNA BAŞLA ve HABER şeridini yerleştirir. Düğme görselleri o resimden kesilmiştir; sayılar,
## ad, seviye, XP çubuğu, kırmızı bildirim noktaları ve haber metni canlıdır (PlayerProfile).
## Ölçüler resmin 1870x841 piksel düzenindedir; sol grup sola, sağ grup sağa, logo ortaya yaslanır.

signal action(id: String)

const DIR := "res://assets/ui/menu/home/"
const FONTS := preload("res://scripts/ui_fonts.gd")
const YEARS := preload("res://scripts/purge_years.gd")
const DESIGN := Vector2(1870, 841)
const NEWS := [
	"Her yıl 20 Temmuz: şafağı gör, sıradaki yıl açılsın.",
	"SAVUNMA ve TAARRUZ artık ayrı görevler: kartlardan tarafını seç.",
	"Günlük görevler her gün yenilenir: kredi ve XP kazan.",
	"Ekip modunda özel oda koduyla internetten birlikte oynayın.",
]

## Düğme: resimden kesilmiş görsel, odakta altın çerçeve, basınca hafif küçülme, bildirim noktası.
class HomeButton extends Button:
	var tex: Texture2D
	var dot := false
	var ring := Color(1.0, 0.82, 0.45)

	func _init(texture: Texture2D, caption: String) -> void:
		tex = texture
		text = caption
		flat = true
		focus_mode = Control.FOCUS_ALL
		clip_text = true
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		button_down.connect(func():
			scale = Vector2(0.96, 0.96)
			load("res://scripts/arayuz.gd").click(self))
		button_up.connect(func(): scale = Vector2.ONE)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		resized.connect(func(): pivot_offset = size * 0.5)

	func _draw() -> void:
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			if is_hovered() or has_focus():
				draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.18))
		if has_focus():
			# Kolla gezerken seçili düğme: köşelerde ince altın ayraçlar.
			var arm := minf(18.0, size.y * 0.22)
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				var at := Vector2(corner.x * size.x, corner.y * size.y)
				var inward := Vector2(1.0 - corner.x * 2.0, 1.0 - corner.y * 2.0)
				draw_line(at, at + Vector2(inward.x * arm, 0), Color("#ffc35a"), 3.0, true)
				draw_line(at, at + Vector2(0, inward.y * arm), Color("#ffc35a"), 3.0, true)
		if dot:
			var r := clampf(size.y * 0.09, 5.0, 9.0)
			var c := Vector2(size.x - r * 1.9, r * 1.6)
			draw_circle(c, r + 1.5, Color(0.25, 0.0, 0.0))
			draw_circle(c, r, Color(0.92, 0.1, 0.12))
			draw_circle(c, r * 0.38, Color(1, 0.92, 0.9))

var _items: Array = []
var _buttons := {}
var _labels := {}
var _xp_bar: Control
var _night_goal := ""
var _news_index := 0
var _news_timer := 0.0
var start_button: HomeButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_layout)
	var profile := get_node_or_null("/root/PlayerProfile")
	if profile != null:
		profile.changed.connect(refresh)
	refresh()
	_layout()

func _tex(name: String) -> Texture2D:
	return load(DIR + name + ".png") as Texture2D

func _add(node: Control, rect: Rect2, side: String) -> Control:
	add_child(node)
	_items.append([node, rect, side, 0])
	return node

func _button(id: String, file: String, caption: String, rect: Rect2, side: String) -> HomeButton:
	var b := HomeButton.new(_tex(file), caption)
	b.name = id
	b.pressed.connect(func(): action.emit(id))
	_add(b, rect, side)
	_buttons[id] = b
	return b

## Etiket: ölçeklenen yazı boyutu (tasarım pikseli) ile.
func _text(id: String, rect: Rect2, side: String, size_px: int, color: Color, title := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONTS.title() if title else FONTS.body())
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	_items.append([l, rect, side, size_px])
	_labels[id] = l
	return l

func _build() -> void:
	# Logo ortada.
	var logo := TextureRect.new()
	logo.texture = _tex("logo")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(logo, Rect2(730, 0, 410, 240), "c")
	# Sol üst: profil.
	_button("profile", "plate_profile", "PROFİL", Rect2(28, 10, 408, 110), "l")
	_text("name", Rect2(158, 18, 230, 38), "l", 30, Color("#f2f2f2"))
	_text("level", Rect2(158, 52, 230, 30), "l", 24, Color("#d8d8d8"))
	_xp_bar = Control.new()
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.draw.connect(_draw_xp)
	_add(_xp_bar, Rect2(160, 86, 212, 13), "l")
	# Sağ üst: kredi, elmas, mesajlar, ayarlar.
	_button("credits", "plate_coins", "KREDİ", Rect2(1238, 12, 220, 70), "r")
	_text("credits", Rect2(1296, 20, 108, 52), "r", 30, Color.WHITE, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_button("diamonds", "plate_diamonds", "ELMAS", Rect2(1466, 12, 220, 70), "r")
	_text("diamonds", Rect2(1532, 20, 98, 52), "r", 30, Color.WHITE, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_button("messages", "btn_mail", "MESAJLAR", Rect2(1698, 12, 74, 70), "r")
	_button("settings", "btn_gear", "AYARLAR", Rect2(1782, 12, 74, 70), "r")
	# Sol sütun.
	var left := [["weapons", "btn_silahlar", "SİLAHLAR"], ["equipment", "btn_ekipman", "EKİPMAN"], ["character", "btn_karakter", "KARAKTER"], ["garage", "btn_garaj", "GARAJ"], ["market", "btn_market", "MARKET"]]
	for i in left.size():
		var e: Array = left[i]
		_button(e[0], e[1], e[2], Rect2(20, 152 + i * 94, 222, 86), "l")
	# Alt sıra.
	var bottom := [["missions", "btn_gorevler", "GÖREVLER"], ["achievements", "btn_basarimlar", "BAŞARIMLAR"], ["ranking", "btn_siralama", "SIRALAMA"], ["event", "btn_etkinlik", "ETKİNLİK"], ["rewards", "btn_oduller", "ÖDÜLLER"]]
	for i in bottom.size():
		var e: Array = bottom[i]
		_button(e[0], e[1], e[2], Rect2(386 + i * 166, 646, 152, 106), "l")
	# Sağ: mod kartları ve OYUNA BAŞLA.
	_button("story", "card_hikaye", "HİKÂYE MODU  •  Yılını seç", Rect2(1248, 96, 602, 186), "r")
	_button("attack", "card_taarruz", "TAARRUZ  •  Saldırı Görevi", Rect2(1248, 274, 602, 124), "r")
	_button("defense", "card_savunma", "SAVUNMA  •  Karakolu Koru", Rect2(1248, 396, 602, 116), "r")
	_button("coop", "card_ekip", "EKİP (CO-OP)", Rect2(1248, 510, 602, 122), "r")
	start_button = _button("start", "btn_start", "OYUNA BAŞLA", Rect2(1268, 656, 568, 140), "r")
	# Mavi Ufuk gemi görevi: ana ekrandan doğrudan seçilir.
	var ship := Button.new()
	ship.name = "ship"
	ship.text = "MAVİ UFUK  •  GEMİ GÖREVİ"
	ship.custom_minimum_size = Vector2(0, 64)
	preload("res://scripts/arayuz.gd").style(ship, "kizil", 26)
	ship.pressed.connect(func(): action.emit("ship"))
	_add(ship, Rect2(386, 566, 482, 70), "l")
	_buttons["ship"] = ship
	_text("side", Rect2(1300, 796, 520, 34), "r", 22, Color("#f5d7c0"), false, HORIZONTAL_ALIGNMENT_CENTER)
	# TV/gamepad route: from the default Start focus, UP follows the right
	# column to the real Settings button, and DOWN returns in reverse.
	var remote_path := ["start", "coop", "defense", "attack", "story", "settings"]
	for i in range(remote_path.size() - 1):
		var bottom_button: Control = _buttons[remote_path[i]]
		var top_button: Control = _buttons[remote_path[i + 1]]
		bottom_button.focus_neighbor_top = bottom_button.get_path_to(top_button)
		top_button.focus_neighbor_bottom = top_button.get_path_to(bottom_button)
	# Sol alt: haber şeridi.
	var news := TextureRect.new()
	news.texture = _tex("plate_news")
	news.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(news, Rect2(18, 752, 660, 66), "l")
	_text("news", Rect2(178, 760, 450, 50), "l", 25, Color("#f4f0ea"))

func _draw_xp() -> void:
	var size := _xp_bar.size
	_xp_bar.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.06, 0.9), true)
	_xp_bar.draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.45, 0.5, 0.8), false, 1.0)
	var profile := get_node_or_null("/root/PlayerProfile")
	var ratio: float = profile.xp_ratio() if profile != null else 0.0
	if ratio > 0.0:
		var inner := Rect2(Vector2(2, 2), Vector2((size.x - 4) * ratio, size.y - 4))
		_xp_bar.draw_rect(inner, Color("#f2a51f"), true)
		_xp_bar.draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.4)), Color(1, 0.85, 0.45, 0.6), true)

## Profil verisini (ad, seviye, kredi, elmas, noktalar) yeniden yazar.
func refresh() -> void:
	var profile := get_node_or_null("/root/PlayerProfile")
	if profile == null:
		return
	_labels["name"].text = profile.player_name
	_labels["level"].text = "Seviye %d   •   %d / %d XP" % [profile.level, profile.xp, profile.xp_to_next()]
	_labels["credits"].text = profile.format_number(profile.credits)
	_labels["diamonds"].text = profile.format_number(profile.diamonds)
	_buttons["messages"].dot = profile.unread_count() > 0
	_buttons["missions"].dot = profile.daily_ready_count() > 0
	_buttons["rewards"].dot = profile.reward_available()
	_buttons["achievements"].dot = profile.achievements_ready() > 0
	var cheapest := -1
	for id in profile.UPGRADES:
		var cost: int = profile.upgrade_cost(id)
		if cost > 0 and (cheapest < 0 or cost < cheapest):
			cheapest = cost
	_buttons["market"].dot = cheapest > 0 and profile.credits >= cheapest
	for b in _buttons.values():
		(b as Control).queue_redraw()
	_xp_bar.queue_redraw()
	if not _labels["news"].text:
		_labels["news"].text = NEWS[0]

func set_side(side: String, chapter := 1) -> void:
	var stars := YEARS.stars_of(chapter)
	_night_goal = "%d/3 yıldız   •   %%50 can + %d imha" % [stars, YEARS.star_target(YEARS.plan(chapter))]
	if stars == 3:
		_night_goal = "3/3 yıldız   •   Rekor %d" % YEARS.best_of(chapter)
	elif chapter == 1 and stars == 0:
		_night_goal = "İlk hedefin üç ikmal sandığı"
	_news_index = 0
	_news_timer = 0.0
	_labels["news"].text = _night_goal
	_labels["side"].text = "%s  •  %s  •  %s" % [YEARS.date_of(chapter), YEARS.plan(chapter).name, "SAVUNMA" if side == "defense" else "TAARRUZ"]

func _process(delta: float) -> void:
	_news_timer += delta
	var label: Label = _labels.get("news")
	if label == null:
		return
	if _news_timer > 6.0:
		_news_timer = 0.0
		_news_index = (_news_index + 1) % NEWS.size()
		label.text = _night_goal if _news_index == 0 and _night_goal != "" else NEWS[_news_index]
	label.modulate.a = clampf(minf(_news_timer * 3.0, (6.0 - _news_timer) * 3.0), 0.0, 1.0)

func _layout() -> void:
	var view := size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var k := minf(view.y / DESIGN.y, view.x / DESIGN.x)
	var top_margin := 0.0
	for item in _items:
		var node: Control = item[0]
		var r: Rect2 = item[1]
		var side: String = item[2]
		var x := r.position.x * k
		if side == "r":
			x = view.x - (DESIGN.x - r.position.x) * k
		elif side == "c":
			x = view.x * 0.5 - (DESIGN.x * 0.5 - r.position.x) * k
		var y := r.position.y * k + top_margin
		if r.position.y >= 640.0:
			y = view.y - (DESIGN.y - r.position.y) * k
		node.position = Vector2(x, y)
		node.size = r.size * k
		var font_px: int = item[3]
		if font_px > 0:
			(node as Label).add_theme_font_size_override("font_size", maxi(10, roundi(font_px * k)))
