extends Node3D
## Mermi izleri, kurşun delikleri, yerdeki kan, fırlayan kovanlar. Hepsi hazır havuzdan çizilir:
## her tür tek çizim çağrısıdır, oyun ortasında düğüm açılıp kapanmaz.

const DIR := "res://assets/gercek/efekt/"
const HOLES := 72
const POOLS := 36
const SHELLS := 28
const STREAKS := 28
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

var _holes: MultiMesh
var _pools: MultiMesh
var _shells: MultiMesh
var _streaks: MultiMesh
var _hole_at := 0
var _pool_at := 0
var _shell_at := 0
var _streak_at := 0
## kovan: [konum, hız, eksen, açı, kalan süre, boy]
var _flying := []
## iz: [baş, bitiş, yön, hız, boy, kalınlık]
var _lines := []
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
	for i in range(SHELLS):
		_flying.append([])
	for i in range(STREAKS):
		_lines.append([])
	set_process(false)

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
	var busy := false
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
