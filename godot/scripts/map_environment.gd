extends Node3D
## RESET NIGHT — Bölüm 1 haritası "Kestane Sokağı": gerçek dokulu şehir binaları (Quaternius
## Downtown City MegaKit, CC0), 4 şeritli cadde, kaldırım meydanı, polis kontrol noktası,
## yanan araçlar ve Arınma gecesi aydınlatması. Oynanış koordinatları (sandıklar, tahliye
## noktası, sınırlar) game_director.gd ve doğrulama betiğiyle aynıdır.

const SHIP := preload("res://scripts/ship_map.gd")
var is_ship := false
var ship_map: RefCounted
const HARBOR := preload("res://scripts/harbor.gd")
const YEARS := preload("res://scripts/purge_years.gd")
const WEATHER := preload("res://scripts/night_weather.gd")
const EFEKT := preload("res://scripts/efekt.gd")
const GERCEK := preload("res://scripts/gercek_harita.gd")
var plan := {}
## Sabit görüntü (şekil + ışık haritası). Açıkken aşağıdaki kurucular yalnız çarpışma kutularını koyar.
var gercek: Node3D
var _glow_layer: Node3D
var _gizli := false
var is_harbor := false
const LOOT_SCENE := preload("res://scenes/interactables/LootContainer3D.tscn")
const DIRECTOR_SCRIPT := preload("res://scripts/game_director.gd")
const ALLY_SCRIPT := preload("res://scripts/ally.gd")
const GROUND_Y := -0.05
const LAMP_SCALE := 5.6
const CAR_MODELS := ["sedan", "station", "sedan_bordo", "hatchback", "minivan"]

var concrete: StandardMaterial3D
var brick: StandardMaterial3D
var metal: StandardMaterial3D
var car_paint: StandardMaterial3D
var car_colors: Array[StandardMaterial3D] = []
var glass: StandardMaterial3D
var rubber: StandardMaterial3D
var warm_glow: StandardMaterial3D
var head_glow: StandardMaterial3D
var tail_glow: StandardMaterial3D
var lamp_glow: StandardMaterial3D
var neon_red: StandardMaterial3D
var police_blue: StandardMaterial3D
var police_red: StandardMaterial3D
var dumpster_green: StandardMaterial3D
var trash_black: StandardMaterial3D
var tape_yellow: StandardMaterial3D
var wood: StandardMaterial3D
var _police_lights: Array[OmniLight3D] = []
var _fire_lights: Array[OmniLight3D] = []
var _time := 0.0

func _ready() -> void:
	add_to_group("karakol_map")
	_make_materials()
	plan = YEARS.plan(NetworkManager.chapter)
	is_harbor = bool(plan.harbor)
	is_ship = bool(plan.get("ship",false))
	if is_ship:
		ship_map = SHIP.new()
		ship_map.build(self)
	elif is_harbor:
		HARBOR.new().build(self)
	else:
		gercek = GERCEK.new()
		add_child(gercek)
		gercek.build("karakol", _wetness(), str(plan.weather) in ["rain", "storm"])
		_power_lights.append_array(gercek.lamps(_props()))
		_gizli = true
		_build_ground()
		_build_karakol()
		_build_boundary()
		_ek_engeller("karakol")
		_gizli = false
		_build_loot_containers()
	_build_tasks()
	_apply_mobile_visibility_ranges()
	call_deferred("_place_player")
	var weather := WEATHER.new()
	weather.name = "NightWeather"
	weather.kind = str(plan.weather)
	weather.dark = bool(plan.blackout)
	add_child(weather)
	_isik_ortami()
	_quality_atmosphere()
	if not is_ship:
		_glow_layer = preload("res://scripts/parilti.gd").new()
		add_child(_glow_layer)
		_glow_layer.build("liman" if is_harbor else "karakol", str(plan.weather))
	if plan.blackout:
		set_power(false)
	_start_director()

## Işık hacmi olan haritada ay haritaya pişmiştir; ortam ışığı ve motor sisi yalnız ışıksız küçük parçalar içindir.
func _isik_ortami() -> void:
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.adjustment_enabled = true
	env.adjustment_color_correction = preload("res://scripts/renk_tablosu.gd").al()
	if not is_instance_valid(gercek) or gercek.hacim == null:
		return
	gercek.hacim.hava(str(plan.weather))
	if not str(plan.weather) in ["rain", "storm"]:
		gercek.hacim.kul()
	($Moonlight as DirectionalLight3D).visible = false
	env.ambient_light_color = Color(0.46, 0.50, 0.62)
	env.fog_light_color = Color(0.20, 0.21, 0.26)
	env.fog_density = 0.013 * (2.6 if str(plan.weather) == "fog" else 1.0)
	env.fog_height_density = 0.0
	gercek.hacim.giydir_hepsi.call_deferred(get_tree().root)

## Haritayla birlikte üretilen ek çarpışma kutuları (tools/harita: engel()).
func _ek_engeller(ad: String) -> void:
	var yol := "res://assets/gercek/harita/%s_engel.json" % ad
	if not FileAccess.file_exists(yol):
		return
	for k in JSON.parse_string(FileAccess.get_file_as_string(yol)):
		var body := StaticBody3D.new()
		body.position = Vector3(k[0], k[1], k[2])
		body.rotation.y = deg_to_rad(float(k[6]))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(k[3], k[4], k[5])
		shape.shape = box
		body.add_child(shape)
		_props().add_child(body)

## Kurulabilir ve hareketli gerçek modeller (assets/gercek/parcalar).
static func piece(id: String) -> Node3D:
	return (load("res://assets/gercek/parcalar/%s.glb" % id) as PackedScene).instantiate() as Node3D

func _wetness() -> float:
	return {"rain": 0.8, "storm": 1.0, "fog": 0.55}.get(str(plan.weather), 0.38)

