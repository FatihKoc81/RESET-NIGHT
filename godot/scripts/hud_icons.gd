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
static var _scope_icon: Texture2D
static var _fictional_icons := {}
static func fictional_icon(model: String) -> Texture2D:
	if not _fictional_icons.has(model):
		_fictional_icons[model] = load("res://assets/quality/%s.svg" % model)
	return _fictional_icons[model]


static func scope_icon() -> Texture2D:
	if _scope_icon == null:
		# Altı atlas hücresini ve eski kayıtları değiştirmeyen tek renk arayüz simgesi.
		var art := '<svg xmlns="http://www.w3.org/2000/svg" width="384" height="144"><path fill="white" d="M15 65L60 62L78 70H110L120 60H221L237 67H332V63H370V77H332V73H241L219 81H189L186 107L163 104L165 83H137L125 110L107 108L114 84L91 82L46 98L14 104Z M108 34H128L145 40H179L207 31H220V55H207L183 47H175V61H164V47H143V61H133V47L108 52Z M151 32H170V42H151Z M231 81H239L270 111H261Z"/></svg>'
		var image := Image.new()
		image.load_svg_from_string(art)
		_scope_icon = ImageTexture.create_from_image(image)
	return _scope_icon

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
	if model in ["kartal50","mt76"]:
		ci.draw_texture_rect(fictional_icon(model),box,false,col)
		return
	if model == "durbunlu":
		ci.draw_texture_rect(scope_icon(), box, false, col)
		return
	var index := GUN_ORDER.find(model)
	if index < 0:
		return
	if _guns == null:
		_guns = load(GUNS)
	var k := minf(box.size.x / 384.0, box.size.y / 144.0)
	var wide := Vector2(384, 144) * k
	ci.draw_texture_rect_region(_guns, Rect2(box.get_center() - wide * 0.5, wide),
		Rect2(Vector2(index % 2, index / 2) * Vector2(384, 144), Vector2(384, 144)), col)
