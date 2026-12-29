extends RefCounted
## Oyun ve düzenleyici için aynı yerleşim. Ekran oranı veya kamera boşluğu değişebilir.
const PATH := "user://tus_duzeni.cfg"
const KEYS := ["fire","focus","crouch","roll","reload","bat","molotov","medkit","scan","flashlight","left","search"]
const TITLES := ["Ateş","Nişan","Eğil","Yuvarlan","Doldur","Sopa","Molotof","İlk yardım","Tara","Fener","Sol ateş","Etkileşim"]
const BASE := [
	Vector3(-128,-132,60), Vector3(-50,-248,38), Vector3(-38,-44,35),
	Vector3(-138,-28,33), Vector3(-230,-66,32), Vector3(-242,-158,36),
	Vector3(-164,-244,34), Vector3(-254,-246,32), Vector3(-34,-334,29),
	Vector3(-112,-328,29), Vector3(0,0,41), Vector3(0,0,37)
]

static func read() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	var data := {"slot":clampi(int(cfg.get_value("hud","slot",0)),0,1), "slots":[{},{}]}
	for slot in 2:
		var section := str(slot)
		for key in KEYS:
			if not cfg.has_section_key(section,key):
				continue
			var v: Variant = cfg.get_value(section,key)
			if v is Vector4 and v.is_finite():
				data.slots[slot][key] = Vector4(clampf(v.x,0,1),clampf(v.y,0,1),clampf(v.z,0.8,1.4),clampf(v.w,0.35,1.0))
	return data

static func write(data: Dictionary) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("hud","slot",data.slot)
	for slot in 2:
		for key in data.slots[slot]:
			cfg.set_value(str(slot),key,data.slots[slot][key])
	return cfg.save(PATH)

static func safe(view: Vector2) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var window := Vector2(DisplayServer.window_get_size())
	if window.x <= 0:
		return Vector2.ZERO
	var area := Rect2(DisplayServer.get_display_safe_area())
	return Vector2(clampf(area.position.x/window.x*view.x,0,64),clampf((window.x-area.end.x)/window.x*view.x,0,64))

static func standard(view: Vector2, inset: Vector2, slot: int) -> Dictionary:
	var scale := clampf(view.y / 720.0, 0.8, 1.25)
	var margin := clampf(view.y * 0.03, 14.0, 26.0)
	var anchor := view - Vector2(margin + inset.y,margin)
	var result := {}
	for i in KEYS.size():
		var v: Vector3 = BASE[i]
		var center := anchor + Vector2(v.x,v.y) * scale
		if KEYS[i] == "left":
			center = Vector2(margin + inset.x + 48 * scale,view.y * 0.47)
		elif KEYS[i] == "search":
			center = Vector2(view.x * 0.5 + 118 * scale,view.y * 0.6)
		if slot == 1:
			if KEYS[i] == "left":
				center = Vector2(inset.x + 110 * scale, 265 * scale)
			elif KEYS[i] == "focus":
				center = Vector2(anchor.x - 80 * scale, 180 * scale)
		result[KEYS[i]] = Vector4(center.x,center.y,v.z * scale,1.0)
	return result

static func valid(key: String, test: Vector4, points: Dictionary, view: Vector2, inset: Vector2) -> bool:
	var c := Vector2(test.x,test.y)
	var r := test.z
	if c.x < inset.x + r + 8 or c.x > view.x - inset.y - r - 8 or c.y < r + 113 or c.y > view.y - r - 8:
		return false
	if Rect2(inset.x,0,206,205).grow(r).has_point(c):
		return false
	if Rect2(view.x * 0.5 - 204, view.y - 126,408,126).grow(r).has_point(c):
		return false
	var build := Rect2(view.x * 0.5 + 204, view.y - 134,206,80)
	if view.x - 2.0 * inset.y < 1470.0:
		build.position = Vector2(view.x*0.5-103,view.y-198)
	if build.grow(r).has_point(c):
		return false
	if c.distance_to(view * 0.5) < 58 + r:
		return false
	if c.distance_to(Vector2(view.x * 0.14,view.y * 0.74)) < 92 + r:
		return false
	for other in points:
		if other != key:
			var v: Vector4 = points[other]
			if c.distance_to(Vector2(v.x,v.y)) < (r + v.z) * 1.11:
				return false
	return true

static func layout(data: Dictionary, view: Vector2, inset: Vector2) -> Dictionary:
	var result := standard(view,inset,data.slot)
	var original := result.duplicate()
	var custom: Dictionary = data.slots[data.slot]
	var span := view - Vector2(inset.x + inset.y,0)
	for key in custom:
		var value: Vector4 = custom[key]
		result[key] = Vector4(inset.x + span.x * value.x,span.y * value.y,original[key].z * value.z,value.w)
	# Çakışan ya da sistem tuşlarının altında kalan konumu güvenli düzene geri al.
	for iteration in custom.size():
		var changed := false
		for key in custom:
			if result[key] != original[key] and not valid(key,result[key],result,view,inset):
				result[key] = original[key]
				changed = true
		if not changed:
			break
	return result

static func place(button: Control, value: Vector4) -> void:
	button.place(Vector2(value.x,value.y),value.z)
	button.modulate.a = value.w
