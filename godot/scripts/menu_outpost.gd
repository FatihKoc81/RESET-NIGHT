extends Node3D
## Ana menünün gerçek 3B arka planı: gece, dolunay, sis; beton duvarlı askerî karakol, kapı,
## gözetleme kulesi ve dönen projektörler, dalgalanan kırmızı TAARRUZ ve mavi SAVUNMA bayrakları,
## şerit bariyerler, askerî kamyonlar, devriye gezen askerler ve hafif kamera salınımı.
## Mobil için: tek yönlü ay ışığı + az sayıda yerel ışık, gölgeler kapalı.

const HUMAN_MODEL := preload("res://scripts/human_model.gd")
const TRUCK := "res://assets/vehicles/k-car-truck.glb"

var _camera: Camera3D
var _t := 0.0
var _searchlights: Array = []
var _patrols: Array = []
var _flags: Array = []
var _blink: Array = []

func _ready() -> void:
	_environment()
	_ground()
	_walls_and_gate()
	_tower(Vector3(4.5, 0, -12.5))
	_tower(Vector3(-15.0, 0, -13.5))
	_flag(Vector3(-2.6, 7.0, -9.2), Color("#a3171c"), 0)
	_flag(Vector3(2.4, 7.0, -9.2), Color("#173a9a"), 1)
	_barriers()
	_truck(Vector3(5.6, 0, -6.4), -0.45)
	_truck(Vector3(11.5, 0, -8.5), -0.25)
	_flood(Vector3(-6.0, 6.5, -8.9), Vector3(-45, 25, 0))
	_flood(Vector3(6.0, 6.5, -8.9), Vector3(-45, -25, 0))
	_flood(Vector3(-11.0, 6.5, -8.9), Vector3(-45, 15, 0))
	_pool(Vector3(-5.5, 0.02, -6.5), Color(1.0, 0.8, 0.5), 5.0)
	_pool(Vector3(5.5, 0.02, -6.5), Color(1.0, 0.8, 0.5), 5.0)
	_pool(Vector3(0.0, 0.02, -7.5), Color(1.0, 0.75, 0.45), 3.5)
	_pool(Vector3(3.6, 0.02, -2.5), Color(1.0, 0.9, 0.7), 6.0)
	_pool(Vector3(-2.0, 0.02, -8.6), Color(0.9, 0.12, 0.1), 3.0)
	_pool(Vector3(2.2, 0.02, -8.6), Color(0.15, 0.25, 0.9), 3.0)
	_guard(Vector3(-1.2, 0, -7.6), 0.0)
	_guard(Vector3(1.4, 0, -7.4), 0.2)
	_guard(Vector3(-3.0, 0, -3.2), 0.5)
	_patrol(Vector3(-9, 0, -6.5), Vector3(-3.5, 0, -6.5), 0.0)
	_patrol(Vector3(3.5, 0, -6.2), Vector3(7.5, 0, -4.5), 1.7)
	_camera = Camera3D.new()
	_camera.fov = 56.0
	_camera.far = 400.0
	add_child(_camera)
	_camera.make_current()

func _process(delta: float) -> void:
	_t += delta
	# Hafif sinematik salınım.
	_camera.position = Vector3(1.6 + sin(_t * 0.11) * 0.6, 1.6 + sin(_t * 0.17) * 0.08, 5.5 + cos(_t * 0.09) * 0.4)
	_camera.look_at(Vector3(1.9 + sin(_t * 0.07) * 0.3, 4.6, -10.0), Vector3.UP)
	for s in _searchlights:
		var pivot: Node3D = s["pivot"]
		pivot.rotation.y = float(s["base"]) + sin(_t * 0.35 + float(s["phase"])) * 0.9
	for p in _patrols:
		_walk(p, delta)
	for f in _flags:
		(f as ShaderMaterial).set_shader_parameter("time", _t)
	for b in _blink:
		(b as OmniLight3D).light_energy = 1.6 if fmod(_t, 1.4) < 0.15 else 0.0

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.015, 0.025, 0.06)
	sm.sky_horizon_color = Color(0.09, 0.11, 0.18)
	sm.ground_bottom_color = Color(0.0, 0.0, 0.0)
	sm.ground_horizon_color = Color(0.05, 0.06, 0.09)
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.36, 0.52)
	e.ambient_light_energy = 0.85
	e.fog_enabled = true
	e.fog_light_color = Color(0.08, 0.1, 0.15)
	e.fog_density = 0.028
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.3
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.9
	env.environment = e
	add_child(env)
	var moon_light := DirectionalLight3D.new()
	moon_light.rotation_degrees = Vector3(-30, 35, 0)
	moon_light.light_color = Color(0.6, 0.7, 1.0)
	moon_light.light_energy = 0.55
	add_child(moon_light)
	var moon := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 6.0
	sphere.height = 12.0
	sphere.radial_segments = 24
	sphere.rings = 12
	moon.mesh = sphere
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.88, 0.92, 1.0)
	mm.disable_fog = true
	moon.mesh.material = mm
	moon.position = Vector3(-22, 58, -110)
	add_child(moon)

