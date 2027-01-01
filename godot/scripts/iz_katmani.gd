extends Node3D
## Mermi izleri, kurşun delikleri, yerdeki kan, fırlayan kovanlar. Hepsi hazır havuzdan çizilir:
## her tür tek çizim çağrısıdır, oyun ortasında düğüm açılıp kapanmaz.

const DIR := "res://assets/gercek/efekt/"
const HOLES := 72
const POOLS := 36
const SHELLS := 28
const STREAKS := 28
const PUFFS := 56
const CHUNKS := 44
const DECAL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D kare : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 boya : source_color = vec3(1.0);
varying flat vec2 hucre;
void vertex() {
	float n = floor(INSTANCE_CUSTOM.x + 0.5);
	hucre = vec2(mod(n, 2.0), floor(n / 2.0));
	VERTEX.y += 0.004;
}
void fragment() {
	vec4 t = texture(kare, (clamp(UV, 0.01, 0.99) + hucre) * 0.5);
	ALBEDO = t.rgb * boya;
	ALPHA = t.a;
}
"""
const STREAK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D iz : source_color, filter_linear_mipmap, repeat_disable;
void fragment() {
	ALBEDO = texture(iz, UV).rgb * COLOR.rgb * 2.4;
	ALPHA = 1.0;
}
"""
## Duman, toz ve kan bulutu: kameraya dönen yüzler. Renk ayrı kanalda gelmez (bazı telefon
## sürücülerinde parçacık rengi siyah çıkıyordu); ton ve saydamlık örnek verisinden okunur.
const PUFF := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D kare : source_color, filter_linear_mipmap, repeat_disable;
uniform float dilim = 4.0;
uniform vec3 acik : source_color = vec3(1.0);
uniform vec3 koyu : source_color = vec3(0.3);
varying flat vec2 hucre;
varying flat vec2 hal;
void vertex() {
	float n = floor(INSTANCE_CUSTOM.x + 0.5);
	hucre = vec2(mod(n, dilim), floor(n / dilim));
	hal = INSTANCE_CUSTOM.yz;
	float a = INSTANCE_CUSTOM.w;
	vec2 k = vec2(cos(a) * VERTEX.x - sin(a) * VERTEX.y, sin(a) * VERTEX.x + cos(a) * VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(k, 0.05), 1.0);
}
void fragment() {
	vec4 t = texture(kare, (clamp(UV, 0.01, 0.99) + hucre) / dilim);
	ALBEDO = mix(koyu, acik, hal.y) * (0.45 + 0.75 * t.rgb);
	ALPHA = clamp(t.a * hal.x, 0.0, 1.0);
}
"""

var _holes: MultiMesh
var _pools: MultiMesh
var _shells: MultiMesh
var _streaks: MultiMesh
var _smokes: MultiMesh
var _mists: MultiMesh
var _hole_at := 0
var _smoke_at := 0
var _mist_at := 0
var _pool_at := 0
var _shell_at := 0
var _streak_at := 0
## kovan: [konum, hız, eksen, açı, kalan süre, boy]
var _flying := []
## iz: [baş, bitiş, yön, hız, boy, kalınlık]
var _lines := []
## bulut: [konum, hız, yavaşlama, yerçekimi, ilk boy, son boy, geçen süre, ömür, saydamlık, ton, kare, açı, dönüş]
var _clouds := []
var _drops := []
## kırık parça: [konum, hız, eksen, açı, kalan süre, ölçü]
var _bits := []
var _chunks: MultiMesh
var _chunk_at := 0
static var _layer: Node

static func of(scene: Node) -> Node:
	if is_instance_valid(_layer) and _layer.get_parent() == scene:
		return _layer
	if scene == null or not scene.is_inside_tree():
		return null
	_layer = (load("res://scripts/iz_katmani.gd") as GDScript).new()
	_layer.name = "IzKatmani"
	scene.add_child(_layer)
	return _layer

func _ready() -> void:
	var flat := PlaneMesh.new()
	flat.size = Vector2(1, 1)
	_holes = _pool(flat, HOLES, _decal("delik.png", Color(0.42, 0.4, 0.38)), true)
	_pools = _pool(flat, POOLS, _decal("kan_yer.png", Color(0.8, 0.8, 0.8)), true)
	var brass := CylinderMesh.new()
	brass.top_radius = 0.0052
	brass.bottom_radius = 0.0062
	brass.height = 0.036
	brass.radial_segments = 6
	brass.rings = 0
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.metallic = 0.55
	metal.roughness = 0.35
	metal.emission_enabled = true
	metal.emission = Color(0.35, 0.22, 0.07)
	metal.emission_energy_multiplier = 0.35
	_shells = _pool(brass, SHELLS, metal, false, true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [Vector3.RIGHT, Vector3.UP]:
		for corner in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, -1), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(corner.x, corner.y * 0.5 + 0.5))
			st.add_vertex(side * corner.y * 0.5 + Vector3(0, 0, -corner.x))
	var line := ShaderMaterial.new()
	var code := Shader.new()
	code.code = STREAK
	line.shader = code
	line.set_shader_parameter("iz", load(DIR + "iz.jpg"))
	_streaks = _pool(st.commit(), STREAKS, line, false, true)
	# Duvardan kopan sıva ve beton parçaları: yamuk dört yüzlü taş.
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_smooth_group(-1)
	var c := [Vector3(-0.5, -0.32, 0.38), Vector3(0.62, -0.26, 0.2), Vector3(0.05, -0.36, -0.58), Vector3(-0.08, 0.4, -0.05), Vector3(0.36, 0.22, 0.4)]
	for face in [[0, 2, 1], [0, 1, 4], [1, 3, 4], [0, 4, 3], [1, 2, 3], [2, 0, 3]]:
		for k in face:
			stone.add_vertex(c[k])
	stone.generate_normals()
	var rubble := StandardMaterial3D.new()
	rubble.vertex_color_use_as_albedo = true
	rubble.roughness = 0.95
	rubble.emission_enabled = true
	rubble.emission = Color(0.085, 0.08, 0.074)
	_chunks = _pool(stone.commit(), CHUNKS, rubble, false, true)
	for i in range(CHUNKS):
		_bits.append([])
	for i in range(SHELLS):
		_flying.append([])
	for i in range(STREAKS):
		_lines.append([])
	var face := QuadMesh.new()
	face.size = Vector2(1, 1)
	_smokes = _pool(face, PUFFS, _cloud_skin("duman.png", 4.0, Color(0.78, 0.74, 0.68), Color(0.36, 0.32, 0.27)), true)
	_mists = _pool(face, PUFFS / 2, _cloud_skin("kan.png", 2.0, Color(1.35, 1.0, 1.0), Color(0.7, 0.55, 0.55)), true)
	for i in range(PUFFS):
		_clouds.append([])
	for i in range(PUFFS / 2):
		_drops.append([])
	set_process(false)

func _cloud_skin(texture: String, cells: float, light: Color, dark: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var code := Shader.new()
	code.code = PUFF
	mat.shader = code
	mat.set_shader_parameter("kare", load(DIR + texture))
	mat.set_shader_parameter("dilim", cells)
	mat.set_shader_parameter("acik", light)
	mat.set_shader_parameter("koyu", dark)
	return mat

## Namlu dumanı: ince, öne doğru süzülür.
func smoke(at: Vector3, dir: Vector3, power := 1.0) -> void:
	for i in range(2):
		_cloud(at + dir * 0.12 * i, _spray(dir, 0.22) * randf_range(0.7, 1.9), 2.4, 0.5, 0.12 * power, randf_range(0.5, 0.75) * power, randf_range(0.5, 0.85), 0.17, 1.0)

## Merminin çarptığı yer: toz bulutu ve sıçrayan kıvılcım.
func dust(at: Vector3, normal: Vector3) -> void:
	for i in range(3):
		_cloud(at + normal * 0.05, _spray(normal, 0.55) * randf_range(0.5, 1.9), 2.6, -0.3, 0.1, randf_range(0.45, 0.8), randf_range(0.45, 0.8), 0.5, randf_range(0.15, 0.55))
	# Merminin açtığı yerden fışkıran sıva: dar, hızlı, sonra çöken toz.
	_cloud(at + normal * 0.1, _spray(normal, 0.12) * randf_range(3.6, 5.2), 6.5, -0.9, 0.09, randf_range(0.7, 1.05), randf_range(0.7, 1.1), 0.42, randf_range(0.3, 0.7))
	for i in range(2):
		_spark(at, _spray(normal, 0.8))
	var tone := randf_range(0.30, 0.46)
	for i in range(randi_range(2, 4)):
		_chip(at + normal * 0.04, _spray(normal, 0.75) * randf_range(1.6, 4.2) + Vector3.UP * randf_range(0.2, 1.3), randf_range(0.018, 0.055), Color(tone, tone * 0.96, tone * 0.9))

func _chip(at: Vector3, speed: Vector3, size: float, tint: Color) -> void:
	var i := _chunk_at
	_chunk_at = (_chunk_at + 1) % CHUNKS
	_chunks.visible_instance_count = maxi(_chunks.visible_instance_count, i + 1)
	_chunks.set_instance_color(i, tint)
	_bits[i] = [at, speed, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), randf() * TAU, 5.0, Vector3(size, size * randf_range(0.5, 1.0), size * randf_range(0.6, 1.3))]
	set_process(true)

## İsabet: ince kan bulutu.
func mist(at: Vector3, dir: Vector3, amount := 1.0) -> void:
	if OS.has_feature("play_store"):
		return
	for i in range(roundi(3.0 * amount)):
		var k := _mist_at
		_mist_at = (_mist_at + 1) % _drops.size()
		_drops[k] = [at, _spray(dir, 0.7) * randf_range(0.6, 2.3), 1.6, -4.5, 0.12, randf_range(0.35, 0.62) * amount, 0.0, randf_range(0.28, 0.45), 0.9, randf_range(0.3, 1.0), float(randi() % 4), randf() * TAU, randf_range(-1.5, 1.5)]
		_mists.visible_instance_count = maxi(_mists.visible_instance_count, k + 1)
	set_process(true)

func _cloud(at: Vector3, speed: Vector3, drag: float, pull: float, small: float, big: float, life: float, alpha: float, tone: float) -> void:
	var k := _smoke_at
	_smoke_at = (_smoke_at + 1) % PUFFS
	_clouds[k] = [at, speed, drag, pull, small, big, 0.0, life, alpha, tone, float(randi() % 16), randf() * TAU, randf_range(-0.9, 0.9)]
	_smokes.visible_instance_count = maxi(_smokes.visible_instance_count, k + 1)
	set_process(true)

static func _spray(dir: Vector3, wide: float) -> Vector3:
	return (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * wide).normalized()

func _spark(at: Vector3, dir: Vector3) -> void:
	var i := _streak_at
	_streak_at = (_streak_at + 1) % STREAKS
	_streaks.visible_instance_count = maxi(_streaks.visible_instance_count, i + 1)
	_streaks.set_instance_color(i, Color(1.0, 0.62, 0.22))
	_lines[i] = [at, at + dir * randf_range(0.5, 1.1), dir, 6.5, 0.22, 0.012]
	_draw_line(i)
	set_process(true)

func _drift(list: Array, many: MultiMesh, delta: float) -> bool:
	var busy := false
	for i in range(list.size()):
		var c: Array = list[i]
		if c.is_empty():
			continue
		c[6] = float(c[6]) + delta
		var k := float(c[6]) / float(c[7])
		if k >= 1.0:
			list[i] = []
			many.set_instance_transform(i, _hidden())
			continue
		busy = true
		var speed: Vector3 = c[1]
		speed *= maxf(0.0, 1.0 - float(c[2]) * delta)
		speed.y += float(c[3]) * delta
		c[1] = speed
		c[0] = (c[0] as Vector3) + speed * delta
		var size := lerpf(c[4], c[5], sqrt(k))
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), c[0]))
		many.set_instance_custom_data(i, Color(c[10], float(c[8]) * (1.0 - k) * minf(1.0, k * 12.0 + 0.4), c[9], float(c[11]) + float(c[12]) * k))
	return busy

func _decal(texture: String, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var code := Shader.new()
	code.code = DECAL
	mat.shader = code
	mat.set_shader_parameter("kare", load(DIR + texture))
	mat.set_shader_parameter("boya", tint)
	mat.render_priority = -4
	return mat

func _pool(mesh: Mesh, count: int, material: Material, custom: bool, colors := false) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = custom
	many.use_colors = colors
	many.mesh = mesh
	many.instance_count = count
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3(-250, -20, -250), Vector3(500, 80, 500))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return many

static func _hidden() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -30, 0))

func _on_surface(normal: Vector3, size: float) -> Basis:
	var side := normal.cross(Vector3.FORWARD if absf(normal.y) > 0.8 else Vector3.UP).normalized()
	return (Basis(normal, randf() * TAU) * Basis(side, normal, side.cross(normal))) * Basis.from_scale(Vector3(size, 1.0, size))

func hole(at: Vector3, normal: Vector3, size := 0.2) -> void:
	_holes.set_instance_transform(_hole_at, Transform3D(_on_surface(normal, size * randf_range(0.8, 1.25)), at + normal * 0.006))
	_holes.set_instance_custom_data(_hole_at, Color(float(randi() % 4), 0, 0, 0))
	_holes.visible_instance_count = maxi(_holes.visible_instance_count, _hole_at + 1)
	_hole_at = (_hole_at + 1) % HOLES

## Yerdeki kan: isabetin arkasına küçük damla, ölünün altına büyük birikinti (yavaşça yayılır).
func pool(at: Vector3, size: float, grow := 0.0) -> void:
	if OS.has_feature("play_store"):
		return
	var i := _pool_at
	_pool_at = (_pool_at + 1) % POOLS
	var basis := _on_surface(Vector3.UP, 1.0)
	_pools.set_instance_custom_data(i, Color(float(randi() % 4), 0, 0, 0))
	_pools.visible_instance_count = maxi(_pools.visible_instance_count, i + 1)
	if grow <= 0.0:
		_pools.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(size, 1, size)), at))
		return
	var tween := create_tween()
	tween.tween_method(func(k: float) -> void: _pools.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(size * k, 1, size * k)), at)), 0.25, 1.0, grow).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func shell(at: Vector3, right: Vector3, carried: Vector3, big := false) -> void:
	var i := _shell_at
	_shell_at = (_shell_at + 1) % SHELLS
	_shells.visible_instance_count = maxi(_shells.visible_instance_count, i + 1)
	_shells.set_instance_color(i, Color(0.62, 0.09, 0.06) if big else Color(0.86, 0.62, 0.24))
	_flying[i] = [at, right * randf_range(1.5, 2.6) + Vector3.UP * randf_range(1.4, 2.3) + carried * 0.8,
		Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), randf() * TAU, 3.0, 2.0 if big else 1.0]
	set_process(true)

func streak(from: Vector3, to: Vector3, color: Color, width := 0.035) -> void:
	var distance := from.distance_to(to)
	if distance < 2.0:
		return
	var i := _streak_at
	_streak_at = (_streak_at + 1) % STREAKS
	_streaks.visible_instance_count = maxi(_streaks.visible_instance_count, i + 1)
	_streaks.set_instance_color(i, color)
	var dir := (to - from) / distance
	_lines[i] = [from + dir * 0.6, to, dir, 150.0, clampf(distance * 0.42, 1.6, 7.5), width]
	_draw_line(i)
	set_process(true)

func _draw_line(i: int) -> void:
	var line: Array = _lines[i]
	var dir: Vector3 = line[2]
	var left := (line[1] as Vector3).distance_to(line[0])
	var length := minf(float(line[4]), left)
	var up := Vector3.RIGHT if absf(dir.y) > 0.95 else Vector3.UP
	_streaks.set_instance_transform(i, Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(line[5], line[5], length)), line[0]))

func _process(delta: float) -> void:
	var busy := _drift(_clouds, _smokes, delta)
	busy = _drift(_drops, _mists, delta) or busy
	for i in range(STREAKS):
		if (_lines[i] as Array).is_empty():
			continue
		var line: Array = _lines[i]
		line[0] += (line[2] as Vector3) * float(line[3]) * delta
		if ((line[1] as Vector3) - (line[0] as Vector3)).dot(line[2]) < 0.4:
			_lines[i] = []
			_streaks.set_instance_transform(i, _hidden())
			continue
		busy = true
		_draw_line(i)
	for i in range(CHUNKS):
		var b: Array = _bits[i]
		if b.is_empty():
			continue
		busy = true
		b[4] = float(b[4]) - delta
		var here: Vector3 = b[0]
		var v: Vector3 = b[1]
		v.y -= 11.0 * delta
		here += v * delta
		b[3] = float(b[3]) + delta * 15.0
		var low := float(get_meta("zemin", 0.0)) + (b[5] as Vector3).y * 0.4
		if here.y < low:
			here.y = low
			v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5) if absf(v.y) > 1.1 else Vector3.ZERO
		b[0] = here
		b[1] = v
		if v == Vector3.ZERO or float(b[4]) <= 0.0:
			_bits[i] = []
		_chunks.set_instance_transform(i, Transform3D(Basis(b[2], b[3]).scaled(b[5]), here))
	for i in range(SHELLS):
		if (_flying[i] as Array).is_empty():
			continue
		busy = true
		var s: Array = _flying[i]
		s[4] = float(s[4]) - delta
		if float(s[4]) <= 0.0:
			_flying[i] = []
			continue
		var at: Vector3 = s[0]
		var speed: Vector3 = s[1]
		speed.y -= 12.0 * delta
		at += speed * delta
		s[3] = float(s[3]) + delta * (22.0 if speed.length() > 1.0 else 0.0)
		var floor_y := float(get_meta("zemin", 0.0)) + 0.012
		if at.y < floor_y:
			at.y = floor_y
			speed = Vector3(speed.x * 0.45, -speed.y * 0.34, speed.z * 0.45) if absf(speed.y) > 0.9 else Vector3.ZERO
			if speed == Vector3.ZERO:
				s[4] = 0.0
		s[0] = at
		s[1] = speed
		_shells.set_instance_transform(i, Transform3D(Basis(s[2], s[3]).scaled(Vector3.ONE * float(s[5])), at))
	set_process(busy)


## Wet pavement and rain footsteps, original visual sparkles. Budgeted to 2/4/6
## particles using the existing fixed pool, without affecting collision.
func splash(at: Vector3) -> void:
	var grade := preload("res://scripts/graphics_quality.gd").quality()
	for i in range([2,4,6][grade]):
		_chip(at+Vector3(randf_range(-.10,.10),.02,randf_range(-.10,.10)),Vector3(randf_range(-.8,.8),randf_range(.45,1.35),randf_range(-.8,.8)),randf_range(.012,.032),Color(.53,.69,.80))