func _process(delta: float) -> void:
	_time += delta
	# Polis tepe lambaları ve yangın titremesi.
	for i in range(_police_lights.size()):
		var light := _police_lights[i]
		if is_instance_valid(light):
			var phase := fmod(_time * 2.6 + float(i) * 0.5, 1.0)
			light.light_energy = 1.7 * maxf(0.06, sin(minf(phase * 2.0, 1.0) * PI))
	_alarm_k = move_toward(_alarm_k, 1.0 if _alarm else 0.0, delta * 0.8)
	for s in _searchlights:
		var pivot: Node3D = s["pivot"]
		s["sweep"] = float(s["sweep"]) + delta * lerpf(0.32, 0.75, _alarm_k)
		pivot.rotation.y = float(s["base"]) + sin(float(s["sweep"]) + float(s["phase"])) * 1.1
		var spot: SpotLight3D = s["spot"]
		spot.light_color = Color(0.9, 0.94, 1.0).lerp(Color(1.0, 0.22, 0.16), _alarm_k)
		var beam: ShaderMaterial = s["beam"]
		beam.set_shader_parameter("renk", Vector3(0.55, 0.65, 0.85).lerp(Vector3(1.0, 0.25, 0.18), _alarm_k))
	# Ateşin ışığı hacimde pişmiştir; canlı lamba o zaman yalnız titremeyi verir.
	var ates := 0.75 if is_instance_valid(gercek) and gercek.hacim != null else 2.2
	for i in range(_fire_lights.size()):
		var fire := _fire_lights[i]
		if is_instance_valid(fire):
			fire.light_energy = ates + sin(_time * 13.0 + float(i) * 2.1) * 0.45 + sin(_time * 7.3 + float(i)) * 0.35

# ------------------------------------------------------------------ malzemeler

func _make_materials() -> void:
	concrete = _mat(Color(0.2, 0.2, 0.195), 0.9)
	brick = _mat(Color(0.36, 0.17, 0.13), 0.95)
	metal = _mat(Color(0.16, 0.17, 0.18), 0.55, 0.6)
	car_paint = _mat(Color(0.12, 0.16, 0.17), 0.45, 0.4)
	for c in [Color("#7d1b1b"), Color("#1f3550"), Color("#c9c5bc"), Color("#2c2f33"), Color("#5c6b3a")]:
		car_colors.append(_mat(c, 0.32, 0.45))
	glass = _mat(Color(0.05, 0.07, 0.09), 0.08, 0.3)
	rubber = _mat(Color(0.04, 0.04, 0.045), 0.95)
	warm_glow = _glow(Color(1.0, 0.42, 0.08), 3.0)
	head_glow = _glow(Color(1.0, 0.95, 0.82), 2.6)
	tail_glow = _glow(Color(0.9, 0.05, 0.05), 2.0)
	lamp_glow = _lit(_glow(Color(1.0, 0.78, 0.5), 3.4))
	neon_red = _glow(Color(1.0, 0.1, 0.22), 2.2)
	police_blue = _glow(Color(0.15, 0.35, 1.0), 3.0)
	police_red = _glow(Color(1.0, 0.08, 0.08), 3.0)
	dumpster_green = _mat(Color(0.08, 0.2, 0.13), 0.6, 0.3)
	trash_black = _mat(Color(0.03, 0.03, 0.035), 0.35)
	tape_yellow = _glow(Color(1.0, 0.82, 0.05), 0.6)
	wood = _mat(Color(0.34, 0.24, 0.15), 0.9)

func _mat(color: Color, rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metallic
	return material

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := _mat(color, 0.4)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

func _noise_texture(frequency: float, as_normal: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	if as_normal:
		texture.as_normal_map = true
		texture.bump_strength = 7.0
	else:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.55, 0.55))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		texture.color_ramp = ramp
	return texture

func _texture_material(material: StandardMaterial3D, tiling: float, frequency: float) -> void:
	material.albedo_texture = _noise_texture(frequency, false)
	material.normal_enabled = true
	material.normal_texture = _noise_texture(frequency * 2.5, true)
	material.normal_scale = 0.9
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(tiling, tiling, tiling)

# ------------------------------------------------------------------ zemin

func _props() -> Node3D:
	return $NavigationRegion3D/EnvironmentProps3D

func _build_ground() -> void:
	var tiles := $NavigationRegion3D/GroundTiles/GridMap3D
	# Tek çarpışma zemini (görünmez); görüntüyü dokulu parçalar verir.
	var floor_body := StaticBody3D.new()
	floor_body.name = "GroundCollision"
	floor_body.position = Vector3(0, GROUND_Y - 0.4, 0)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(72, 0.8, 72)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	tiles.add_child(floor_body)

# ------------------------------------------------------------------ binalar

# ------------------------------------------------------------------ sokak eşyası

func _car(pos: Vector3, angle: float, color_index: int, burning: bool) -> void:
	var kind: String = ("yanik_minivan" if color_index % 2 == 1 else "yanik") if burning else CAR_MODELS[color_index % CAR_MODELS.size()]
	var root := _vehicle(_props(), kind, pos, angle, burning)
	if burning:
		var fire := Node3D.new()
		fire.position = Vector3(1.3, 1.0, 0)
		root.add_child(fire)
		fire.add_child(_flame_emitter(1.4))
		fire.add_child(_smoke_emitter())
		var light := OmniLight3D.new()
		light.position = Vector3(0, 0.6, 0)
		light.light_color = Color(1.0, 0.45, 0.12)
		light.light_energy = 2.4
		light.omni_range = 9.0
		fire.add_child(light)
		_fire_lights.append(light)
		_fire_sound(fire, -9.0)