func _mat(color: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _concrete() -> Material:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 wpos;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(wpos.x + wpos.z, wpos.y);
	vec2 cell = vec2(2.0, 1.5);
	vec2 g = fract(p / cell);
	float seam = step(g.x, 0.012) + step(g.y, 0.015);
	vec2 id = floor(p / cell);
	float tone = 0.48 + h(id) * 0.1 + (n(p * 3.0) - 0.5) * 0.08 + (n(p * 0.6) - 0.5) * 0.12;
	float grime = smoothstep(2.2, 0.0, wpos.y) * 0.18 + smoothstep(0.7, 0.0, g.y) * 0.04 * n(p * vec2(6.0, 1.0));
	vec3 col = vec3(tone) * vec3(0.98, 0.98, 1.0) - grime;
	col *= 1.0 - clamp(seam, 0.0, 1.0) * 0.45;
	ALBEDO = col;
	ROUGHNESS = 0.92;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)
	return mi

## Islak zemin: koyu ve parlak, ışıkları yansıtır.
func _ground() -> void:
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	g.mesh = plane
	var m := _mat(Color(0.06, 0.065, 0.075), 0.18, 0.25)
	g.material_override = m
	add_child(g)

func _walls_and_gate() -> void:
	var concrete := _concrete()
	# Kapının iki yanında yüksek beton duvar ve üstünde kırmızı uyarı lambaları.
	for side in [-1.0, 1.0]:
		for k in range(4):
			var x: float = side * (4.2 + k * 4.0)
			_box(Vector3(4.0, 6.0, 1.2), Vector3(x, 3.0, -10.0), concrete)
			_box(Vector3(4.1, 0.35, 1.4), Vector3(x, 6.15, -10.0), _mat(Color(0.3, 0.3, 0.3), 0.8))
	var lamp_mat := _mat(Color(1, 0.1, 0.08), 0.5)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1, 0.12, 0.1)
	lamp_mat.emission_energy_multiplier = 6.0
	for i in range(14):
		var x := -15.0 + i * 2.3
		if absf(x) < 2.4:
			continue
		_box(Vector3(0.16, 0.16, 0.16), Vector3(x, 6.4, -9.35), lamp_mat)
	# Kapı: iki direk, üst kiriş ve parmaklıklar.
	var steel := _mat(Color(0.16, 0.17, 0.18), 0.45, 0.7)
	_box(Vector3(0.8, 7.0, 1.3), Vector3(-2.2, 3.5, -10.0), concrete)
	_box(Vector3(0.8, 7.0, 1.3), Vector3(2.2, 3.5, -10.0), concrete)
	_box(Vector3(5.2, 0.9, 1.3), Vector3(0, 6.6, -10.0), concrete)
	for i in range(11):
		_box(Vector3(0.07, 5.4, 0.07), Vector3(-1.75 + i * 0.35, 2.7, -10.2), steel)
	for y in [0.6, 2.7, 4.8]:
		_box(Vector3(3.6, 0.12, 0.1), Vector3(0, y, -10.2), steel)
	# Duvarların ardında arka plan binaları.
	var dark := _mat(Color(0.09, 0.1, 0.12), 0.9)
	_box(Vector3(14, 12, 8), Vector3(-14, 6, -26), dark)
	_box(Vector3(10, 16, 8), Vector3(12, 8, -30), dark)
	_box(Vector3(22, 9, 6), Vector3(0, 4.5, -36), dark)

