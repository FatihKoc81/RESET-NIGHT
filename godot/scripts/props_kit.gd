extends RefCounted
## RESET NIGHT sokak ve ev eşyaları: yerel koordinatta bir kez kurulur, harita parçalarına kopyalanır.
## Ön yön -Z, taban y = 0. Renkler character.gdshader malzeme koduna göre (KIT.cloth/metal/glow).

const KIT := preload("res://scripts/mesh_kit.gd")

static var _cache := {}

static func get_kit(kind: String):
	if not _cache.has(kind):
		_cache[kind] = _build(kind)
	return _cache[kind]

static func _c(hex: String) -> Color:
	return Color(hex)

static func _hash(p: Vector3) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453, 1.0)

static func _build(kind: String):
	var k := KIT.new()
	k.skinned = false
	match kind:
		"car_burned":
			_car(k, {"burned": true})
		"car_wreck":
			_car(k, {"paint": _c("#1c2836"), "rust": 0.35, "trunk": true, "broken": true})
		"car_wreck_red":
			_car(k, {"paint": _c("#4a1414"), "rust": 0.25, "broken": true})
		"car_parked":
			_car(k, {"paint": _c("#3a3d42"), "rust": 0.1})
		"car_police":
			_car(k, {"paint": _c("#d7d9dc"), "police": true, "rust": 0.05})
		"lamp_on":
			_lamp(k, true)
		"lamp_off":
			_lamp(k, false)
		"jersey":
			_jersey(k)
		"dumpster":
			_dumpster(k)
		"bags":
			_bags(k)
		"barrel":
			_barrel(k, false)
		"barrel_burnt":
			_barrel(k, true)
		"cone":
			_cone(k)
		"tires":
			_tires(k)
		"pole":
			_pole(k)
		"bus_stop":
			_bus_stop(k)
		"crates":
			_crates(k)
		"sandbags":
			_sandbags(k)
		"kiosk":
			_kiosk(k)
		"sofa":
			_sofa(k)
		"table":
			_table(k)
		"chair":
			_chair(k)
		"tv":
			_tv(k)
		"shelf":
			_shelf(k)
		"fridge":
			_fridge(k)
		"counter":
			_counter(k)
		"cabinet":
			_cabinet(k)
		"stairs":
			_stairs(k)
		"barricade":
			_barricade(k)
		"tree":
			_tree(k)
		"debris":
			_debris(k)
	return k

# ------------------------------------------------------------------ araba

