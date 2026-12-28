extends Node
## Oyunun yazı tipleri (ikisi de SIL Open Font License, Türkçe harflerin hepsi var):
## Anton: büyük başlıklar (film afişi gibi). Barlow Condensed SemiBold: menü, düğme ve HUD yazıları.
## ✓ ▲ ▼ gibi işaretler bu yazı tiplerinde yok; telefonun sistem yazı tipi yedek olarak kullanılır.

const TITLE_PATH := "res://assets/fonts/Anton-Regular.ttf"
const BODY_PATH := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"

static var _title: Font
static var _body: Font

func _enter_tree() -> void:
	title()
	body()
	(load("res://scripts/arayuz.gd") as GDScript).install()

static func title() -> Font:
	if _title == null:
		_title = _with_fallback(TITLE_PATH)
	return _title

static func body() -> Font:
	if _body == null:
		_body = _with_fallback(BODY_PATH)
	return _body

static func _with_fallback(path: String) -> Font:
	var font := load(path) as FontFile
	if font == null:
		return ThemeDB.fallback_font
	# Projenin varsayılan yazı tipi zaten Barlow; onu yedek yapmak döngüye giriyordu.
	if font.fallbacks.is_empty():
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["sans-serif", "Roboto", "Noto Sans", "DejaVu Sans"])
		font.fallbacks = [system]
	return font

## Etikete başlık yazı tipi ve hafif gölge verir.
static func make_title(label: Label, font_size: int) -> void:
	label.add_theme_font_override("font", title())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 3)
