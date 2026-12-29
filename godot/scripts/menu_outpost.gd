extends Node3D
## Ana menünün 3B arka planı: oyundaki karakolun kendisi, gece, kapının önünden. Görüntü oyunla
## aynı pişmiş haritadan gelir (gercek_harita.gd); üstüne arama ışıkları, polis aracı, yanan varil,
## bayraklar, nöbetçiler ve hafif kamera salınımı eklenir.

signal presentation_ready

const HUMAN_MODEL := preload("res://scripts/human_model.gd")
const GERCEK := preload("res://scripts/gercek_harita.gd")
const EFEKT := preload("res://scripts/efekt.gd")

var _camera: Camera3D
var _t := 0.0
var _searchlights: Array = []
var _patrols: Array = []
var _flags: Array = []
var _police: Array[OmniLight3D] = []
var _fire: OmniLight3D

func _ready() -> void:
	set_process(false)
	var staged:=OS.has_feature("android")
	_environment()
	if staged: await get_tree().process_frame
	var map := GERCEK.new()
	add_child(map)
	if staged:
		await map.build_staged("karakol",0.75,false)
	else:
		map.build("karakol", 0.75, false)
	if map.hacim != null:
		map.hacim.kul(80)
	map.lamps(self, 16)
	if staged: await get_tree().process_frame
	var glow := preload("res://scripts/parilti.gd").new()
	add_child(glow)
	glow.build("karakol", "clear", 10.0)
	if staged: await get_tree().process_frame
	_searchlight(Vector3(-19.5, 8.7, 9.5), 0.0)
	_searchlight(Vector3(19.5, 8.7, 9.5), 2.2)
	_flag(Vector3(-9.0, 4.0, 12.46), Color("#a3171c"), 0)
	_flag(Vector3(6.9, 4.0, 12.46), Color("#173a9a"), 1)
	if staged: await get_tree().process_frame
	_car("polis", Vector3(-7.6, -0.03, 18.6), 28.0, true)
	_car("devriye", Vector3(8.6, -0.03, 18.2), 208.0, false)
	if staged: await get_tree().process_frame
	_barrel(Vector3(5.2, 0, 20.6))
	_soldier(Vector3(-2.2, 0, 17.6), PI - 0.25)
	if staged: await get_tree().process_frame
	_soldier(Vector3(3.0, 0, 16.6), PI + 0.3)
	if staged: await get_tree().process_frame
	_soldier(Vector3(-4.4, 0, 14.4), PI)
	if staged: await get_tree().process_frame
	_patrol(Vector3(-1.5, 0, 9.0), Vector3(2.4, 0, 13.6), 0.0)
	if staged: await get_tree().process_frame
	_patrol(Vector3(11.5, 0, 15.8), Vector3(5.8, 0, 16.0), 1.7)
	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.far = 300.0
	add_child(_camera)
	_camera.make_current()
	set_process(true)
	presentation_ready.emit()
	if staged: print("RN_MENU_WORLD_READY staged=1")

func _process(delta: float) -> void:
	_t += delta
	# Hafif sinematik salınım.
	_camera.position = Vector3(1.0 + sin(_t * 0.11) * 0.7, 1.75 + sin(_t * 0.17) * 0.08, 27.2 + cos(_t * 0.09) * 0.5)
	_camera.look_at(Vector3(0.4 + sin(_t * 0.07) * 0.3, 3.9, 12.0), Vector3.UP)
	for s in _searchlights:
		(s["pivot"] as Node3D).rotation.y = PI + sin(_t * 0.32 + float(s["phase"])) * 0.9
	for p in _patrols:
		_walk(p, delta)
	for f in _flags:
		(f as ShaderMaterial).set_shader_parameter("time", _t)
	for i in range(_police.size()):
		_police[i].light_energy = 1.6 * maxf(0.06, sin(minf(fmod(_t * 1.6 + float(i) * 0.5, 1.0) * 2.0, 1.0) * PI))
	_fire.light_energy = 2.4 + sin(_t * 13.0) * 0.45 + sin(_t * 7.3) * 0.35

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = load("res://assets/gercek/harita/gok_gece.jpg")
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.33, 0.34, 0.39)
	e.ambient_light_energy = 1.5
	e.fog_enabled = true
	e.fog_light_color = Color(0.085, 0.082, 0.105)
	e.fog_light_energy = 0.7
	e.fog_density = 0.0095
	e.fog_sky_affect = 0.25
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.7
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_color_correction = preload("res://scripts/renk_tablosu.gd").al()
	env.environment = e
	add_child(env)
	if GERCEK.HACIM.var_mi("karakol"):
		# Ay ve lambalar ışık hacminde pişmiştir (isik_hacmi.gd).
		e.ambient_light_color = Color(0.46, 0.50, 0.62)
		e.fog_light_color = Color(0.20, 0.21, 0.26)
		e.fog_density = 0.013
		return
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, -28, 0)
	moon.light_color = Color(0.5, 0.6, 0.86)
	moon.light_energy = 0.22
	add_child(moon)