static func _car(k, o: Dictionary) -> void:
	var burned := bool(o.get("burned", false))
	var police := bool(o.get("police", false))
	var paint_c: Color = o.get("paint", _c("#3a3d42"))
	var rust_amt := float(o.get("rust", 0.0))
	var char_c := _c("#121110")
	var rust_c := _c("#3d2414")
	var glass := KIT.metal(_c("#0b0d10"), 0.06)
	var black_glass := KIT.cloth(_c("#050505"), 0.9)
	var paint := KIT.metal(paint_c, 0.32)
	var trim := KIT.cloth(_c("#141516"), 0.6)
	var body_paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var h := _hash(p * 3.1)
		var n := 0.5 + 0.5 * sin(p.x * 3.7 + p.z * 2.3) * sin(p.y * 5.1 - p.z * 1.7)
		if burned:
			var soot := clampf(n * 1.3 - 0.2 + h * 0.2, 0.0, 1.0)
			return KIT.cloth(char_c.lerp(rust_c, soot * 0.7), 0.85)
		if police:
			if p.y > 0.55 and p.y < 0.82:
				return KIT.metal(_c("#16264a"), 0.35)
		if n * 0.8 + h * 0.3 < rust_amt:
			return KIT.cloth(rust_c.lerp(paint_c * 0.5, h), 0.8)
		return paint
	# Alt gövde (arka +Z, ön -Z).
	var lower := [
		[2.24, 0.5, 0.78, 0.16], [2.18, 0.6, 0.86, 0.3], [1.75, 0.66, 0.89, 0.36], [0.9, 0.67, 0.9, 0.37],
		[-0.9, 0.67, 0.9, 0.37], [-1.6, 0.64, 0.89, 0.33], [-2.08, 0.57, 0.86, 0.25], [-2.24, 0.49, 0.78, 0.15],
	]
	var rings := []
	for e in lower:
		rings.append({"c": Vector3(0, e[1], e[0]), "rx": e[2], "rz": e[3]})
	k.tube(rings, {"seg": 16, "pow": 4.5, "a": Vector3.RIGHT, "b": Vector3.UP, "paint": body_paint, "cap0": true, "cap1": true})
	# Kabin.
	var cab := [[1.6, 1.0, 0.8, 0.04], [1.3, 1.18, 0.75, 0.2], [0.75, 1.26, 0.71, 0.22], [-0.15, 1.26, 0.71, 0.22], [-0.6, 1.15, 0.75, 0.16], [-1.0, 1.0, 0.81, 0.03]]
	rings = []
	for e in cab:
		rings.append({"c": Vector3(0, e[1], e[0]), "rx": e[2], "rz": e[3]})
	var cab_paint := func(p: Vector3, d: Vector3, i: int) -> Color:
		if d.y > 0.8 and i > 0 and i < 5:
			return body_paint.call(p, d, i)
		if burned or bool(o.get("broken", false)) and d.x > 0.3:
			return black_glass
		return glass
	k.tube(rings, {"seg": 16, "pow": 3.2, "a": Vector3.RIGHT, "b": Vector3.UP, "paint": cab_paint, "cap0": true, "cap1": true})
	# Tekerlekler.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.36, 1.38]:
			var c := Vector3(0.79 * sx, 0.33, sz)
			if burned:
				k.rod(c - Vector3(0.1 * sx, 0, 0), c + Vector3(0.1 * sx, 0, 0), 0.25, 0.25, {"col": KIT.metal(_c("#2a2522"), 0.8), "seg": 12})
			else:
				k.rod(c - Vector3(0.12 * sx, 0, 0), c + Vector3(0.12 * sx, 0, 0), 0.33, 0.33, {"col": KIT.cloth(_c("#0e0e0f"), 0.8), "seg": 14})
				k.rod(c + Vector3(0.1 * sx, 0, 0), c + Vector3(0.13 * sx, 0, 0), 0.19, 0.17, {"col": KIT.metal(_c("#5c5f63"), 0.35), "seg": 10})
	# Tampon, plaka, farlar.
	k.rbox(Vector3(0, 0.42, -2.24), Vector3(1.66, 0.18, 0.14), {"col": trim, "seg": 8})
	k.rbox(Vector3(0, 0.44, 2.24), Vector3(1.66, 0.2, 0.14), {"col": trim, "seg": 8})
	if not burned:
		k.rbox(Vector3(0, 0.52, 2.32), Vector3(0.5, 0.11, 0.02), {"col": KIT.cloth(_c("#c8c8c0"), 0.5), "seg": 6})
	var head_c := KIT.cloth(_c("#202224"), 0.3) if burned or bool(o.get("broken", false)) else KIT.glow(_c("#9a9488"))
	var tail_c := KIT.cloth(_c("#1a0606"), 0.3) if burned else KIT.glow(_c("#5a0a08"))
	for sx: float in [-1.0, 1.0]:
		k.ellipsoid(Vector3(0.6 * sx, 0.66, -2.2), Vector3(0.16, 0.065, 0.04), {"col": head_c, "seg": 8, "rings": 4})
		k.rbox(Vector3(0.66 * sx, 0.76, 2.2), Vector3(0.3, 0.1, 0.05), {"col": tail_c, "seg": 6})
		k.rbox(Vector3(0.93 * sx, 1.02, -0.85), Vector3(0.08, 0.08, 0.14), {"col": trim, "seg": 6})
	if bool(o.get("trunk", false)):
		var lid := Basis(Vector3.RIGHT, -1.15)
		k.rbox(Vector3(0, 1.36, 1.92), Vector3(1.55, 0.06, 0.85), {"col": paint, "seg": 8, "basis": lid})
		k.rbox(Vector3(0, 0.98, 1.85), Vector3(1.4, 0.04, 0.7), {"col": KIT.cloth(_c("#0a0a0a"), 0.9), "seg": 6})
	if police:
		k.rbox(Vector3(0, 1.5, 0.3), Vector3(1.05, 0.1, 0.28), {"col": trim, "seg": 6})
		k.rbox(Vector3(-0.26, 1.58, 0.3), Vector3(0.48, 0.09, 0.22), {"col": KIT.glow(_c("#6a0806")), "seg": 6})
		k.rbox(Vector3(0.26, 1.58, 0.3), Vector3(0.48, 0.09, 0.22), {"col": KIT.glow(_c("#08166a")), "seg": 6})