## Gözetleme kulesi: dört ayak, kabin, korkuluk, dönen projektör.
func _tower(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var steel := _mat(Color(0.14, 0.15, 0.16), 0.5, 0.6)
	for dx in [-1.3, 1.3]:
		for dz in [-1.3, 1.3]:
			_box(Vector3(0.22, 9.0, 0.22), Vector3(dx, 4.5, dz), steel, root)
	_box(Vector3(3.4, 0.25, 3.4), Vector3(0, 9.0, 0), steel, root)
	_box(Vector3(3.2, 2.0, 3.2), Vector3(0, 10.1, 0), _mat(Color(0.12, 0.12, 0.13), 0.7), root)
	_box(Vector3(3.8, 0.2, 3.8), Vector3(0, 11.2, 0), steel, root)
	var glass := _mat(Color(1.0, 0.82, 0.55), 0.3)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.7, 0.4)
	glass.emission_energy_multiplier = 1.4
	_box(Vector3(3.25, 0.6, 3.25), Vector3(0, 10.4, 0), glass, root)
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 11.6, 1.2)
	root.add_child(pivot)
	var spot := SpotLight3D.new()
	spot.light_color = Color(0.92, 0.95, 1.0)
	spot.light_energy = 9.0
	spot.spot_range = 45.0
	spot.spot_angle = 11.0
	spot.rotation_degrees = Vector3(-28, 0, 0)
	pivot.add_child(spot)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 4.6
	cm.height = 30.0
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(0.55, 0.65, 0.85, 0.07)
	cone.material_override = beam
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cone_pivot := Node3D.new()
	cone_pivot.rotation_degrees = Vector3(62, 0, 0)
	cone_pivot.add_child(cone)
	cone.position = Vector3(0, -15.0, 0)
	pivot.add_child(cone_pivot)
	_searchlights.append({"pivot": pivot, "base": PI if pos.x > 0 else 0.4, "phase": pos.x})
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1, 0.12, 0.1)
	beacon.omni_range = 4.0
	beacon.position = Vector3(0, 11.5, 0)
	root.add_child(beacon)
	_blink.append(beacon)

## Rüzgârda dalgalanan bayrak (köşe gölgelendiricisi) ve basit beyaz amblem.
func _flag(pos: Vector3, color: Color, emblem: int) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.9, 3.4)
	plane.subdivide_width = 10
	plane.subdivide_depth = 16
	plane.orientation = PlaneMesh.FACE_Z
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color;
uniform float time = 0.0;
uniform int emblem = 0;
void vertex() {
	float hang = (1.7 - VERTEX.y) / 3.4;
	VERTEX.z += sin(time * 2.4 + VERTEX.y * 2.2 + VERTEX.x * 1.3) * 0.12 * hang;
	VERTEX.x += sin(time * 1.7 + VERTEX.y * 1.5) * 0.04 * hang;
}
void fragment() {
	vec2 p = UV * vec2(1.9, 3.4) - vec2(0.95, 1.5);
	float mark = 0.0;
	if (emblem == 0) {
		// Kartal: iki kanat ve gövde.
		float wings = step(abs(p.y + abs(p.x) * 0.55 - 0.05), 0.09) * step(abs(p.x), 0.62);
		float body = step(abs(p.x), 0.1) * step(abs(p.y + 0.05), 0.42);
		float head = step(length(p - vec2(0.0, -0.48)), 0.12);
		mark = max(max(wings, body), head);
	} else {
		// Kalkan ve dikey çizgi.
		float shield = step(abs(p.x), 0.45 - max(0.0, p.y) * 0.55) * step(-0.5, p.y) * step(p.y, 0.6);
		float inner = step(abs(p.x), 0.36 - max(0.0, p.y) * 0.5) * step(-0.42, p.y) * step(p.y, 0.5);
		float bar = step(abs(p.x), 0.05) * step(-0.38, p.y) * step(p.y, 0.45);
		mark = max(shield - inner, bar);
	}
	float edge = step(0.02, UV.x) * step(UV.x, 0.98);
	vec3 col = mix(base_color, vec3(0.92), mark);
	ALBEDO = col * edge + vec3(0.6, 0.5, 0.2) * (1.0 - edge);
	ROUGHNESS = 0.85;
	EMISSION = col * 0.08;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("emblem", emblem)
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_flags.append(mat)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 7.0
	lamp.spot_range = 8.0
	lamp.spot_angle = 30.0
	lamp.position = pos + Vector3(0, 2.6, 1.2)
	lamp.rotation_degrees = Vector3(-60, 0, 0)
	add_child(lamp)

func _barriers() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = step(0.5, fract((wpos.x + wpos.y) * 0.9));
	ALBEDO = mix(vec3(0.75, 0.08, 0.07), vec3(0.85), s);
	ROUGHNESS = 0.6;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for x in [-6.5, -3.6, 4.2, 7.0]:
		var b := _box(Vector3(2.4, 0.9, 0.55), Vector3(x, 0.45, -4.8), mat)
		b.rotation.y = randf_range(-0.12, 0.12)

func _truck(pos: Vector3, yaw: float) -> void:
	var packed := load(TRUCK) as PackedScene
	if packed == null:
		return
	var truck := packed.instantiate() as Node3D
	truck.position = pos
	truck.rotation.y = yaw
	truck.scale = Vector3.ONE * 1.6
	add_child(truck)
	var olive := _mat(Color(0.36, 0.38, 0.27), 0.7, 0.1)
	for node in truck.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = olive
	var head := SpotLight3D.new()
	head.light_color = Color(1.0, 0.92, 0.75)
	head.light_energy = 3.0
	head.spot_range = 14.0
	head.spot_angle = 30.0
	truck.add_child(head)
	head.position = Vector3(-1.2, 0.7, 0)
	head.rotation_degrees = Vector3(-8, 90, 0)
	var bulb := _mat(Color(1, 0.95, 0.8), 0.3)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.9, 0.7)
	bulb.emission_energy_multiplier = 6.0
	for z in [-0.55, 0.55]:
		var b := _box(Vector3(0.08, 0.16, 0.22), Vector3(-1.32, 0.62, z), bulb, truck)
		b.scale = Vector3.ONE / 1.6