## Gerçek araba modelleri (assets/gercek/araclar, kaynaklar LICENSE.txt'de): uzunluk yerel X
## ekseninde, ön +X, gerçek ölçüde. Yanmış araçların kendi modeli vardır (camsız, paslı, yere çökmüş).
func _vehicle(parent: Node3D, model: String, pos: Vector3, angle: float, _burning: bool) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "Vehicle_%d" % parent.get_child_count()
	root.position = pos
	root.rotation.y = angle
	parent.add_child(root)
	model = {"police": "polis", "patrol": "devriye"}.get(model, model)
	var car := (load("res://assets/gercek/araclar/%s.glb" % model) as PackedScene).instantiate() as Node3D
	root.add_child(car)
	var box := AABB()
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		box = box.merge(mesh.get_aabb())
		mesh.visibility_range_end = 90.0
	car.position.y = -0.028
	var size := box.size
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x * 0.96, size.y * 0.8, size.z * 0.86)
	shape.shape = bs
	shape.position = Vector3(box.get_center().x, size.y * 0.45, 0)
	root.add_child(shape)
	_contact_shadow(root, Vector2(size.x * 1.12, size.z * 1.3))
	return root

var _blob_mat: StandardMaterial3D
var _blob_mesh: PlaneMesh

## Telefon renderında ortam gölgesi (AO) yok: araçların altına yumuşak koyu bir leke konur,
## böylece havada duruyormuş gibi görünmezler.
func _contact_shadow(parent: Node3D, footprint: Vector2) -> void:
	if _blob_mat == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(0, 0, 0, 0.82))
		grad.add_point(0.55, Color(0, 0, 0, 0.55))
		grad.set_color(grad.get_point_count() - 1, Color(0, 0, 0, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.albedo_texture = tex
		_blob_mat.albedo_color = Color.WHITE
		_blob_mat.render_priority = -1
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2.ONE
	var blob := MeshInstance3D.new()
	blob.mesh = _blob_mesh
	blob.material_override = _blob_mat
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.scale = Vector3(footprint.x, 1.0, footprint.y)
	blob.position.y = 0.015
	blob.visibility_range_end = 60.0
	parent.add_child(blob)

## Yanan araç ve varillerin yakından duyulan çıtırtısı.
func _fire_sound(node: Node3D, volume_db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("loop_at"):
		sfx.loop_at("fire", node, volume_db, 16.0)

func _burning_barrel(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	_props().add_child(root)
	var shown := _gizli
	_gizli = true
	_cylinder(root, Vector3(0, 0.5, 0), 0.32, 1.0, metal, true)
	_gizli = shown
	root.add_child(piece("varil"))
	var fire := Node3D.new()
	fire.position = Vector3(0, 1.0, 0)
	root.add_child(fire)
	fire.add_child(_flame_emitter(0.6))
	fire.add_child(_spark_emitter())
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.4, 0)
	light.light_color = Color(1.0, 0.36, 0.08)
	light.light_energy = 2.2
	light.omni_range = 8.0
	light.shadow_enabled = false
	root.add_child(light)
	_fire_lights.append(light)
	_fire_sound(fire, -12.0)

func _flame_emitter(width: float) -> Node3D:
	return EFEKT.flame(width)

func _smoke_emitter() -> Node3D:
	return EFEKT.smoke()

func _particle_quad(size: float, color: Color, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	grad.gradient = g
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(1.0, 0.5)
	grad.width = 64
	grad.height = 64
	mat.albedo_texture = grad
	quad.material = mat
	return quad

## Cheap ember/spark plume for fires (CPU particles work on the Compatibility renderer).
func _spark_emitter() -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0, 0.35, 0)
	sparks.amount = 18
	sparks.lifetime = 1.6
	sparks.randomness = 0.6
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.2
	sparks.gravity = Vector3(0.15, 0.35, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	sparks.mesh = _particle_quad(0.035, Color(1.0, 0.6, 0.2), true)
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	fade.set_color(1, Color(1.0, 0.2, 0.05, 0.0))
	sparks.color_ramp = fade
	sparks.visibility_range_end = 40.0
	return sparks

func _jersey_barrier(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees.y = yaw
	parent.add_child(body)
	_add_box_mesh(body, Vector3(0, 0.2, 0), Vector3(2.8, 0.4, 0.62), concrete, true)
	_add_box_mesh(body, Vector3(0, 0.62, 0), Vector3(2.8, 0.5, 0.32), concrete, true)
	_add_box_mesh(body, Vector3(0, 0.62, 0.17), Vector3(2.0, 0.12, 0.01), _glow(Color(0.9, 0.3, 0.05), 0.5), false)

func _box(parent: Node, pos: Vector3, size: Vector3, material: Material, collision: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	(parent if parent != null else _props()).add_child(body)
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
	if _gizli:
		return body
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	return body

func _cylinder(parent: Node, pos: Vector3, radius: float, height: float, material: Material, collision: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	if not _gizli:
		var mesh_instance := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		body.add_child(mesh_instance)
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		shape_node.shape = shape
		body.add_child(shape_node)
	return body

func _add_box_mesh(parent: Node, pos: Vector3, size: Vector3, material: Material, collision: bool) -> void:
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		shape_node.position = pos
		parent.add_child(shape_node)
	if _gizli:
		return
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	parent.add_child(mesh_instance)


func _build_loot_containers() -> void:
	_spawn_loot(Vector3(15.0, 0.0, -6.8), "Cephanelik sandığı")
	_spawn_loot(Vector3(10.0, 0.0, -10.6), "Koğuş erzak dolabı")
	_spawn_loot(Vector3(5.0, 0.0, 5.2), "Askerî kamyon ikmali")

func _spawn_loot(pos: Vector3, label: String) -> void:
	var container := LOOT_SCENE.instantiate()
	container.position = pos
	container.container_label = label
	_props().add_child(container)

func _build_boundary() -> void:
	var props := _props()
	# Sınır duvarları: oyuncu ve düşmanlar haritadan düşmesin (doğu/batı sokak sonu barikatları).
	_box(props, Vector3(0, 2.0, -34.6), Vector3(70, 4.0, 0.8), concrete, true)
	_box(props, Vector3(0, 2.0, 34.6), Vector3(70, 4.0, 0.8), concrete, true)
	for x in [-34.6, 34.6]:
		var wall := _box(props, Vector3(x, 1.4, 0), Vector3(0.8, 2.8, 70), concrete, true)
		wall.name = "StreetEndBarricade"
		# Konteyner ve ızgara görünümü.
		for z in [-12.0, -7.0, -2.0, 5.0, 11.0]:
			_box(props, Vector3(x - signf(x) * 1.4, 1.3, z), Vector3(2.4, 2.6, 4.8), _mat(Color(0.3, 0.1, 0.08), 0.6, 0.5) if int(z) % 2 == 0 else _mat(Color(0.1, 0.22, 0.3), 0.6, 0.5), false)

func _apply_mobile_visibility_ranges() -> void:
	for node in _props().find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.visibility_range_end > 0.0:
			continue
		mesh_instance.visibility_range_end = 70.0
		mesh_instance.visibility_range_end_margin = 10.0
		mesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func _start_director() -> void:
	var director := Node.new()
	director.name = "GameDirector"
	director.set_script(DIRECTOR_SCRIPT)
	add_child(director)

# ------------------------------------------------------------------ BÖLÜM 1: KARAKOL

## Avlu duvarları x -22..22, z -20..12. Güneyde 8 m kapı, doğu ve batıda yıkık gedikler.
const WALL_H := 4.2
const KARAKOL_ENTRIES := {
	# Saldıran taraf (dışarıdan gelir): kapı önü, yol, gedik dışları.
	"attack": [Vector3(0, 0, 20), Vector3(-12, 0, 21), Vector3(12, 0, 21), Vector3(28, 0, -4), Vector3(-28, 0, 4), Vector3(28, 0, 17), Vector3(-28, 0, 17)],
	# Savunan taraf (içeriden çıkar): avlu, koğuş önü, komuta önü, siperler.
	"defense": [Vector3(-12, 0, -5), Vector3(10, 0, -8), Vector3(0, 0, -12), Vector3(-16, 0, 1), Vector3(16, 0, 2), Vector3(0, 0, 5), Vector3(-2.5, 0, -15)],
}
var _searchlights: Array = []
## Alarm: saldırı dalgası sürerken projektörler kızarır ve daha hızlı tarar.
var _alarm := false
var _alarm_k := 0.0

## Şehir elektriği: projektörler, direkler ve pencereler birlikte söner ya da yanar.
var powered := true
var _power_lights: Array[Light3D] = []
var _power_glow: Array = []

func set_power(on: bool) -> void:
	powered = on
	if is_instance_valid(_glow_layer):
		_glow_layer.call("power", on)
	for light in _power_lights:
		if is_instance_valid(light):
			light.visible = on
	for s in _searchlights:
		(s["spot"] as Light3D).visible = on
	if is_instance_valid(gercek):
		gercek.elektrik(on)
	for row in _power_glow:
		(row[0] as StandardMaterial3D).emission_energy_multiplier = float(row[1]) if on else 0.03
		(row[0] as StandardMaterial3D).albedo_color = row[2] if on else (row[2] as Color).darkened(0.8)
	if is_instance_valid(_generator_lamp):
		# Çalışınca soluk yeşil gösterge: yanından geçen kişiyi yeşile boyamaz.
		_generator_lamp.light_color = Color(0.62, 0.95, 0.70) if on else Color(1.0, 0.25, 0.12)
		_generator_lamp.light_energy = 0.45 if on else 1.6
	if on:
		Sfx.play("objective", -10.0)

func _lit(material: StandardMaterial3D) -> StandardMaterial3D:
	_power_glow.append([material, material.emission_energy_multiplier, material.albedo_color])
	return material

var _generator_lamp: OmniLight3D
var _wounded: Node3D

## Yılın görev noktaları: jeneratör ve yaralı nöbetçi (yerleri game_director.gd TASKS ile aynı).
func _build_tasks() -> void:
	if is_harbor:
		return
	var kinds: Array = plan.tasks.values()
	if "generator" in kinds:
		var root := StaticBody3D.new()
		root.name = "Generator"
		root.position = Vector3(0, 0, -18.0)
		_props().add_child(root)
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(2.7, 1.45, 1.3)
		shape.shape = solid
		shape.position = Vector3(0, 0.95, 0)
		root.add_child(shape)
		root.add_child(piece("jenerator"))
		_generator_lamp = OmniLight3D.new()
		_generator_lamp.position = Vector3(0.75, 1.3, 1.1)
		_generator_lamp.omni_range = 5.0
		_generator_lamp.light_energy = 0.45
		_generator_lamp.light_color = Color(0.62, 0.95, 0.70)
		root.add_child(_generator_lamp)
		var label := Label3D.new()
		label.text = "JENERATÖR"
		label.font_size = 48
		label.pixel_size = 0.006
		label.position = Vector3(0, 2.0, 0.75)
		root.add_child(label)
	if "wounded" in kinds:
		_wounded = Node3D.new()
		_wounded.name = "WoundedGuard"
		_wounded.position = Vector3(14, 0, 5.8)
		_props().add_child(_wounded)
		var body := Node3D.new()
		body.set_script(preload("res://scripts/human_model.gd"))
		body.set("model", "defender_f")
		body.set("mask_style", -2)
		_wounded.add_child(body)
		body.call("pose", "Sit")
		var tag := Label3D.new()
		tag.text = "ONBAŞI EFE • YARALI"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 26
		tag.pixel_size = 0.004
		tag.outline_size = 6
		tag.modulate = Color("#ff8a5c")
		tag.position = Vector3(0, 1.0, 0)
		_wounded.add_child(tag)

## Yaralı kalkar. Tek kişilik oyunda timin yeni askeri olur.
func rescue_wounded(joins: bool) -> void:
	if not is_instance_valid(_wounded):
		return
	var pos := _wounded.global_position
	_wounded.queue_free()
	_wounded = null
	if not joins:
		return
	var ally := CharacterBody3D.new()
	ally.set_script(ALLY_SCRIPT)
	ally.set("slot", 3)
	ally.set("side", str(NetworkManager.player_side))
	ally.set("callsign", "ONBAŞI EFE")
	ally.position = pos + Vector3.UP * 0.1
	get_parent().add_child(ally)

func set_alarm(on: bool) -> void:
	_alarm = on
## Siper alınabilecek engellerin merkezleri (düşman nişancılar şarjör doldururken kullanır).
var cover_points: Array[Vector3] = []

func entry_points(faction: String) -> Array:
	if is_ship:
		return SHIP.ENTRIES
	if is_harbor:
		return HARBOR.SPAWNS[faction]
	return KARAKOL_ENTRIES.get(faction, [])

func _build_karakol() -> void:
	var props := _props()
	var wall_mat := concrete.duplicate() as StandardMaterial3D
	wall_mat.albedo_color = Color(0.42, 0.41, 0.39)
	# Güney duvar (kapı açıklığı x -4..4).
	_wall_run(Vector3(-22, 0, 12), Vector3(-4.6, 0, 12), wall_mat)
	_wall_run(Vector3(4.6, 0, 12), Vector3(22, 0, 12), wall_mat)
	# Doğu duvarı (gedik z -7..-1), batı duvarı (gedik z 1..7), kuzey duvarı tam.
	_wall_run(Vector3(22, 0, -20), Vector3(22, 0, -7), wall_mat)
	_wall_run(Vector3(22, 0, -1), Vector3(22, 0, 12), wall_mat)
	_wall_run(Vector3(-22, 0, -20), Vector3(-22, 0, 1), wall_mat)
	_wall_run(Vector3(-22, 0, 7), Vector3(-22, 0, 12), wall_mat)
	_wall_run(Vector3(-22, 0, -20), Vector3(22, 0, -20), wall_mat)
	_rubble(Vector3(22, 0, -4))
	_rubble(Vector3(-22, 0, 4))
	_gate()
	_tower(Vector3(-19.5, 0, 9.5), true, 0.0)
	_tower(Vector3(19.5, 0, 9.5), true, 2.2)
	_tower(Vector3(19.5, 0, -17.5), false, 0.0)
	_command_post(Vector3(-12, 0, -15))
	_barracks(Vector3(11, 0, -15.5))
	# Kapı arkası ve gediklerde kum torbası mevzileri.
	_sandbag_nest(Vector3(-7, 0, 7.5), 0.0)
	_sandbag_nest(Vector3(7, 0, 7.5), 0.0)
	_sandbag_nest(Vector3(18.2, 0, -4), -90.0)
	_sandbag_nest(Vector3(-18.2, 0, 4), 90.0)
	_sandbag_nest(Vector3(-4, 0, -9.5), 0.0)
	# Konteynerler (siper) ve yakıt tankları.
	_container(Vector3(17.5, 0, -10.5), 90.0, Color(0.22, 0.27, 0.18))
	_container(Vector3(17.5, 2.6, -10.5), 90.0, Color(0.32, 0.14, 0.1))
	_container(Vector3(-5.5, 0, -3.5), 0.0, Color(0.16, 0.22, 0.3))
	for z in [-3.0, -0.6]:
		var tank := _cylinder(props, Vector3(-17.0, 1.15, z), 1.05, 5.0, _mat(Color(0.55, 0.56, 0.5), 0.5, 0.4), true)
		tank.rotation_degrees.x = 90.0
	# Araçlar: zırhlı kamyon (içeride), polis aracı ve yanmış araç (dışarıda).
	var truck := _vehicle(props, "patrol", Vector3(6.5, 0, 3.0), deg_to_rad(-75.0), false)
	_head_lights(truck)
	_vehicle(props, "patrol", Vector3(-9.5, 0, 2.5), deg_to_rad(15.0), false)
	var police := _vehicle(props, "police", Vector3(-11.0, 0, 19.0), deg_to_rad(10.0), false)
	for item in [[Vector3(-0.15, 1.74, 0.4), Color(0.2, 0.35, 1.0)], [Vector3(-0.15, 1.74, -0.4), Color(1.0, 0.1, 0.1)]]:
		var light := OmniLight3D.new()
		light.position = item[0]
		light.light_color = item[1]
		light.omni_range = 10.0
		light.light_energy = 3.0
		police.add_child(light)
		_police_lights.append(light)
	_car(Vector3(25.0, 0, 25.5), 0.3, 0, true)
	_car(Vector3(-26.0, 0, 27.0), -0.2, 3, false)
	# Kaldırıma çekilmiş arabalar: sokak boş görünmesin, siper de olsun.
	for row in [["taksi", Vector3(-15.5, 0, 30.6), 3.0], ["minivan", Vector3(-6.5, 0, 30.9), 178.0], ["hatchback", Vector3(12.0, 0, 30.7), 184.0], ["station", Vector3(20.5, 0, 19.8), -4.0],
			["polis_suv", Vector3(-14.4, 0, 9.2), 86.0], ["polis", Vector3(12.2, 0, 9.3), -94.0], ["sedan_bordo", Vector3(3.4, 0, 31.1), 181.0], ["sedan", Vector3(-27.5, 0, 17.9), 2.0], ["yanik_minivan", Vector3(-19.6, 0, 24.2), 64.0]]:
		_vehicle(props, row[0], row[1], deg_to_rad(row[2]), false)
		cover_points.append(row[1])
	for c in [Vector3(6.5, 0, 3.0), Vector3(-9.5, 0, 2.5), Vector3(-11.0, 0, 19.0), Vector3(-17.0, 0, -1.8), Vector3(25.0, 0, 25.5), Vector3(-2.8, 0, 16.0), Vector3(3.2, 0, 18.6), Vector3(-2.6, 0, 21.4)]:
		cover_points.append(c)
	# Kapı önü zikzak beton bariyerler.
	for item in [[Vector3(-2.8, 0, 16.0), 0.0], [Vector3(3.2, 0, 18.6), 0.0], [Vector3(-2.6, 0, 21.4), 0.0], [Vector3(-9, 0, 14.6), 12.0], [Vector3(9.5, 0, 14.6), -12.0]]:
		_jersey_barrier(props, item[0], item[1])
	# Projektör direkleri ve yanan variller.
	_flood_pole(Vector3(-8, 0, 10.8), Vector3(-50, 200, 0))
	_flood_pole(Vector3(8, 0, 10.8), Vector3(-50, 160, 0))
	_flood_pole(Vector3(-2, 0, -12.5), Vector3(-55, 10, 0))
	_burning_barrel(Vector3(14.0, 0, 18.0))
	_burning_barrel(Vector3(-15.5, 0, -8.5))
	_flag_pole(Vector3(-5.5, 0, -14.0))

func _wall_run(a: Vector3, b: Vector3, mat: Material) -> void:
	var dir := b - a
	var length := dir.length()
	var mid := (a + b) * 0.5
	var along_x := absf(dir.x) > absf(dir.z)
	# Duvar 6 m'lik bloklardan oluşur (ışık başına çizim maliyeti için, bkz. zemin).
	var pieces := maxi(1, int(ceil(length / 6.0)))
	for k in range(pieces):
		var piece_len := length / float(pieces)
		var c := a + dir.normalized() * (piece_len * (float(k) + 0.5))
		var size := Vector3(piece_len, WALL_H, 0.8) if along_x else Vector3(0.8, WALL_H, piece_len)
		_box(_props(), c + Vector3(0, WALL_H * 0.5, 0), size, mat, true)

func _rubble(pos: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 13.0 + pos.z * 7.0)
	for i in range(7):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := pos + Vector3(rng.randf_range(-1.2, 1.2), 0, side * rng.randf_range(2.6, 3.4))
		var chunk := _box(_props(), p + Vector3(0, 0.3, 0), Vector3(rng.randf_range(0.6, 1.3), rng.randf_range(0.3, 0.8), rng.randf_range(0.5, 1.1)), concrete, i < 4)
		chunk.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf(), rng.randf_range(-0.3, 0.3))
	# Kırık uçtan sarkan demir çubuklar.
	for i in range(4):
		var bar := _cylinder(_props(), pos + Vector3(0, 1.6 + i * 0.5, -3.1 + (6.2 if i % 2 == 0 else 0.0)), 0.025, 1.4, metal, false)
		bar.rotation = Vector3(0.6, 0, 0.4)

func _gate() -> void:
	var props := _props()
	_box(props, Vector3(-4.6, 3.1, 12), Vector3(1.2, 6.2, 1.4), concrete, true)
	_box(props, Vector3(4.6, 3.1, 12), Vector3(1.2, 6.2, 1.4), concrete, true)
	_box(props, Vector3(0, 5.9, 12), Vector3(10.4, 0.8, 1.4), metal, false)
	# Kayar kapı: içeride sola çekilmiş, demir parmaklık.
	var gate := Node3D.new()
	gate.position = Vector3(-8.4, 0, 11.0)
	props.add_child(gate)
	for i in range(14):
		_cylinder(gate, Vector3(-3.3 + i * 0.5, 1.6, 0), 0.04, 3.2, metal, false)
	_box(gate, Vector3(0, 0.25, 0), Vector3(7.0, 0.12, 0.12), metal, false)
	_box(gate, Vector3(0, 3.1, 0), Vector3(7.0, 0.12, 0.12), metal, false)
	# Kalkık bariyer kolu ve kulübe.
	_box(props, Vector3(5.6, 0.6, 13.4), Vector3(0.4, 1.2, 0.4), _mat(Color(0.8, 0.7, 0.1), 0.6), true)
	var arm := _box(props, Vector3(4.2, 2.0, 13.4), Vector3(0.12, 3.2, 0.12), _mat(Color(0.85, 0.12, 0.1), 0.5), false)
	arm.rotation_degrees.z = 25.0
	var booth := StaticBody3D.new()
	booth.position = Vector3(7.6, 0, 14.2)
	props.add_child(booth)
	_add_box_mesh(booth, Vector3(0, 1.3, 0), Vector3(2.0, 2.6, 2.0), _mat(Color(0.5, 0.48, 0.44), 0.8), true)
	_add_box_mesh(booth, Vector3(0, 1.7, 1.01), Vector3(1.4, 0.8, 0.02), _glow(Color(1.0, 0.85, 0.55), 1.2), false)
	_add_box_mesh(booth, Vector3(0, 2.7, 0), Vector3(2.3, 0.15, 2.3), metal, false)

## Gözetleme kulesi: dört ayak, merdiven, ışıklı kabin; döner projektör (isteğe bağlı).
func _tower(pos: Vector3, searchlight: bool, phase: float) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	for dx in [-1.3, 1.3]:
		for dz in [-1.3, 1.3]:
			_add_box_mesh(root, Vector3(dx, 3.0, dz), Vector3(0.24, 6.0, 0.24), metal, true)
	for y in [1.8, 3.8]:
		_add_box_mesh(root, Vector3(0, y, -1.3), Vector3(2.6, 0.1, 0.1), metal, false)
		_add_box_mesh(root, Vector3(0, y, 1.3), Vector3(2.6, 0.1, 0.1), metal, false)
	_add_box_mesh(root, Vector3(0, 6.05, 0), Vector3(3.4, 0.2, 3.4), concrete, false)
	_add_box_mesh(root, Vector3(0, 6.7, 1.6), Vector3(3.3, 1.1, 0.12), metal, false)
	_add_box_mesh(root, Vector3(0, 6.7, -1.6), Vector3(3.3, 1.1, 0.12), metal, false)
	_add_box_mesh(root, Vector3(1.6, 6.7, 0), Vector3(0.12, 1.1, 3.3), metal, false)
	_add_box_mesh(root, Vector3(-1.6, 6.7, 0), Vector3(0.12, 1.1, 3.3), metal, false)
	_add_box_mesh(root, Vector3(0, 7.7, 0), Vector3(3.0, 0.9, 3.0), _lit(_glow(Color(1.0, 0.8, 0.5), 0.9)), false)
	_add_box_mesh(root, Vector3(0, 8.3, 0), Vector3(3.8, 0.25, 3.8), metal, false)
	if not searchlight:
		return
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 8.7, 0)
	root.add_child(pivot)
	pivot.add_child(piece("projektor"))
	var spot := SpotLight3D.new()
	spot.light_color = Color(0.9, 0.94, 1.0)
	spot.light_energy = 7.0
	spot.spot_range = 30.0
	spot.spot_angle = 10.0
	spot.rotation_degrees = Vector3(-22, 0, 0)
	pivot.add_child(spot)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 3.6
	cm.height = 26.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 16
	cone.mesh = cm
	var beam := GERCEK.beam_material() as ShaderMaterial
	cone.material_override = beam
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cone_pivot := Node3D.new()
	cone_pivot.rotation_degrees = Vector3(68, 0, 0)
	cone_pivot.add_child(cone)
	cone.position = Vector3(0, -13.0, 0)
	spot.add_child(cone_pivot)
	_searchlights.append({"pivot": pivot, "phase": phase, "base": PI if pos.z > 0.0 else 0.0, "spot": spot, "beam": beam, "sweep": 0.0})

func _command_post(pos: Vector3) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	var wall := _mat(Color(0.46, 0.45, 0.42), 0.85)
	_texture_material(wall, 0.3, 0.07)
	_add_box_mesh(root, Vector3(0, 2.0, -3.4), Vector3(12, 4.0, 0.4), wall, true)
	_add_box_mesh(root, Vector3(-5.8, 2.0, 0), Vector3(0.4, 4.0, 7.0), wall, true)
	_add_box_mesh(root, Vector3(5.8, 2.0, 0), Vector3(0.4, 4.0, 7.0), wall, true)
	_add_box_mesh(root, Vector3(-3.7, 2.0, 3.4), Vector3(4.6, 4.0, 0.4), wall, true)
	_add_box_mesh(root, Vector3(3.7, 2.0, 3.4), Vector3(4.6, 4.0, 0.4), wall, true)
	_add_box_mesh(root, Vector3(0, 3.4, 3.4), Vector3(2.8, 1.2, 0.4), wall, true)
	_add_box_mesh(root, Vector3(0, 4.15, 0), Vector3(12.4, 0.3, 7.4), concrete, true)
	for x in [-4.0, 3.8]:
		_add_box_mesh(root, Vector3(x, 2.4, 3.62), Vector3(1.6, 0.9, 0.04), _lit(_glow(Color(0.55, 0.85, 1.0), 1.0)), false)
	# İçeride masa, telsiz rafları ve ekran ışığı.
	_add_box_mesh(root, Vector3(0, 0.45, -1.5), Vector3(3.0, 0.9, 1.0), wood, true)
	_add_box_mesh(root, Vector3(0, 1.15, -1.7), Vector3(1.6, 0.5, 0.06), _glow(Color(0.3, 0.9, 0.6), 1.6), false)
	_add_box_mesh(root, Vector3(-4.6, 1.0, -2.6), Vector3(1.4, 2.0, 0.6), metal, true)

func _barracks(pos: Vector3) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	var wall := _mat(Color(0.34, 0.37, 0.3), 0.85)
	_texture_material(wall, 0.3, 0.07)
	_add_box_mesh(root, Vector3(0, 1.8, 0), Vector3(12, 3.6, 6.4), wall, true)
	_add_box_mesh(root, Vector3(0, 3.75, 0), Vector3(12.6, 0.3, 7.0), metal, false)
	for i in range(5):
		_add_box_mesh(root, Vector3(-4.8 + i * 2.4, 2.1, 3.22), Vector3(1.1, 0.8, 0.04), _lit(_glow(Color(1.0, 0.75, 0.42), 0.9)), false)
	_add_box_mesh(root, Vector3(-1.2, 1.1, 3.22), Vector3(1.2, 2.2, 0.05), _mat(Color(0.15, 0.13, 0.1), 0.8), false)

## Yarım daire kum torbası mevzisi; torbalar tek MultiMesh'te, çarpışma basit kutularda.
func _sandbag_nest(center: Vector3, yaw_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	cover_points.append(center)
	for i in range(9):
		var a := lerpf(-1.15, 1.15, float(i) / 8.0)
		var local := Vector3(sin(a) * 2.2, 0, cos(a) * 2.2)
		var world := center + local.rotated(Vector3.UP, yaw)
		var face := yaw + a
		var col := StaticBody3D.new()
		col.position = world + Vector3(0, 0.45, 0)
		col.rotation.y = face
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.82, 0.9, 0.5)
		shape.shape = bs
		col.add_child(shape)
		_props().add_child(col)

func _container(pos: Vector3, yaw_deg: float, color: Color) -> void:
	if pos.y < 1.0:
		cover_points.append(pos)
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	_props().add_child(root)
	var paint := _mat(color, 0.55, 0.45)
	_add_box_mesh(root, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.44), paint, true)

func _head_lights(vehicle: Node3D) -> void:
	var head := SpotLight3D.new()
	head.light_color = Color(1.0, 0.92, 0.75)
	head.light_energy = 3.0
	head.spot_range = 14.0
	head.spot_angle = 32.0
	head.position = Vector3(2.56, 0.91, 0)
	head.rotation_degrees = Vector3(-6, -90, 0)
	vehicle.add_child(head)


func _flood_pole(pos: Vector3, rot: Vector3) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	_add_box_mesh(root, Vector3(0, 3.5, 0), Vector3(0.22, 7.0, 0.22), metal, true)
	_add_box_mesh(root, Vector3(0, 7.0, 0), Vector3(1.4, 0.4, 0.35), lamp_glow, false)

func _flag_pole(pos: Vector3) -> void:
	_cylinder(_props(), pos + Vector3(0, 4.5, 0), 0.06, 9.0, metal, true)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.4, 1.5)
	plane.subdivide_width = 12
	plane.subdivide_depth = 6
	plane.orientation = PlaneMesh.FACE_Z
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base_color : source_color;
void vertex() {
	float k = (VERTEX.x + 1.2) / 2.4;
	VERTEX.z += sin(TIME * 3.0 + VERTEX.x * 2.4) * 0.14 * k;
	VERTEX.y += sin(TIME * 2.1 + VERTEX.x * 1.7) * 0.04 * k;
}
void fragment() {
	vec2 p = UV * vec2(2.4, 1.5) - vec2(1.2, 0.75);
	float shield = step(abs(p.x), 0.34 - max(0.0, p.y) * 0.4) * step(-0.42, p.y) * step(p.y, 0.45);
	float inner = step(abs(p.x), 0.27 - max(0.0, p.y) * 0.36) * step(-0.35, p.y) * step(p.y, 0.38);
	vec3 col = mix(base_color, vec3(0.92), shield - inner);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	EMISSION = col * 0.1;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", Color("#173a9a"))
	mi.material_override = mat
	mi.position = pos + Vector3(1.22, 8.1, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props().add_child(mi)

## Oyuncu tarafına göre doğar: SAVUNMA avluda kapıya bakarak, TAARRUZ dışarıda yolda karakola bakarak.
func _place_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var side := "defense"
	var session := get_node_or_null("/root/NetworkManager")
	if is_instance_valid(session):
		side = str(session.player_side)
	var pos := Vector3(0, 0.2, 1.5) if side == "defense" else Vector3(0, 0.2, 27.0)
	if is_harbor:
		pos = Vector3(0,0.2,6) if side == "defense" else Vector3(0,0.2,28)
	if is_ship:
		pos = Vector3(0,.20,9.3) if side=="defense" else Vector3(0,.20,31.5)
	var facing := 0.0
	player.global_position = pos
	if side == "defense" and not is_harbor and not is_ship:
		facing = PI
	player.rotation.y = facing
	if "yaw" in player:
		player.set("yaw", facing)
	_spawn_allies(side, pos, facing)
	if NetworkManager.in_match:
		NetworkManager.prepare_round(pos, facing)
	elif LocalGamepad.active:
		var round_node: Node = load("res://scripts/local_gamepad_round.gd").new()
		round_node.name = "LocalGamepadRound"
		get_tree().current_scene.add_child(round_node)
		round_node.setup(pos, facing)

## Oyuncunun tarafından müttefik timi: SAVUNMA 2 nöbetçi, TAARRUZ 3 kişilik hücum timi.
func _spawn_allies(side: String, pos: Vector3, facing: float) -> void:
	var names := ["NÖBETÇİ ALİ", "ÇAVUŞ ZEYNEP"] if side == "defense" else ["REİS", "KARTAL", "DEMİRCİ"]
	var count := maxi(0,4 - NetworkManager.roster.size()) if NetworkManager.in_match else (mini(2,names.size()) if LocalGamepad.active else names.size())
	for i in range(mini(count,names.size())):
		var ally := CharacterBody3D.new()
		ally.set_script(ALLY_SCRIPT)
		ally.set("slot", i)
		ally.set("side", side)
		ally.set("callsign", names[i])
		var offset := Basis(Vector3.UP, facing) * (ALLY_SCRIPT.SLOTS[i] as Vector3)
		ally.position = pos + offset
		ally.rotation.y = facing
		get_parent().add_child(ally)

## Duvarın iki yanı arasında yürüyen insanlar için ara nokta: kapı ya da en yakın gedik.
## Doğrudan gidilebiliyorsa Vector3.INF döner.
const OPENINGS := [[Vector3(0, 0, 15.5), Vector3(0, 0, 8.5)], [Vector3(25.5, 0, -4), Vector3(18.5, 0, -4)], [Vector3(-25.5, 0, 4), Vector3(-18.5, 0, 4)]]

func is_inside(p: Vector3) -> bool:
	if is_ship:
		return absf(p.x)<15.0 and absf(p.z)<35.0
	if is_harbor:
		return p.z <= 12.0
	return absf(p.x) < 22.4 and p.z > -20.4 and p.z < 12.4

func route(from: Vector3, to: Vector3) -> Vector3:
	if is_ship:
		return ship_map.route(from,to)
	if is_harbor:
		return Vector3.INF
	var a := is_inside(from)
	if a == is_inside(to):
		return Vector3.INF
	var best := INF
	var near := Vector3.INF
	var far := Vector3.INF
	for o in OPENINGS:
		var n: Vector3 = o[1] if a else o[0]
		var f: Vector3 = o[0] if a else o[1]
		var cost := from.distance_to(n) + f.distance_to(to)
		if cost < best:
			best = cost
			near = n
			far = f
	# Açıklığın ortasına 3,8 m'den yakınsa karşı tarafa geç; değilse önce açıklığın önüne gel.
	var mid := (near + far) * 0.5
	var flat := Vector2(from.x - mid.x, from.z - mid.z).length()
	return near if flat > 3.8 else far

## Map-wide atmosphere and color response; no new collision or mission changes.
func _quality_atmosphere() -> void:
	var quality := preload("res://scripts/graphics_quality.gd").quality()
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.adjustment_brightness = 1.025 if not bool(plan.blackout) else 1.06
	env.adjustment_contrast = [1.025,1.055,1.075][quality]
	env.adjustment_saturation = 0.94 if str(plan.weather) in ["rain","storm","fog"] else 1.04
	# Leave the existing baked light-volume / power state alone. Only the standard
	# ship scene uses its own sky ambient reflection and engine fog.
	if is_ship:
		env.ambient_light_sky_contribution = .26
		env.ambient_light_energy = maxf(env.ambient_light_energy, .64)
		env.fog_enabled = false
	var air := preload("res://scripts/night_quality_atmosphere.gd").new()
	air.name = "QualityAtmosphere"
	air.weather = str(plan.weather)
	air.interior = is_ship
	add_child(air)