func _searchlight(pos: Vector3, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	pivot.add_child((load("res://assets/gercek/parcalar/projektor.glb") as PackedScene).instantiate())
	var spot := SpotLight3D.new()
	spot.light_color = Color(0.92, 0.95, 1.0)
	spot.light_energy = 14.0
	spot.spot_range = 40.0
	spot.spot_angle = 11.0
	spot.rotation_degrees = Vector3(-24, 0, 0)
	pivot.add_child(spot)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 4.6
	cm.height = 26.0
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.material_override = GERCEK.beam_material()
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.rotation_degrees = Vector3(66, 0, 0)
	holder.add_child(cone)
	cone.position = Vector3(0, -13.0, 0)
	pivot.add_child(holder)
	_searchlights.append({"pivot": pivot, "phase": phase})

func _car(model: String, pos: Vector3, yaw_deg: float, lights: bool) -> void:
	var car := (load("res://assets/gercek/araclar/%s.glb" % model) as PackedScene).instantiate() as Node3D
	car.position = pos
	car.rotation_degrees.y = yaw_deg
	add_child(car)
	if lights:
		for row in [[0.4, Color(0.2, 0.35, 1.0)], [-0.4, Color(1.0, 0.1, 0.1)]]:
			var lamp := OmniLight3D.new()
			lamp.light_color = row[1]
			lamp.omni_range = 11.0
			lamp.position = Vector3(-0.15, 1.8, row[0])
			car.add_child(lamp)
			_police.append(lamp)
	else:
		var head := SpotLight3D.new()
		head.light_color = Color(1.0, 0.92, 0.75)
		head.light_energy = 3.0
		head.spot_range = 14.0
		head.spot_angle = 30.0
		head.position = Vector3(2.56, 0.93, 0)
		head.rotation_degrees = Vector3(-9, -90, 0)
		car.add_child(head)

func _barrel(pos: Vector3) -> void:
	var barrel := (load("res://assets/gercek/parcalar/varil.glb") as PackedScene).instantiate() as Node3D
	barrel.position = pos
	add_child(barrel)
	var flame := EFEKT.flame(0.6)
	flame.position = pos + Vector3(0, 0.95, 0)
	add_child(flame)
	_fire = OmniLight3D.new()
	_fire.light_color = Color(1.0, 0.45, 0.14)
	_fire.omni_range = 9.0
	_fire.position = pos + Vector3(0, 1.5, 0)
	add_child(_fire)

## Duvardan asılı kumaş sancak ve amblemi.
func _flag(pos: Vector3, color: Color, emblem: int) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.9, 3.4)
	plane.subdivide_width = 22
	plane.subdivide_depth = 18
	plane.orientation = PlaneMesh.FACE_Z
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform float time = 0.0;
uniform int emblem = 0;
varying float kat;
// Yukarıdan asılı kumaş: dikey kıvrımlar aşağı doğru açılır, rüzgâr ucu savurur.
void vertex() {
	float hang = clamp((1.7 - VERTEX.y) / 3.4, 0.0, 1.0);
	kat = sin(VERTEX.x * 6.2 + VERTEX.y * 0.55 + time * 0.9) * 0.6 + sin(VERTEX.x * 11.0 - VERTEX.y * 0.9 + time * 1.4) * 0.4;
	VERTEX.z += (kat * 0.5 + 0.5) * mix(0.03, 0.17, hang) + (sin(time * 1.5 + VERTEX.y * 1.4) * 0.5 + 0.5) * 0.35 * hang * hang;
	VERTEX.x += sin(time * 1.1 + VERTEX.y * 1.3) * 0.05 * hang;
	VERTEX.y += 0.05 * hang * (1.0 - cos(VERTEX.x * 3.0));
}
float cizgi(float d, float w) { float f = fwidth(d) + 0.004; return 1.0 - smoothstep(w - f, w + f, d); }
void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	vec2 p = UV * vec2(1.9, 3.4) - vec2(0.95, 1.55);
	float mark = 0.0;
	if (emblem == 0) {
		// Kanatlı kılıç
		float kilic = cizgi(abs(p.x), 0.035 + 0.02 * step(p.y, -0.3)) * cizgi(abs(p.y), 0.62);
		float kabza = cizgi(abs(p.y + 0.34), 0.035) * cizgi(abs(p.x), 0.17);
		float ax = abs(p.x);
		float kanat = 0.0;
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			kanat = max(kanat, cizgi(abs(p.y + 0.16 - k * 0.15 + ax * (0.62 - k * 0.05)), 0.045) * cizgi(abs(ax - 0.33 + k * 0.045), 0.24 - k * 0.045));
		}
		mark = max(max(kilic, kabza), kanat);
	} else {
		float g = 0.46 - max(0.0, p.y + 0.05) * max(0.0, p.y + 0.05) * 0.95;
		float dis = cizgi(abs(p.x), g) * cizgi(abs(p.y - 0.05), 0.62);
		float ic = cizgi(abs(p.x), g - 0.075) * cizgi(abs(p.y - 0.05), 0.535);
		mark = max(dis - ic, ic * max(cizgi(abs(p.x), 0.05) * cizgi(abs(p.y), 0.38), cizgi(abs(p.y + 0.12), 0.05) * cizgi(abs(p.x), 0.22)));
	}
	float kir = texture(gurultu, UV * vec2(0.5, 0.9)).r;
	float kumas = 0.94 + 0.06 * sin(UV.x * 900.0) * sin(UV.y * 1600.0) * smoothstep(8.0, 2.0, length(VERTEX));
	vec3 col = mix(base_color, vec3(0.80, 0.78, 0.74), mark) * kumas * mix(0.62, 1.05, kir) * mix(0.72, 1.0, kat * 0.5 + 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	BACKLIGHT = col * 0.25;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("emblem", emblem)
	mat.set_shader_parameter("gurultu", load("res://assets/gercek/harita/dokular/gurultu.png"))
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_flags.append(mat)

func _soldier(pos: Vector3, yaw: float) -> Node3D:
	var s := Node3D.new()
	s.set_script(HUMAN_MODEL)
	s.set("model", "swat")
	s.set("weapon", "shotgun")
	s.position = pos
	s.rotation.y = yaw
	add_child(s)
	return s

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
