extends RefCounted
## Simgeler: kendi çizimlerimiz ve oyundaki modellerin siluetleri (assets/arayuz, tools/harita/ikon.py).

const SHEET := "res://assets/arayuz/ikonlar.png"
const GUNS := "res://assets/arayuz/silah_ikon.png"
const CELL := 192.0
const ORDER := ["ates", "nisan", "sarjor", "egil", "kalk", "yuvarlan", "sopa", "molotof", "ilkyardim", "tara", "fener", "degistir",
	"canta", "dur", "sandik", "kafa", "kalp", "geri", "kilit", "onay", "yildiz", "ses", "kos"]
const ALIAS := {"bat": "sopa", "shotgun": "ates", "focus": "nisan", "scan": "tara", "reload": "sarjor", "molotov": "molotof",
	"flashlight": "fener", "medkit": "ilkyardim", "search": "sandik", "pause": "dur", "bag": "canta", "crouch": "egil", "stand": "kalk",
	"roll": "yuvarlan", "swap": "degistir", "skull": "kafa", "heart": "kalp", "back": "geri", "lock": "kilit", "check": "onay",
	"star": "yildiz", "sound": "ses", "run": "kos", "fire": "ates"}
const GUN_ORDER := ["tufek", "makineli", "kalas", "shotgun", "pistol", "sopa"]
static var _sheet: Texture2D
static var _guns: Texture2D

static func has_icon(name: String) -> bool:
	return str(ALIAS.get(name, name)) in ORDER

static func draw_icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var index := ORDER.find(str(ALIAS.get(name, name)))
	if index < 0:
		return
	if _sheet == null:
		_sheet = load(SHEET)
	ci.draw_texture_rect_region(_sheet, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0),
		Rect2(Vector2(index % 6, index / 6) * CELL, Vector2(CELL, CELL)), col)

## Silah silueti; kutuya oranı bozulmadan sığar.
static func draw_gun(ci: CanvasItem, model: String, box: Rect2, col: Color) -> void:
	var index := GUN_ORDER.find(model)
	if index < 0:
		return
	if _guns == null:
		_guns = load(GUNS)
	var k := minf(box.size.x / 384.0, box.size.y / 144.0)
	var wide := Vector2(384, 144) * k
	ci.draw_texture_rect_region(_guns, Rect2(box.get_center() - wide * 0.5, wide),
		Rect2(Vector2(index % 2, index / 2) * Vector2(384, 144), Vector2(384, 144)), col)