func _flood(pos: Vector3, rot: Vector3) -> void:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation_degrees = rot
	light.light_color = Color(1.0, 0.88, 0.7)
	light.light_energy = 9.0
	light.spot_range = 20.0
	light.spot_angle = 40.0
	add_child(light)
	var housing := _mat(Color(1, 0.95, 0.85), 0.4)
	housing.emission_enabled = true
	housing.emission = Color(1, 0.92, 0.8)
	housing.emission_energy_multiplier = 4.0
	_box(Vector3(0.5, 0.35, 0.25), pos, housing)

func _soldier(pos: Vector3, yaw: float) -> Node3D:
	var s := Node3D.new()
	s.set_script(HUMAN_MODEL)
	s.set("model", "swat")
	s.set("weapon", "shotgun")
	s.position = pos
	s.rotation.y = yaw
	add_child(s)
	return s

func _guard(pos: Vector3, yaw: float) -> void:
	_soldier(pos, yaw)

## Devriye: iki nokta arasında yürür, uçta durup geri döner.
func _patrol(a: Vector3, b: Vector3, offset: float) -> void:
	var s := _soldier(a, 0.0)
	_patrols.append({"node": s, "a": a, "b": b, "to_b": true, "wait": offset})

func _walk(p: Dictionary, delta: float) -> void:
	var node: Node3D = p["node"]
	if float(p["wait"]) > 0.0:
		p["wait"] = float(p["wait"]) - delta
		if node.has_method("locomotion"):
			node.locomotion(0.0)
		return
	var target: Vector3 = p["b"] if bool(p["to_b"]) else p["a"]
	var to := target - node.position
	if to.length() < 0.1:
		p["to_b"] = not bool(p["to_b"])
		p["wait"] = 2.5
		return
	var dir := to.normalized()
	node.position += dir * 1.3 * delta
	node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir.x, -dir.z), delta * 4.0)
	if node.has_method("locomotion"):
		node.locomotion(1.3)

## Islak zeminde ışık yansıması: yumuşak, toplanır renk lekesi (gerçek yansıma yerine ucuz taklit).
func _pool(pos: Vector3, color: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size * 1.6)
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec3 tint : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = 1.0 - clamp(length(p * vec2(1.0, 0.8)), 0.0, 1.0);
	float streak = (1.0 - clamp(abs(p.x) * 2.5, 0.0, 1.0)) * 0.6;
	ALBEDO = tint * (d * d * 0.45 + streak * d * 0.35);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", color)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
