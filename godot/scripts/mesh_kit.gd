extends RefCounted
## RESET NIGHT prosedürel mesh üretici (karakterler, silahlar, eşyalar).
## Halkalardan tüp (loft) kurar; her köşeye 4 kemik ağırlığı ve malzeme kodlu renk yazar.
## COLOR.rgb sRGB renk, COLOR.a malzeme kodu (bkz. shaders/character.gdshader).

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var col := PackedColorArray()
var bone := PackedInt32Array()
var wt := PackedFloat32Array()
var idx := PackedInt32Array()
var skinned := true

static func cloth(c: Color, rough: float = 0.9) -> Color:
	return Color(c.r, c.g, c.b, clampf(rough, 0.02, 0.98) * 0.5)

static func metal(c: Color, rough: float = 0.4) -> Color:
	return Color(c.r, c.g, c.b, 0.5 + clampf(rough, 0.0, 1.0) * 0.49)

static func glow(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 1.0)

static func ring(c: Vector3, rx: float, rz: float, w: Array = []) -> Dictionary:
	return {"c": c, "rx": rx, "rz": rz, "w": w}

func _weights(w: Array) -> void:
	var total := 0.0
	for e in w:
		total += float(e[1])
	if total <= 0.0:
		total = 1.0
	for q in 4:
		if q < w.size():
			bone.append(int(w[q][0]))
			wt.append(float(w[q][1]) / total)
		else:
			bone.append(0)
			wt.append(0.0)

func _copy_weights(from: int) -> void:
	for q in 4:
		bone.append(bone[from * 4 + q])
		wt.append(wt[from * 4 + q])

func _tri(a: int, b: int, c: int) -> void:
	# Godot ön yüzü saat yönünde: dış normal = (c - a) x (b - a).
	var fn := (v[c] - v[a]).cross(v[b] - v[a])
	if fn.dot(n[a] + n[b] + n[c]) < 0.0:
		idx.append(a)
		idx.append(c)
		idx.append(b)
	else:
		idx.append(a)
		idx.append(b)
		idx.append(c)

## rings: {c: Vector3, rx, rz, w: [[kemik, ağırlık], ...], a/b: halka eksenleri, col: Color}
## opts: seg, pow (süperelips), a, b, col, paint (Callable(p, yön, halka) -> Color), w, cap0, cap1, double
func tube(rings: Array, opts: Dictionary = {}) -> void:
	var seg: int = int(opts.get("seg", 12))
	var expo: float = float(opts.get("pow", 2.0))
	var axis_a: Vector3 = opts.get("a", Vector3.RIGHT)
	var axis_b: Vector3 = opts.get("b", Vector3.BACK)
	var paint: Callable = opts.get("paint", Callable())
	var base_col: Color = opts.get("col", Color(0.5, 0.5, 0.5, 0.45))
	var base_w: Array = opts.get("w", [[0, 1.0]])
	var start := v.size()
	var cols := seg + 1
	var count := rings.size()
	var travelled := 0.0
	for k in count:
		var r: Dictionary = rings[k]
		var c: Vector3 = r["c"]
		if k > 0:
			travelled += c.distance_to(rings[k - 1]["c"])
		var ra: Vector3 = r.get("a", axis_a)
		var rb: Vector3 = r.get("b", axis_b)
		var rx: float = float(r["rx"])
		var rz: float = float(r["rz"])
		var w: Array = r.get("w", base_w)
		if w.is_empty():
			w = base_w
		var ring_col: Color = r.get("col", base_col)
		for j in cols:
			var t := float(j) / float(seg) * TAU
			var ct := cos(t)
			var st := sin(t)
			var ea := ct
			var eb := st
			if expo != 2.0:
				ea = signf(ct) * pow(absf(ct), 2.0 / expo)
				eb = signf(st) * pow(absf(st), 2.0 / expo)
			var p := c + ra * (ea * rx) + rb * (eb * rz)
			v.append(p)
			n.append(Vector3.ZERO)
			uv.append(Vector2(float(j) / float(seg), travelled))
			if paint.is_valid():
				col.append(paint.call(p, (ra * ct + rb * st).normalized(), k))
			else:
				col.append(ring_col)
			if skinned:
				_weights(w)
	for k in count:
		var c: Vector3 = rings[k]["c"]
		var kp := mini(k + 1, count - 1)
		var km := maxi(k - 1, 0)
		for j in cols:
			var i := start + k * cols + j
			var jl := j - 1 if j > 0 else seg - 1
			var jr := j + 1 if j < seg else 1
			var tt := v[start + k * cols + jr] - v[start + k * cols + jl]
			var tl := v[start + kp * cols + j] - v[start + km * cols + j]
			var nn := tt.cross(tl)
			var out := v[i] - c
			if nn.length_squared() < 1e-14 or out.length_squared() < 1e-12:
				nn = (c - rings[kp]["c"]) if k == 0 else (c - rings[km]["c"])
			elif nn.dot(out) < 0.0:
				nn = -nn
			n[i] = nn.normalized() if nn.length_squared() > 0.0 else Vector3.UP
	for k in count - 1:
		for j in seg:
			var i0 := start + k * cols + j
			_tri(i0, i0 + cols, i0 + 1)
			_tri(i0 + 1, i0 + cols, i0 + cols + 1)
	if bool(opts.get("cap0", false)) and count > 1:
		_cap(start, seg, 0, rings[0]["c"] - rings[1]["c"])
	if bool(opts.get("cap1", false)) and count > 1:
		_cap(start, seg, count - 1, rings[count - 1]["c"] - rings[count - 2]["c"])
	if bool(opts.get("double", false)):
		_inner_shell(start, v.size(), float(opts.get("inner_dark", 0.35)))

