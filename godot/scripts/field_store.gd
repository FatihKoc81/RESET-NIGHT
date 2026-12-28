extends VBoxContainer
## Oyun içindeki cephanelik: silah ve kıyafet alınır, kuşanılır (duraklatma ekranından açılır).

signal closed
const UI := preload("res://scripts/arayuz.gd")
const PARCA := preload("res://scripts/menu_parca.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
var _balance: Label
var _buttons := {}

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var head := UI.line(14)
	add_child(head)
	head.add_child(UI.Rozet.new("ates", "", true, 50.0))
	var title := UI.text("CEPHANELİK", 32, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UI.picture(UI.icon("jeton"), Vector2(30, 30), UI.GOLD))
	_balance = UI.text("", 26, UI.INK, false, HORIZONTAL_ALIGNMENT_RIGHT, false)
	head.add_child(_balance)
	var back := Button.new()
	back.text = "GERİ"
	back.custom_minimum_size = Vector2(130, 54)
	UI.style(back)
	UI.set_icon(back, "geri", 22)
	back.pressed.connect(func() -> void: closed.emit())
	head.add_child(back)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for id in PlayerProfile.GEAR:
		var item: Array = PlayerProfile.GEAR[id]
		var card := UI.make_card("", 14, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var box := UI.column(6)
		card.add_child(box)
		var top := UI.line(10)
		box.add_child(top)
		if item[0] == "outfit":
			top.add_child(UI.Rozet.new("yelek", "", false, 44.0))
		else:
			top.add_child(UI.picture(UI.gun_icon(str(ARSENAL.gun(id).model)), Vector2(92, 40), Color("#efeae4")))
		top.add_child(PARCA.words(str(item[1]), str(item[2]), 18, 14))
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 46)
		button.pressed.connect(_choose.bind(id))
		box.add_child(button)
		_buttons[id] = [button, card]
	var note := UI.text("İmha başına 50 kredi, her 5 imhada +150 kredi", 17, UI.SOFT, false, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(note)
	_refresh()
	back.call_deferred("grab_focus")

func _choose(id: String) -> void:
	if not PlayerProfile.equip_item(id):
		return
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		player._apply_saved_character()
	_refresh()

func _refresh() -> void:
	_balance.text = PlayerProfile.format_number(PlayerProfile.credits)
	for id in _buttons:
		var button: Button = _buttons[id][0]
		var item: Array = PlayerProfile.GEAR[id]
		var worn: bool = str(PlayerProfile.loadout.get(item[0], "")) == id
		var owned: bool = PlayerProfile.owned.has(id)
		button.disabled = worn or (not owned and PlayerProfile.credits < int(item[3]))
		button.text = "KUŞANILDI" if worn else ("KUŞAN" if owned else "%s   AL" % PlayerProfile.format_number(int(item[3])))
		UI.style(button, "celik" if owned else "altin", 18)
		(_buttons[id][1] as PanelContainer).add_theme_stylebox_override("panel", UI.card("secili" if worn else "", 14, 10))
