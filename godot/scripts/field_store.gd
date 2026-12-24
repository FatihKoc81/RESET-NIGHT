extends VBoxContainer

signal closed
const GOLD:= Color("#ffbf62")
var balance:= Label.new()
var buttons:= {}
var profile: Node

const PLATE:= preload("res://scripts/night_plate.gd")
const FONTS:= preload("res://scripts/ui_fonts.gd")

static func style(button: Button, primary:= false) -> void :
	var plate:= button.get_node_or_null("NightPlate") as PLATE
	if plate == null:
		plate = PLATE.new()
		plate.name = "NightPlate"
		button.add_child(plate)
	plate.primary = primary
	plate.queue_redraw()
	var large:= primary and button.custom_minimum_size.y >= 56
	button.add_theme_font_override("font", FONTS.title() if large else FONTS.body())
	button.add_theme_font_size_override("font_size", 26 if large else 19)
	button.add_theme_color_override("font_outline_color", Color("#110909"))
	button.add_theme_constant_override("outline_size", 4 if large else 2)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for key in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("#939ba1"))

static func panel_skin() -> StyleBoxFlat:
	var box:= StyleBoxFlat.new()
	box.bg_color = Color("#090b0dfa")
	box.border_color = Color("#626367")
	box.set_border_width_all(1)
	box.border_width_top = 3
	box.border_color = Color("#944039")
	box.set_corner_radius_all(4)
	box.shadow_size = 17
	box.shadow_color = Color(0, 0, 0, 0.75)
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.content_margin_top = 22
	box.content_margin_bottom = 22
	return box

func _ready() -> void :
	profile = get_node("/root/PlayerProfile")
	add_theme_constant_override("separation", 8)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	balance.add_theme_color_override("font_color", GOLD)
	balance.add_theme_font_size_override("font_size", 22)
	add_child(balance)
	var note:= Label.new()
	note.text = "İmha başına 50 kredi  •  Her 5 imhada +150 kredi"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 17)
	add_child(note)
	for id in profile.GEAR:
		var data: Array = profile.GEAR[id]
		if id in ["standard", "plain"]:
			var title:= Label.new()
			title.text = "SİLAHLAR" if id == "standard" else "KIYAFETLER"
			title.add_theme_color_override("font_color", Color("#92ccff"))
			add_child(title)
		var row:= HBoxContainer.new()
		add_child(row)
		var info:= Label.new()
		info.text = data[1] + "\n" + data[2]
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 17)
		row.add_child(info)
		var b:= Button.new()
		b.custom_minimum_size = Vector2(174, 51)
		b.pressed.connect(_choose.bind(id))
		row.add_child(b)
		buttons[id] = b
	var back:= Button.new()
	back.text = "‹   GERİ"
	back.custom_minimum_size.y = 48
	style(back)
	back.pressed.connect( func(): closed.emit())
	add_child(back)
	_refresh()
	back.call_deferred("grab_focus")

func _choose(id: String) -> void :
	if profile.equip_item(id):
		var player:= get_tree().get_first_node_in_group("player")
		if is_instance_valid(player):
			player._apply_saved_character()
		var focused: bool = buttons[id].has_focus()
		_refresh()
		if not focused:
			return
		for b in buttons.values():
			if not b.disabled:
				b.grab_focus()
				break

func _refresh() -> void :
	balance.text = "%s KREDİ    /    %d İMHA    /    BONUS İÇİN %d" % [profile.format_number(profile.credits), profile.stat("kills"), 5 - profile.stat("kills") % 5]
	for id in buttons:
		var b: Button = buttons[id]
		var item: Array = profile.GEAR[id]
		var active: bool = profile.loadout[item[0]] == id
		var owned: bool = profile.owned.has(id)
		b.disabled = active or ( not owned and profile.credits < int(item[3]))
		b.text = ("KUŞANILDI" if active else "KUŞAN") if owned else ("%s KREDİ • AL" % profile.format_number(item[3]))
		style(b, not owned)