func _cap(start: int, seg: int, k: int, outward: Vector3) -> void:
	var cols := seg + 1
	var nn := outward.normalized()
	var center := Vector3.ZERO
	for j in seg:
		center += v[start + k * cols + j]
	center /= float(seg)
	var ci := v.size()
	v.append(center)
	n.append(nn)
	uv.append(Vector2(0.5, 0.5))
	col.append(col[start + k * cols])
	if skinned:
		_copy_weights(start + k * cols)
	var base := v.size()
	for j in cols:
		var src := start + k * cols + j
		v.append(v[src])
		n.append(nn)
		uv.append(uv[src])
		col.append(col[src])
		if skinned:
			_copy_weights(src)
	for j in seg:
		_tri(ci, base + j, base + j + 1)

## Açık kabuklar (kukuleta, maske) içten de görünsün: ters yüzlü, koyu bir kopya.
func _inner_shell(from: int, to: int, dark: float) -> void:
	var offset := v.size() - from
	for i in range(from, to):
		v.append(v[i] - n[i] * 0.003)
		n.append(-n[i])
		uv.append(uv[i])
		var c := col[i]
		col.append(Color(c.r * dark, c.g * dark, c.b * dark, c.a))
		if skinned:
			_copy_weights(i)
	var tri_count := idx.size()
	# Bu kabuğa ait üçgenleri bul ve ters sırayla kopyala.
	var collected := PackedInt32Array()
	for t in range(0, tri_count, 3):
		var a := idx[t]
		if a >= from and a < to and idx[t + 1] >= from and idx[t + 1] < to:
			collected.append(a + offset)
			collected.append(idx[t + 2] + offset)
			collected.append(idx[t + 1] + offset)
	idx.append_array(collected)

func ellipsoid(center: Vector3, radii: Vector3, opts: Dictionary = {}) -> void:
	var basis: Basis = opts.get("basis", Basis())
	var steps: int = int(opts.get("rings", 8))
	var lat0: float = float(opts.get("lat0", -PI * 0.5))
	var lat1: float = float(opts.get("lat1", PI * 0.5))
	var rings := []
	for i in steps + 1:
		var lat := lerpf(lat0, lat1, float(i) / float(steps))
		var s := cos(lat)
		if absf(s) < 1e-5:
			s = 0.0
		rings.append({"c": center + basis.y * (sin(lat) * radii.y), "rx": radii.x * s, "rz": radii.z * s, "a": basis.x, "b": basis.z})
	tube(rings, opts)

## Yuvarlatılmış kutu (yerel y ekseni boyunca halkalar).
func rbox(center: Vector3, size: Vector3, opts: Dictionary = {}) -> void:
	var basis: Basis = opts.get("basis", Basis())
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var bv := minf(minf(hx, hy), hz) * float(opts.get("bevel", 0.35))
	var profile := [[-hy, bv], [-hy + bv * 0.3, bv * 0.32], [-hy + bv, 0.0], [hy - bv, 0.0], [hy - bv * 0.3, bv * 0.32], [hy, bv]]
	var rings := []
	for e in profile:
		rings.append({"c": center + basis.y * float(e[0]), "rx": hx - float(e[1]), "rz": hz - float(e[1]), "a": basis.x, "b": basis.z})
	var o := opts.duplicate()
	o["pow"] = opts.get("pow", 5.0)
	o["cap0"] = true
	o["cap1"] = true
	tube(rings, o)

## İki nokta arası koni/çubuk.
func rod(p0: Vector3, p1: Vector3, r0: float, r1: float, opts: Dictionary = {}) -> void:
	var axis := (p1 - p0).normalized()
	var helper := Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT
	var a := axis.cross(helper).normalized()
	var b := a.cross(axis).normalized()
	var o := opts.duplicate()
	o["a"] = a
	o["b"] = b
	if not o.has("cap0"):
		o["cap0"] = true
	if not o.has("cap1"):
		o["cap1"] = true
	tube([{"c": p0, "rx": r0, "rz": r0}, {"c": p1, "rx": r1, "rz": r1}], o)

## Noktalar dizisi boyunca boru (tel, kablo).
func wire(points: PackedVector3Array, radius: float, opts: Dictionary = {}) -> void:
	if points.size() < 2:
		return
	var rings := []
	var prev_a := Vector3.ZERO
	for i in points.size():
		var p := points[i]
		var dir := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var a: Vector3
		if prev_a == Vector3.ZERO:
			var helper := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
			a = dir.cross(helper).normalized()
		else:
			a = (prev_a - dir * prev_a.dot(dir)).normalized()
		prev_a = a
		var b := a.cross(dir).normalized()
		rings.append({"c": p, "rx": radius, "rz": radius, "a": a, "b": b})
	tube(rings, opts)

## Başka bir (yerel) kiti dönüşümle ekler; eşyaları bir kez kurup parçalara kopyalamak için.
func append(other, xf: Transform3D, tint: Color = Color(1, 1, 1, 1)) -> void:
	var base := v.size()
	var nb := xf.basis.orthonormalized()
	var count: int = other.v.size()
	for i in count:
		v.append(xf * other.v[i])
		n.append(nb * other.n[i])
	uv.append_array(other.uv)
	if tint == Color(1, 1, 1, 1):
		col.append_array(other.col)
	else:
		for i in count:
			var c: Color = other.col[i]
			col.append(Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
	if skinned:
		bone.append_array(other.bone)
		wt.append_array(other.wt)
	for i in other.idx:
		idx.append(base + i)

func is_empty() -> bool:
	return v.is_empty()

func commit(mesh: ArrayMesh = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	if skinned:
		arrays[Mesh.ARRAY_BONES] = bone
		arrays[Mesh.ARRAY_WEIGHTS] = wt
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := mesh if mesh != null else ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
