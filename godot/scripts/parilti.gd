extends Node3D
## Gecenin havası: lambaların çevresindeki parıltı, sokak lambasının altına inen ışık hüzmesi,
## caddeye gerilmiş ampul dizileri ve yerde sürünen ince pus. Her tür tek çizim çağrısıdır.
## Parıltı duvarın arkasından görünmez: birkaç lamba her karede ışınla yoklanır, yavaşça söner.

const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float guc = 1.0;
varying flat vec4 v;
void vertex() {
	v = INSTANCE_CUSTOM;
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float uzak = length(c);
	v.a *= smoothstep(1.2, 5.0, uzak) * (1.0 - smoothstep(55.0, 85.0, uzak));
	float boy = length(MODEL_MATRIX[1].xyz) * (1.0 + uzak * 0.02) * step(0.003, v.a);
	// Kendi direği ve duvarı kesmesin diye kameraya doğru çekilir; önündeki engel yine örter.
	c *= 1.0 - min(0.9, uzak * 0.3) / max(uzak, 0.01);
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * boy, 0.0), 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float g = max(0.0, 1.0 - r);
	ALBEDO = v.rgb * (g * g * g * 0.55 + exp(-r * r * 22.0) * 0.5) * v.a * guc;
	ALPHA = 1.0;
}
"""
const CONE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float guc = 1.0;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
varying flat vec4 v;
varying vec3 w;
void vertex() {
	v = INSTANCE_CUSTOM;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float kenar = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float boy = clamp(UV.y * 2.0, 0.0, 1.0);
	float toz = 0.72 + 0.56 * texture(gurultu, vec2(w.x + w.z, w.y) * 0.13 + vec2(TIME * 0.012, TIME * -0.02)).r;
	ALBEDO = v.rgb * kenar * pow(1.0 - boy, 1.7) * smoothstep(0.0, 0.04, boy) * toz * v.a * guc;
	ALPHA = 1.0;
}
"""
const MIST := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D kare : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 renk = vec3(0.17, 0.17, 0.20);
uniform float guc = 0.2;
varying flat vec2 hucre;
varying float sol;
void vertex() {
	float t = INSTANCE_CUSTOM.x;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(sin(TIME * 0.05 + t * 6.3) * 2.6, sin(TIME * 0.09 + t * 11.0) * 0.12, cos(TIME * 0.04 + t * 9.0) * 1.6);
	vec3 bak = normalize((INV_VIEW_MATRIX[3].xyz - at) * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
	vec3 p = at + vec3(bak.z, 0.0, -bak.x) * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	vec4 c = VIEW_MATRIX * vec4(p, 1.0);
	sol = smoothstep(3.0, 9.0, length(c.xyz)) * (1.0 - smoothstep(34.0, 55.0, length(c.xyz)));
	hucre = vec2(mod(floor(t * 16.0), 4.0), floor(floor(t * 16.0) / 4.0));
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec4 t = texture(kare, (clamp(UV, 0.02, 0.98) + hucre) * 0.25);
	ALBEDO = renk * (0.6 + 0.6 * t.r);
	ALPHA = t.a * guc * sol * smoothstep(0.0, 0.22, 1.0 - UV.y);
}
"""
## Caddeye gerilen ampuller (yalnız Karakol): [baş, son].
const STRINGS := [[Vector3(-21.0, 6.9, 18.3), Vector3(-17.5, 6.3, 36.4)], [Vector3(-14.0, 6.9, 18.3), Vector3(-4.0, 6.4, 36.4)], [Vector3(16.0, 6.9, 18.3), Vector3(10.5, 6.3, 36.4)], [Vector3(30.0, 6.9, 18.3), Vector3(24.5, 6.4, 36.4)]]

var _halo: MultiMesh
var _rows := []
var _shown: PackedFloat32Array = []
var _seen: PackedFloat32Array = []
var _next := 0
var _mats: Array[ShaderMaterial] = []
var _bulbs: StandardMaterial3D
var _level := 1.0
var _goal := 1.0

## from_z: menüde yalnız duvarın önündeki lambalar (orada çarpışma kutusu yok, ışın yoklaması çalışmaz).
func build(map_name: String, weather: String, from_z := -999.0) -> void:
	name = "Parilti"
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gercek/harita/%s_isik.json" % map_name))
	var cones := []
	for r in list:
		if str(r.g) != "B":
			continue
		var at := Vector3(r.p[0], r.p[1], r.p[2])
		if at.z < from_z:
			continue
		var tone := Color(r.c[0], r.c[1], r.c[2])
		if str(r.t) == "spot":
			var strong := clampf(sqrt(float(r.e) / 52.0), 0.6, 1.2)
			_rows.append([at, 1.7 * strong, tone, 0.62 * strong])
			cones.append([at, Vector3(r.d[0], r.d[1], r.d[2]).normalized(), float(r.a), tone])
		else:
			_rows.append([at, clampf(0.6 + float(r.e) * 0.2, 0.6, 1.3), tone, clampf(0.24 + float(r.e) * 0.10, 0.24, 0.5)])
	if map_name == "karakol":
		_garland()
	var face := QuadMesh.new()
	face.size = Vector2(2, 2)
	_halo = _many(face, _rows.size(), _skin(HALO))
	for i in range(_rows.size()):
		_shown.append(0.0)
		_seen.append(1.0)
		_halo.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(_rows[i][1])), _rows[i][0]))
		_halo.set_instance_custom_data(i, Color(0, 0, 0, 0))
	_beams(cones)
	_mist(map_name, weather)

func _skin(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = code
	mat.shader = shader
	return mat

func _many(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = count
	many.custom_aabb = AABB(Vector3(-120, -10, -120), Vector3(240, 60, 240))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if mat is ShaderMaterial and mat.shader.code != MIST:
		_mats.append(mat)
	return many

func _beams(list: Array) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.05
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	var mat := _skin(CONE)
	mat.set_shader_parameter("gurultu", load("res://assets/gercek/harita/dokular/gurultu.png"))
	var many := _many(tube, list.size(), mat)
	for i in range(list.size()):
		var at: Vector3 = list[i][0]
		var dir: Vector3 = list[i][1]
		var length := minf(at.y / maxf(0.35, -dir.y), 13.0)
		var wide := minf(tan(deg_to_rad(float(list[i][2]) * 0.62)) * length * 0.62, 4.2)
		var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
		var basis := Basis(side * wide, -dir * length, side.cross(-dir) * wide)
		many.set_instance_transform(i, Transform3D(basis, at + dir * length * 0.5))
		var tone: Color = list[i][3]
		many.set_instance_custom_data(i, Color(tone.r, tone.g, tone.b, 0.2))

## Direkten dükkâna sarkan tel ve sıcak ampuller.
func _garland() -> void:
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_LINES)
	var spots := PackedVector3Array()
	for pair in STRINGS:
		var last := Vector3.ZERO
		for i in range(33):
			var k := i / 32.0
			var at: Vector3 = (pair[0] as Vector3).lerp(pair[1], k) - Vector3(0, 4.0 * k * (1.0 - k) * 0.95, 0)
			if i > 0:
				wire.add_vertex(last)
				wire.add_vertex(at)
			last = at
			if i % 2 == 1:
				spots.append(at - Vector3(0, 0.09, 0))
	var line := MeshInstance3D.new()
	line.mesh = wire.commit()
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.02, 0.02, 0.022)
	line.material_override = black
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.12
	ball.radial_segments = 8
	ball.rings = 4
	_bulbs = StandardMaterial3D.new()
	_bulbs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulbs.albedo_color = Color(1.0, 0.83, 0.5)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = ball
	many.instance_count = spots.size()
	for i in range(spots.size()):
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
		if i % 2 == 0:
			_rows.append([spots[i], 0.5, Color(1.0, 0.7, 0.34), 0.5])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _bulbs
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _mist(map_name: String, weather: String) -> void:
	var face := QuadMesh.new()
	face.size = Vector2(1, 1)
	face.center_offset = Vector3(0, 0.5, 0)
	var mat := _skin(MIST)
	mat.set_shader_parameter("kare", load("res://assets/gercek/efekt/duman.png"))
	mat.set_shader_parameter("guc", {"fog": 0.42, "rain": 0.26, "storm": 0.24}.get(weather, 0.2))
	var spots: Array = [Vector3(-16, 0, 25), Vector3(-4, 0, 30), Vector3(9, 0, 24), Vector3(22, 0, 30), Vector3(-14, 0, 2), Vector3(12, 0, -3), Vector3(0, 0, 6), Vector3(-2, 0, -17)] if map_name == "karakol" else [Vector3(-24, 0, 12), Vector3(-8, 0, 22), Vector3(10, 0, 26), Vector3(26, 0, 14), Vector3(-14, 0, -4), Vector3(14, 0, -6), Vector3(0, 0, 8), Vector3(0, 0, -22)]
	var many := _many(face, spots.size(), mat)
	for i in range(spots.size()):
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(13.0 + i % 3 * 3.0, 2.2 + i % 2 * 0.7, 1)), spots[i]))
		many.set_instance_custom_data(i, Color(fposmod(i * 0.377 + 0.08, 1.0), 0, 0, 0))

func power(on: bool) -> void:
	_goal = 1.0 if on else 0.0

func _process(delta: float) -> void:
	if not is_equal_approx(_level, _goal):
		_level = move_toward(_level, _goal, delta * 2.5)
		for mat in _mats:
			mat.set_shader_parameter("guc", _level)
		if _bulbs != null:
			_bulbs.albedo_color = Color(0.09, 0.08, 0.06).lerp(Color(1.0, 0.83, 0.5), _level)
	var camera := get_viewport().get_camera_3d()
	if camera == null or _rows.is_empty():
		return
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var space := get_world_3d().direct_space_state
	# Her karede birkaç lamba yoklanır; hepsi saniyede birkaç kez sıra alır.
	var budget := 5
	var skip: Array[RID] = []
	var player := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if player != null:
		skip.append(player.get_rid())
	for step in range(_rows.size()):
		var i := _next
		_next = (_next + 1) % _rows.size()
		var at: Vector3 = _rows[i][0]
		if (at - eye).dot(ahead) < 0.0:
			_seen[i] = 0.0
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, at.move_toward(eye, 0.45), 1, skip)
		_seen[i] = 1.0 if space == null or space.intersect_ray(ray).is_empty() else 0.0
		budget -= 1
		if budget <= 0:
			break
	for i in range(_rows.size()):
		var now := move_toward(_shown[i], _seen[i], delta * 5.0)
		if now != _shown[i]:
			_shown[i] = now
			var tone: Color = _rows[i][2]
			_halo.set_instance_custom_data(i, Color(tone.r, tone.g, tone.b, float(_rows[i][3]) * now))
