extends Control
## Gerçek dokunma boyutlarıyla tam ekran düzenleme. Ana menüye dönünce taslak silinir.
signal finished
const Layout := preload("res://scripts/tus_duzeni.gd")
const Touch := preload("res://scripts/touch_button.gd")
const UI := preload("res://scripts/arayuz.gd")
const Fonts := preload("res://scripts/ui_fonts.gd")
const AQUA := Color("#77e7d7")
var data := Layout.read()
var points := {}
var icons := {}
var chosen := "fire"
var pointer := -1
var offset := Vector2.ZERO
var info: Label
var preset: Button
var bad := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	for key in Layout.KEYS:
		var icon := Touch.new()
		icon.icon = "fire" if key == "left" else key
		icon.fire = icon.icon == "fire"
		if key == "search":
			icon.label = "AÇ"
		add_child(icon)
		icon.set_process_input(false)
		icons[key] = icon
	var line := UI.line(8)
	add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	line.offset_left = 66
	line.offset_right = -66
	line.offset_top = 10
	line.offset_bottom = 65
	_action(line,"VAZGEÇ",func() -> void: finished.emit())
	preset = _action(line, "2 PARMAK", _next)
	_action(line,"BOY −",_adjust.bind(-0.1,0.0))
	_action(line,"BOY +",_adjust.bind(0.1,0.0))
	_action(line,"OPAKLIK −",_adjust.bind(0.0,-0.1))
	_action(line,"OPAKLIK +",_adjust.bind(0.0,0.1))
	_action(line,"SIFIRLA",_reset)
	_action(line,"KAYDET",_save,"kizil")
	info = UI.text("",21,AQUA,false,HORIZONTAL_ALIGNMENT_CENTER,false)
	add_child(info)
	info.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	info.offset_top = 71
	info.offset_bottom = 104
	resized.connect(_reflow)
	_reflow()
	preset.grab_focus()

func _action(parent: Control, text: String, callback: Callable, kind := "celik") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0,55)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	UI.style(b,kind,20)
	parent.add_child(b)
	return b

func _reflow() -> void:
	if size.x < 1 or not is_instance_valid(info):
		return
	points = Layout.layout(data,size,Layout.safe(size))
	for key in points:
		Layout.place(icons[key],points[key])
	preset.text = "2 PARMAK" if data.slot == 0 else "4 PARMAK"
	_caption()
	queue_redraw()

func _next() -> void:
	pointer = -1
	data.slot = 1 - data.slot
	bad = false
	_reflow()

func _reset() -> void:
	pointer = -1
	data.slots[data.slot] = {}
	bad = false
	_reflow()

func _save() -> void:
	if Layout.write(data) == OK:
		finished.emit()
	else:
		info.text = "Düzen kaydedilemedi. Cihazın boş alanını kontrol et."

func _caption() -> void:
	var v: Vector4 = points[chosen]
	var z: float = Layout.standard(size,Layout.safe(size),data.slot)[chosen].z
	var tip := "Bir tuş seç ve sürükle. Düzeni değiştirmek için parmak sayısına dokun."
	if bad:
		tip = "Buraya sığmıyor. Tuşları ayır veya boş bir alana taşı."
	info.modulate = Color("#ffac79") if bad else Color.WHITE
	info.text = "%s   •   Boy %%%d   •   Opaklık %%%d     /     %s" % [Layout.TITLES[Layout.KEYS.find(chosen)],roundi(100.0 * v.z / z),roundi(100.0*v.w),tip]

func _adjust(delta_size: float, delta_alpha: float) -> void:
	var point: Vector4 = points[chosen]
	var z: float = Layout.standard(size,Layout.safe(size),data.slot)[chosen].z
	point.z = clampf(point.z / z + delta_size,0.8,1.4) * z
	point.w = clampf(point.w + delta_alpha,0.4,1.0)
	_change(point)

func _change(v: Vector4) -> void:
	var inset := Layout.safe(size)
	bad = not Layout.valid(chosen,v,points,size,inset)
	if not bad:
		var original: Vector4 = Layout.standard(size,inset,data.slot)[chosen]
		data.slots[data.slot][chosen] = Vector4((v.x-inset.x)/(size.x-inset.x-inset.y),v.y/size.y,v.z/original.z,v.w)
		points[chosen] = v
		Layout.place(icons[chosen],v)
	_caption()
	queue_redraw()

func _take(at: Vector2, id: int) -> void:
	if pointer >= 0:
		return
	for key in points:
		var p: Vector4 = points[key]
		var diff := Vector2(p.x,p.y) - at
		if diff.length() <= p.z * 1.1:
			pointer = id
			offset = diff
			chosen = key
			bad = false
			_caption()
			queue_redraw()
			return

func _drag(at: Vector2, id: int) -> void:
	if id == pointer:
		var p: Vector4 = points[chosen]
		_change(Vector4(at.x + offset.x,at.y + offset.y,p.z,p.w))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_take(event.position,event.index)
		if pointer == event.index:
			if not event.pressed:
				pointer = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and pointer == event.index:
		_drag(event.position,event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_take(event.position,1000)
		elif pointer == 1000:
			pointer = -1
	elif event is InputEventMouseMotion and pointer == 1000:
		_drag(event.position,1000)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		pointer = -1

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.04,0.07,0.32))
	draw_rect(Rect2(0,0,size.x,110),Color(0.01,0.02,0.03,0.86))
	var dim := Color(0.79,0.83,0.88,0.47)
	var joy := Vector2(size.x * 0.14,size.y * 0.74)
	var mini := Vector2(107 + Layout.safe(size).x,148)
	draw_circle(joy,79,dim,false,2,true)
	draw_circle(joy,31,dim,false,2,true)
	draw_circle(mini,35,dim,false,2,true)
	draw_string(Fonts.body(),mini+Vector2(-25,6),"Harita",HORIZONTAL_ALIGNMENT_CENTER,50,16,dim)
	draw_string(Fonts.body(),joy+Vector2(-55,7),"Yürüyüş",HORIZONTAL_ALIGNMENT_CENTER,110,18,dim)
	draw_circle(size*0.5,13,dim,false,2,true)
	draw_circle(size*0.5,2,dim)
	var box := Rect2(size.x*0.5-194,size.y-112,388,58)
	draw_rect(box,dim,false,1.6)
	draw_string(Fonts.body(),box.position+Vector2(0,36),"Silahlar",HORIZONTAL_ALIGNMENT_CENTER,388,20,dim)
	var build := Rect2(size.x*0.5+204,size.y-134,206,80)
	if size.x - Layout.safe(size).y * 2.0 < 1470.0:
		build.position = Vector2(size.x*0.5-103,size.y-198)
	draw_rect(build,dim,false,1.6)
	draw_string(Fonts.body(),build.position+Vector2(0,46),"Savunma",HORIZONTAL_ALIGNMENT_CENTER,206,20,dim)
	if points.has(chosen):
		var p: Vector4 = points[chosen]
		draw_arc(Vector2(p.x,p.y),p.z+5,0,TAU,80,Color("#ff8a57") if bad else AQUA,3,true)