# ------------------------------------------------------------------ sokak

static func _lamp(k, on: bool) -> void:
	var metal := KIT.metal(_c("#24272a"), 0.55)
	k.rbox(Vector3(0, 0.25, 0), Vector3(0.34, 0.5, 0.34), {"col": metal, "seg": 8})
	k.rod(Vector3(0, 0.4, 0), Vector3(0, 6.3, 0), 0.09, 0.06, {"col": metal, "seg": 10})
	var arm := PackedVector3Array()
	for i in 9:
		var t := float(i) / 8.0
		arm.append(Vector3(0, 6.1 + sin(t * PI) * 0.35 + t * 0.15, -t * 2.0))
	k.wire(arm, 0.05, {"col": metal, "seg": 8})
	k.rbox(Vector3(0, 6.32, -2.05), Vector3(0.3, 0.14, 0.62), {"col": metal, "seg": 8})
	var lens := KIT.glow(_c("#ffcf8a")) if on else KIT.metal(_c("#3a3c3e"), 0.2)
	k.rbox(Vector3(0, 6.24, -2.05), Vector3(0.22, 0.03, 0.5), {"col": lens, "seg": 6})

static func _jersey(k) -> void:
	var paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var stripe := p.y > 0.42 and p.y < 0.6
		if stripe:
			return KIT.cloth(_c("#8a1a16") if fposmod(p.x * 1.25, 1.0) < 0.5 else _c("#b8b4aa"), 0.7)
		var h := _hash(p * 5.0)
		return KIT.cloth(_c("#6a6862").lerp(_c("#4a4844"), h * 0.6), 0.85)
	var prof := [[0.0, 0.31], [0.22, 0.29], [0.3, 0.14], [0.78, 0.085], [0.8, 0.06]]
	var rings := []
	for e in prof:
		rings.append({"c": Vector3(0, e[0], 0), "rx": 1.0, "rz": e[1]})
	k.tube(rings, {"seg": 16, "pow": 8.0, "paint": paint, "cap0": true, "cap1": true})

static func _dumpster(k) -> void:
	var green := KIT.metal(_c("#1e3324"), 0.6)
	var paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var h := _hash(p * 4.0)
		if h > 0.82:
			return KIT.cloth(_c("#3a2416"), 0.85)
		return green
	k.rbox(Vector3(0, 0.75, 0), Vector3(1.9, 1.1, 1.15), {"paint": paint, "seg": 10, "bevel": 0.12})
	k.rbox(Vector3(0, 1.38, 0.1), Vector3(1.95, 0.08, 1.2), {"col": KIT.cloth(_c("#101512"), 0.6), "seg": 8, "basis": Basis(Vector3.RIGHT, -0.12)})
	for sx: float in [-0.75, 0.75]:
		for sz: float in [-0.42, 0.42]:
			k.rod(Vector3(sx, 0.1, sz) - Vector3(0.04, 0, 0), Vector3(sx, 0.1, sz) + Vector3(0.04, 0, 0), 0.1, 0.1, {"col": KIT.cloth(_c("#0c0c0c"), 0.8), "seg": 8})

