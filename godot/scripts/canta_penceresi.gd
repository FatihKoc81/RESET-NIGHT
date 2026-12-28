extends PanelContainer
## Çanta: eldeki eşyalar kutu kutu, sağda malzemesi yetenlerin üretildiği tarifler.

signal craft(recipe: String)
signal closed
const UI := preload("res://scripts/arayuz.gd")
const PARCA := preload("res://scripts/menu_parca.gd")
const BAG := preload("res://scripts/inventory_manager.gd")
const MADE := [["molotov", "molotof"], ["first_aid", "ilkyardim"], ["spiked_bat_upgrade", "sopa"], ["wire_trap", "kilit"]]
const STUFF := {"cloth": "Kumaş", "alcohol": "Alkol", "scrap_metal": "Hurda", "wire_roll": "Tel", "wood_plank": "Tahta"}
var _items: GridContainer
var _recipes := {}
var _shown := ""

func _init() -> void:
	add_theme_stylebox_override("panel", UI.panel(28, 22))
	custom_minimum_size = Vector2(860, 0)
	var box := UI.column(14)
	add_child(box)
	var head := UI.line(12)
	box.add_child(head)
	head.add_child(UI.Rozet.new("canta", "", true, 50.0))
	var title := UI.text("ÇANTA", 32, UI.INK, true, HORIZONTAL_ALIGNMENT_LEFT, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "KAPAT"
	close.custom_minimum_size = Vector2(150, 54)
	close.pressed.connect(func() -> void: closed.emit())
	UI.style(close)
	head.add_child(close)
	var row := UI.line(18)
	box.add_child(row)
	_items = GridContainer.new()
	_items.columns = 2
	_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items.add_theme_constant_override("h_separation", 10)
	_items.add_theme_constant_override("v_separation", 10)
	row.add_child(_items)
	var made := UI.column(8)
	made.size_flags_stretch_ratio = 1.15
	row.add_child(made)
	for entry in MADE:
		var id: String = entry[0]
		var card := PARCA.Secim.new(Vector2(0, 72), false, func() -> void: craft.emit(id))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.text = str(BAG.RECIPES[id].name)
		made.add_child(card)
		card.body.add_child(UI.Rozet.new(entry[1], "", false, 48.0))
		var need: PackedStringArray = []
		for part in BAG.RECIPES[id].cost:
			need.append("%s %d" % [STUFF.get(part, part), int(BAG.RECIPES[id].cost[part])])
		card.body.add_child(PARCA.words(str(BAG.RECIPES[id].name), "  +  ".join(need), 20, 16))
		card.body.add_child(UI.text("ÜRET", 20, UI.GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT, false))
		_recipes[id] = card

func refresh(bag: Node) -> void:
	var key := str(bag.inventory)
	if key == _shown:
		return
	_shown = key
	for child in _items.get_children():
		child.queue_free()
	var icons := {"molotov": "molotof", "first_aid": "ilkyardim", "spiked_bat": "sopa", "spiked_bat_upgrade": "sopa", "wire_trap": "kilit"}
	var any := false
	for id in BAG.ITEMS:
		var count := int(bag.inventory.get(id, 0))
		if count <= 0:
			continue
		any = true
		_items.add_child(PARCA.fact(icons.get(id, "sandik"), "%d / %d" % [count, int(BAG.ITEMS[id].max_stack)], str(BAG.ITEMS[id].name)))
	if not any:
		_items.add_child(UI.text("Henüz eşya yok. Sandıkları ara.", 20, UI.SOFT))
	for id in _recipes:
		var card: Button = _recipes[id]
		card.disabled = not bag.has_items(BAG.RECIPES[id].cost) or int(bag.inventory.get(id, 0)) >= int(BAG.ITEMS[id].max_stack)
		card.modulate = Color(1, 1, 1, 0.55) if card.disabled else Color.WHITE
