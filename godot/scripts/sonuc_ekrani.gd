extends Control
## Gecenin sonu: şafak ya da yenilgi, yıldızlar, gecenin özeti, kazanılanlar ve sıradaki adım.

const UI := preload("res://scripts/arayuz.gd")
const PARCA := preload("res://scripts/menu_parca.gd")
var next_button: Button
var restart_button: Button
var _title: Label
var _date: Label
var _stars: HBoxContainer
var _facts: HBoxContainer
var _score: Label
var _best: Label
var _gains: HBoxContainer
var _news: Label
var _tone: ColorRect

func setup(on_next: Callable, on_restart: Callable, on_menu: Callable) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_tone = ColorRect.new()
	_tone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tone.color = Color(0.01, 0.012, 0.02, 0.74)
	_tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tone)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(960, 0)
	frame.add_theme_stylebox_override("panel", UI.panel(36, 26))
	center.add_child(frame)
	var box := UI.column(14)
	frame.add_child(box)
	_date = UI.text("", 20, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER, false)
	box.add_child(_date)
	_title = UI.text("", 58, UI.INK, true, HORIZONTAL_ALIGNMENT_CENTER, false)
	box.add_child(_title)
	_stars = UI.line(18)
	_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_stars)
	_facts = UI.line(12)
	box.add_child(_facts)
	var middle := UI.make_card("", 24, 12)
	box.add_child(middle)
	var line := UI.line(20)
	middle.add_child(line)
	var points := UI.column(-4)
	line.add_child(points)
	points.add_child(UI.text("SKOR", 18, UI.SOFT, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	_score = UI.text("", 42, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false)
	points.add_child(_score)
	_best = UI.text("", 18, UI.GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, false)
	points.add_child(_best)
	_gains = UI.line(22)
	_gains.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(_gains)
	_news = UI.text("", 20, UI.GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_news)
	var row := UI.line(14)
	box.add_child(row)
	_make(row, "ANA MENÜ", on_menu, "celik", 0.62)
	restart_button = _make(row, "TEKRAR DENE", on_restart, "celik", 0.8)
	next_button = _make(row, "SIRADAKİ YIL", on_next, "kizil", 1.35)
	next_button.visible = false

func _make(parent: Control, caption: String, action: Callable, kind: String, ratio: float) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = ratio
	button.pressed.connect(action)
	UI.style(button, kind, 24 if kind == "kizil" else 22)
	parent.add_child(button)
	return button

func present(data: Dictionary) -> void:
	var victory: bool = data.victory
	_date.text = data.date
	_title.text = "ŞAFAK DOĞDU" if victory else "ARINMA SENİ ALDI"
	_title.add_theme_color_override("font_color", Color("#ffd98a") if victory else UI.RED)
	_tone.color = Color(0.06, 0.035, 0.02, 0.66) if victory else Color(0.05, 0.004, 0.006, 0.78)
	for box in [_stars, _facts, _gains]:
		for child in box.get_children():
			child.queue_free()
	_stars.visible = victory
	for i in range(3):
		var star := UI.picture(UI.icon("yildiz"), Vector2(60, 60), UI.GOLD if i < int(data.stars) else Color(1, 1, 1, 0.14))
		_stars.add_child(star)
	for fact in data.facts:
		_facts.add_child(PARCA.fact(fact[0], fact[1], fact[2]))
	_score.text = data.score
	_best.text = "REKOR  %s" % data.best
	for gain in data.gains:
		var part := UI.line(8)
		_gains.add_child(part)
		part.add_child(UI.picture(UI.icon(gain[0]), Vector2(34, 34), gain[2]))
		part.add_child(UI.text(gain[1], 27, UI.INK, false, HORIZONTAL_ALIGNMENT_LEFT, false))
	_news.text = data.news
	_news.visible = data.news != ""
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