static func _bags(k) -> void:
	var bag := KIT.cloth(_c("#0b0b0c"), 0.32)
	var spots := [Vector3(0, 0.26, 0), Vector3(0.5, 0.22, 0.15), Vector3(0.2, 0.2, 0.55), Vector3(-0.35, 0.18, 0.3), Vector3(0.25, 0.55, 0.2)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var r := 0.28 - 0.02 * float(i % 3)
		k.ellipsoid(p, Vector3(r, r * 0.95, r * 1.1), {"col": bag, "seg": 10, "rings": 6, "basis": Basis(Vector3.UP, float(i) * 1.3)})
		k.rod(p + Vector3(0, r * 0.9, 0), p + Vector3(0.03, r * 1.25, 0.02), 0.05, 0.015, {"col": bag, "seg": 6})

static func _barrel(k, burnt: bool) -> void:
	var col := KIT.metal(_c("#3a1c12"), 0.75) if burnt else KIT.metal(_c("#2b3a4a"), 0.55)
	var paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var h := _hash(p * 6.0)
		if burnt or h > 0.7:
			return KIT.cloth(_c("#1c120c").lerp(_c("#4a2616"), h), 0.85)
		return col
	var rings := []
	for e in [[0.0, 0.29], [0.05, 0.3], [0.3, 0.31], [0.32, 0.325], [0.35, 0.31], [0.6, 0.315], [0.62, 0.33], [0.65, 0.315], [0.88, 0.3], [0.9, 0.29]]:
		rings.append({"c": Vector3(0, e[0], 0), "rx": e[1], "rz": e[1]})
	k.tube(rings, {"seg": 14, "paint": paint, "cap0": true, "double": true, "inner_dark": 0.25})

static func _cone(k) -> void:
	var paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		if p.y > 0.3 and p.y < 0.42:
			return KIT.cloth(_c("#cfcfc8"), 0.5)
		return KIT.cloth(_c("#c4501a"), 0.6)
	k.rbox(Vector3(0, 0.02, 0), Vector3(0.38, 0.04, 0.38), {"col": KIT.cloth(_c("#1a1a1a"), 0.8), "seg": 6})
	k.tube([{"c": Vector3(0, 0.04, 0), "rx": 0.14, "rz": 0.14}, {"c": Vector3(0, 0.7, 0), "rx": 0.025, "rz": 0.025}], {"seg": 10, "paint": paint, "cap1": true})

static func _tires(k) -> void:
	var rubber := KIT.cloth(_c("#0d0d0e"), 0.75)
	for i in 3:
		var pts := PackedVector3Array()
		var y := 0.12 + float(i) * 0.24
		var off := Vector3(0.06 * float(i % 2), 0, -0.05 * float(i))
		for j in 17:
			var a := float(j) / 16.0 * TAU
			pts.append(off + Vector3(cos(a) * 0.3, y, sin(a) * 0.3))
		k.wire(pts, 0.12, {"col": rubber, "seg": 8})

static func _pole(k) -> void:
	var wood := KIT.cloth(_c("#2a1e16"), 0.85)
	k.rod(Vector3(0, 0, 0), Vector3(0, 8.2, 0), 0.14, 0.1, {"col": wood, "seg": 10})
	k.rbox(Vector3(0, 7.7, 0), Vector3(2.2, 0.12, 0.12), {"col": wood, "seg": 6})
	for sx: float in [-0.95, -0.35, 0.35, 0.95]:
		k.rod(Vector3(sx, 7.76, 0), Vector3(sx, 7.95, 0), 0.03, 0.025, {"col": KIT.cloth(_c("#4a5a5c"), 0.3), "seg": 6})
	k.rbox(Vector3(0.22, 6.6, 0), Vector3(0.32, 0.45, 0.3), {"col": KIT.metal(_c("#3a3d40"), 0.5), "seg": 8})

static func _bus_stop(k) -> void:
	var frame := KIT.metal(_c("#2a2d30"), 0.45)
	var glass := KIT.metal(_c("#1a2228"), 0.05)
	for sx: float in [-1.8, 1.8]:
		k.rod(Vector3(sx, 0, 0.6), Vector3(sx, 2.4, 0.6), 0.04, 0.04, {"col": frame, "seg": 6})
		k.rod(Vector3(sx, 0, -0.6), Vector3(sx, 2.4, -0.6), 0.04, 0.04, {"col": frame, "seg": 6})
	k.rbox(Vector3(0, 2.45, 0), Vector3(3.9, 0.08, 1.5), {"col": frame, "seg": 8})
	k.rbox(Vector3(0, 1.3, 0.6), Vector3(3.5, 1.9, 0.03), {"col": glass, "seg": 6})
	k.rbox(Vector3(-1.8, 1.3, 0), Vector3(0.03, 1.9, 1.15), {"col": glass, "seg": 6})
	k.rbox(Vector3(0, 0.45, 0.35), Vector3(2.4, 0.06, 0.35), {"col": KIT.cloth(_c("#3a2a1c"), 0.7), "seg": 6})
	var poster := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var band := smoothstep(0.95, 1.05, p.y) * (1.0 - smoothstep(1.35, 1.45, p.y))
		return KIT.glow(_c("#1c2630").lerp(_c("#5a3020"), band))
	k.rbox(Vector3(1.0, 1.3, 0.57), Vector3(1.1, 1.6, 0.04), {"paint": poster, "seg": 8})

static func _crates(k) -> void:
	var card := KIT.cloth(_c("#5a4228"), 0.9)
	var wood := KIT.cloth(_c("#4a3520"), 0.85)
	k.rbox(Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 0.6), {"col": wood, "seg": 8, "bevel": 0.08})
	k.rbox(Vector3(0.75, 0.25, 0.1), Vector3(0.6, 0.5, 0.5), {"col": card, "seg": 8, "bevel": 0.1, "basis": Basis(Vector3.UP, 0.3)})
	k.rbox(Vector3(0.1, 0.82, 0.05), Vector3(0.6, 0.44, 0.5), {"col": card, "seg": 8, "bevel": 0.1, "basis": Basis(Vector3.UP, -0.2)})
	k.rbox(Vector3(-0.6, 0.18, 0.2), Vector3(0.5, 0.36, 0.42), {"col": card, "seg": 8, "bevel": 0.1, "basis": Basis(Vector3.UP, 0.7)})

static func _sandbags(k) -> void:
	var sand := KIT.cloth(_c("#4e4532"), 0.95)
	for row in 3:
		for i in 4 - row:
			var x := (float(i) - float(3 - row) * 0.5) * 0.62
			k.ellipsoid(Vector3(x, 0.12 + float(row) * 0.21, 0), Vector3(0.32, 0.12, 0.22), {"col": sand, "seg": 10, "rings": 5})

static func _kiosk(k) -> void:
	var burnt := KIT.cloth(_c("#14110f"), 0.9)
	var paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var h := _hash(p * 2.0)
		return KIT.cloth(_c("#121010").lerp(_c("#3a2416"), h * 0.6), 0.9)
	k.rbox(Vector3(0, 1.25, 0), Vector3(2.8, 2.5, 2.2), {"paint": paint, "seg": 10, "bevel": 0.05})
	k.rbox(Vector3(0, 2.6, -0.2), Vector3(3.2, 0.15, 2.8), {"col": burnt, "seg": 8})
	k.rbox(Vector3(0, 1.4, -1.11), Vector3(2.2, 1.0, 0.03), {"col": KIT.cloth(_c("#020202"), 1.0), "seg": 6})

static func _debris(k) -> void:
	var conc := KIT.cloth(_c("#4a4844"), 0.9)
	for i in 7:
		var a := float(i) * 2.1
		var p := Vector3(cos(a) * 0.5 * (1.0 + float(i % 3) * 0.4), 0.06, sin(a) * 0.45)
		k.rbox(p, Vector3(0.25 + 0.1 * float(i % 2), 0.12, 0.2), {"col": conc, "seg": 6, "basis": Basis(Vector3.UP, a)})
	k.rod(Vector3(-0.8, 0.05, -0.2), Vector3(0.9, 0.12, 0.3), 0.02, 0.02, {"col": KIT.metal(_c("#4a2a18"), 0.8), "seg": 6})

static func _tree(k) -> void:
	k.rod(Vector3(0, 0, 0), Vector3(0, 3.2, 0), 0.18, 0.1, {"col": KIT.cloth(_c("#1a130e"), 0.9), "seg": 8})
	var leaf := KIT.cloth(_c("#0b120c"), 0.95)
	k.ellipsoid(Vector3(0, 4.2, 0), Vector3(1.8, 2.0, 1.7), {"col": leaf, "seg": 10, "rings": 7})
	k.ellipsoid(Vector3(0.7, 3.5, 0.4), Vector3(1.1, 1.2, 1.1), {"col": leaf, "seg": 8, "rings": 6})

# ------------------------------------------------------------------ ev içi

static func _sofa(k) -> void:
	var fab := KIT.cloth(_c("#3a2e2a"), 0.95)
	k.rbox(Vector3(0, 0.25, 0), Vector3(2.0, 0.42, 0.9), {"col": fab, "seg": 8, "bevel": 0.25})
	k.rbox(Vector3(0, 0.62, 0.36), Vector3(2.0, 0.6, 0.22), {"col": fab, "seg": 8, "bevel": 0.3})
	for sx: float in [-1.0, 1.0]:
		k.rbox(Vector3(0.92 * sx, 0.5, 0), Vector3(0.2, 0.5, 0.9), {"col": fab, "seg": 8, "bevel": 0.3})
	k.rbox(Vector3(-0.45, 0.5, -0.02), Vector3(0.85, 0.12, 0.7), {"col": KIT.cloth(_c("#463834"), 0.95), "seg": 8, "bevel": 0.4})
	k.rbox(Vector3(0.45, 0.5, -0.02), Vector3(0.85, 0.12, 0.7), {"col": KIT.cloth(_c("#463834"), 0.95), "seg": 8, "bevel": 0.4})

static func _table(k) -> void:
	var wood := KIT.cloth(_c("#3a281a"), 0.55)
	k.rbox(Vector3(0, 0.74, 0), Vector3(1.4, 0.05, 0.85), {"col": wood, "seg": 8})
	for sx: float in [-0.62, 0.62]:
		for sz: float in [-0.36, 0.36]:
			k.rbox(Vector3(sx, 0.36, sz), Vector3(0.05, 0.72, 0.05), {"col": wood, "seg": 6})

static func _chair(k) -> void:
	var wood := KIT.cloth(_c("#33241a"), 0.6)
	k.rbox(Vector3(0, 0.45, 0), Vector3(0.44, 0.04, 0.44), {"col": wood, "seg": 6})
	k.rbox(Vector3(0, 0.75, 0.2), Vector3(0.44, 0.55, 0.03), {"col": wood, "seg": 6})
	for sx: float in [-0.19, 0.19]:
		for sz: float in [-0.19, 0.19]:
			k.rbox(Vector3(sx, 0.22, sz), Vector3(0.035, 0.45, 0.035), {"col": wood, "seg": 6})

static func _tv(k) -> void:
	var dark := KIT.cloth(_c("#121212"), 0.5)
	k.rbox(Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 0.45), {"col": KIT.cloth(_c("#2a1e16"), 0.6), "seg": 8})
	k.rbox(Vector3(0, 0.98, 0.02), Vector3(1.2, 0.7, 0.06), {"col": dark, "seg": 8})
	k.rbox(Vector3(0, 0.98, -0.015), Vector3(1.12, 0.62, 0.01), {"col": KIT.metal(_c("#05070a"), 0.08), "seg": 6})

static func _shelf(k) -> void:
	var wood := KIT.cloth(_c("#2e2116"), 0.7)
	k.rbox(Vector3(0, 0.9, 0), Vector3(1.0, 1.8, 0.35), {"col": wood, "seg": 8, "bevel": 0.05})
	var books := [_c("#5a1c18"), _c("#1c3a4a"), _c("#4a4228"), _c("#2a2a2a"), _c("#3a1c3a")]
	for row in 3:
		var x := -0.4
		var i := row
		while x < 0.38:
			var w := 0.05 + 0.03 * float((i * 7) % 3)
			k.rbox(Vector3(x + w * 0.5, 0.35 + float(row) * 0.55, -0.02), Vector3(w * 0.9, 0.26, 0.24), {"col": KIT.cloth(books[i % books.size()], 0.8), "seg": 6})
			x += w
			i += 1

static func _fridge(k) -> void:
	var white := KIT.metal(_c("#8a8a84"), 0.4)
	k.rbox(Vector3(0, 0.9, 0), Vector3(0.7, 1.8, 0.65), {"col": white, "seg": 8, "bevel": 0.12})
	k.rbox(Vector3(0.28, 1.1, -0.34), Vector3(0.04, 0.5, 0.04), {"col": KIT.metal(_c("#3a3a3a"), 0.3), "seg": 6})
	k.rbox(Vector3(0, 1.32, -0.33), Vector3(0.68, 0.01, 0.02), {"col": KIT.cloth(_c("#2a2a2a"), 0.5), "seg": 4})

static func _counter(k) -> void:
	k.rbox(Vector3(0, 0.44, 0), Vector3(2.4, 0.88, 0.62), {"col": KIT.cloth(_c("#3e3a30"), 0.7), "seg": 8, "bevel": 0.05})
	k.rbox(Vector3(0, 0.9, 0), Vector3(2.45, 0.05, 0.66), {"col": KIT.cloth(_c("#5a5650"), 0.35), "seg": 8})
	for i in 4:
		k.rbox(Vector3(-0.9 + float(i) * 0.6, 0.6, -0.32), Vector3(0.02, 0.1, 0.02), {"col": KIT.metal(_c("#4a4a4a"), 0.3), "seg": 4})
	k.rbox(Vector3(0.6, 0.93, 0.0), Vector3(0.5, 0.03, 0.4), {"col": KIT.metal(_c("#6a6c70"), 0.2), "seg": 6})

static func _cabinet(k) -> void:
	var wood := KIT.cloth(_c("#3a2a1c"), 0.7)
	k.rbox(Vector3(0, 0.95, 0), Vector3(1.3, 1.9, 0.55), {"col": wood, "seg": 8, "bevel": 0.05})
	k.rbox(Vector3(-0.33, 0.95, -0.28), Vector3(0.6, 1.8, 0.02), {"col": KIT.cloth(_c("#46321f"), 0.65), "seg": 6})
	k.rbox(Vector3(0.48, 0.95, -0.55), Vector3(0.02, 1.8, 0.6), {"col": KIT.cloth(_c("#46321f"), 0.65), "seg": 6, "basis": Basis(Vector3.UP, 0.9)})
	for row in 3:
		k.rbox(Vector3(0.1, 0.45 + float(row) * 0.55, -0.1), Vector3(0.45, 0.28, 0.3), {"col": KIT.cloth([_c("#5a4a2a"), _c("#2a3a2a"), _c("#4a2a20")][row], 0.85), "seg": 6})

static func _stairs(k) -> void:
	var wood := KIT.cloth(_c("#2e2016"), 0.6)
	for i in 12:
		k.rbox(Vector3(0, 0.12 + float(i) * 0.24, -float(i) * 0.27), Vector3(1.1, 0.24, 0.3), {"col": wood, "seg": 6, "bevel": 0.1})
	k.rod(Vector3(0.55, 1.0, 0.1), Vector3(0.55, 3.9, -3.0), 0.025, 0.025, {"col": KIT.cloth(_c("#1e140e"), 0.5), "seg": 6})

static func _barricade(k) -> void:
	var wood := KIT.cloth(_c("#4a3622"), 0.85)
	var dark := KIT.cloth(_c("#2e2216"), 0.85)
	for sx: float in [-1.35, 1.35]:
		k.rbox(Vector3(sx, 0.75, 0.05), Vector3(0.14, 1.5, 0.14), {"col": dark, "seg": 6})
	for i in 4:
		var y := 0.3 + float(i) * 0.33
		var tilt := 0.06 * (float(i % 2) * 2.0 - 1.0)
		k.rbox(Vector3(0, y, -0.06), Vector3(3.1, 0.2, 0.05), {"col": wood if i % 2 == 0 else dark, "seg": 6, "basis": Basis(Vector3.BACK, tilt)})
	k.rbox(Vector3(0, 0.75, -0.11), Vector3(3.2, 0.18, 0.05), {"col": wood, "seg": 6, "basis": Basis(Vector3.BACK, 0.42)})
	var steel := KIT.metal(_c("#7a7c80"), 0.4)
	for i in 10:
		var x := -1.3 + float(i) * 0.29
		k.rod(Vector3(x, 0.3 + float(i % 4) * 0.33, -0.08), Vector3(x, 0.3 + float(i % 4) * 0.33, -0.16), 0.008, 0.004, {"col": steel, "seg": 4})
	var helix := PackedVector3Array()
	for i in 60:
		var t := float(i) / 59.0
		var a := t * TAU * 9.0
		helix.append(Vector3(lerpf(-1.4, 1.4, t), 1.55 + sin(a) * 0.14, cos(a) * 0.14))
	k.wire(helix, 0.006, {"col": steel, "seg": 4})
