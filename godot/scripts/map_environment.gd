extends Node3D
## RESET NIGHT — Bölüm 1 haritası "Kestane Sokağı": gerçek dokulu şehir binaları (Quaternius
## Downtown City MegaKit, CC0), 4 şeritli cadde, kaldırım meydanı, polis kontrol noktası,
## yanan araçlar ve Arınma gecesi aydınlatması. Oynanış koordinatları (sandıklar, tahliye
## noktası, sınırlar) game_director.gd ve doğrulama betiğiyle aynıdır.

const HARBOR := preload("res://scripts/harbor.gd")
const YEARS := preload("res://scripts/purge_years.gd")
const WEATHER := preload("res://scripts/night_weather.gd")
var plan := {}
var is_harbor := false
const LOOT_SCENE := preload("res://scenes/interactables/LootContainer3D.tscn")
const DIRECTOR_SCRIPT := preload("res://scripts/game_director.gd")
const ALLY_SCRIPT := preload("res://scripts/ally.gd")
const EXTRACT_POS := Vector3(-12.0, 0.0, -7.5)
const GROUND_Y := -0.05
const LAMP_SCALE := 5.6
const CAR_MODELS := ["sedan", "patrol", "sedan", "patrol"]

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
	if is_harbor:
		HARBOR.new().build(self)
	else:
		_build_ground()
		_build_karakol()
		_build_loot_containers()
		_build_boundary()
	_build_tasks()
	_apply_mobile_visibility_ranges()
	call_deferred("_place_player")
	var weather := WEATHER.new()
	weather.name = "NightWeather"
	weather.kind = str(plan.weather)
	weather.dark = bool(plan.blackout)
	add_child(weather)
	if plan.blackout:
		set_power(false)
	_start_director()

func _process(delta: float) -> void:
	_time += delta
	# Polis tepe lambaları ve yangın titremesi.
	for i in range(_police_lights.size()):
		var light := _police_lights[i]
		if is_instance_valid(light):
			var phase := fmod(_time * 2.6 + float(i) * 0.5, 1.0)
			light.light_energy = 3.2 if phase < 0.5 else 0.15
	_alarm_k = move_toward(_alarm_k, 1.0 if _alarm else 0.0, delta * 0.8)
	for s in _searchlights:
		var pivot: Node3D = s["pivot"]
		s["sweep"] = float(s["sweep"]) + delta * lerpf(0.32, 0.75, _alarm_k)
		pivot.rotation.y = float(s["base"]) + sin(float(s["sweep"]) + float(s["phase"])) * 1.1
		var spot: SpotLight3D = s["spot"]
		spot.light_color = Color(0.9, 0.94, 1.0).lerp(Color(1.0, 0.22, 0.16), _alarm_k)
		var beam: StandardMaterial3D = s["beam"]
		beam.albedo_color = Color(0.55, 0.65, 0.85, 0.06).lerp(Color(1.0, 0.25, 0.18, 0.08), _alarm_k)
	for i in range(_fire_lights.size()):
		var fire := _fire_lights[i]
		if is_instance_valid(fire):
			fire.light_energy = 2.2 + sin(_time * 13.0 + float(i) * 2.1) * 0.45 + sin(_time * 7.3 + float(i)) * 0.35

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
	_texture_material(concrete, 0.35, 0.05)
	_texture_material(brick, 0.45, 0.09)
	_texture_material(wood, 0.8, 0.35)
	_texture_material(dumpster_green, 0.6, 0.2)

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
	# Karakolun önündeki ana yol (güney) ve kapı önü kaldırımı.
	var avenue: Array = []
	for i in range(12):
		avenue.append(CityKit.xform(Vector3(-33.0 + float(i) * 6.0, 0.0, 25.0)))
	CityKit.tile(tiles, "Street_4Lane", avenue)
	var plaza: Array = []
	for ix in range(24):
		plaza.append(CityKit.xform(Vector3(-34.5 + float(ix) * 3.0, 0.0, 14.5)))
	CityKit.tile(tiles, "Sidewalk_Straight_3m", plaza)
	# Avlu: ıslak beton döşeme; dış çevre: çakıl/toprak.
	# Telefonda (GL Compatibility) her ışık, etkilediği nesneyi bir kez daha çizer: büyük zemini
	# parçalara bölmek her parçanın yalnızca yakınındaki ışıklarla çizilmesini sağlar.
	var yard_plane := PlaneMesh.new()
	yard_plane.size = Vector2(11, 8)
	# Mat beton: düşük pürüzlülük ay ışığında zemini buz gibi parlatıyordu; parlaklığı su birikintileri verir.
	var yard_mat := _mat(Color(0.195, 0.213, 0.23), 0.72, 0.04)
	_texture_material(yard_mat, 0.12, 0.03)
	yard_mat.normal_scale = 0.23
	yard_mat.roughness_texture = _noise_texture(0.021, false)
	yard_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	for ix in range(4):
		for iz in range(4):
			var yard := MeshInstance3D.new()
			yard.mesh = yard_plane
			yard.material_override = yard_mat
			yard.position = Vector3(-16.5 + ix * 11.0, GROUND_Y + 0.02, -16.0 + iz * 8.0)
			yard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tiles.add_child(yard)
	var dirt_plane := PlaneMesh.new()
	dirt_plane.size = Vector2(12, 12)
	var dirt_mat := _mat(Color(0.16, 0.15, 0.13), 0.75)
	_texture_material(dirt_mat, 0.3, 0.12)
	for ix in range(6):
		for iz in range(6):
			var dirt := MeshInstance3D.new()
			dirt.mesh = dirt_plane
			dirt.material_override = dirt_mat
			dirt.position = Vector3(-30.0 + ix * 12.0, GROUND_Y - 0.01, -30.0 + iz * 12.0)
			dirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tiles.add_child(dirt)
	# Islak asfalt etkisi: cadde malzemesinin pürüzlülüğünü düşür.
	var street_mesh := CityKit.mesh("Street_4Lane")
	if street_mesh != null:
		for s in range(street_mesh.get_surface_count()):
			var m := street_mesh.surface_get_material(s) as StandardMaterial3D
			if m != null:
				m.roughness = 0.62
	# Kaldırım taşı gece çok açık görünmesin: bir ton koyu, hafif ıslak.
	for piece in ["Sidewalk_Straight_3m", "Sidewalk_Corner_Round_3m"]:
		var walk := CityKit.mesh(piece)
		if walk != null:
			for s in range(walk.get_surface_count()):
				var m := walk.surface_get_material(s) as StandardMaterial3D
				if m != null:
					m.albedo_color = Color(0.36, 0.36, 0.38)
					m.roughness = 0.55
	# Çatlaklar/kan lekeleri: koyu düz yamalar.
	var stain := _mat(Color(0.12, 0.015, 0.02, 0.85), 0.25)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for pos in [Vector3(3, 0, -6), Vector3(-9, 0, 8), Vector3(18, 0, 18), Vector3(-24, 0, 20)]:
		var patch := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(randf_range(0.8, 1.6), randf_range(0.6, 1.2))
		patch.mesh = plane
		patch.material_override = stain
		patch.position = pos + Vector3(0, 0.03, 0)
		patch.rotation.y = randf() * TAU
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_props().add_child(patch)

# ------------------------------------------------------------------ binalar

func _build_buildings() -> void:
	var props := _props()
	# Kuzey sırası: ön cephe güneye (+Z).
	_building(props, "Building_Medium_2_001", Vector3(-26.0, 0.0, -17.6), 0.0)
	_building(props, "Building_Large_2", Vector3(-8.0, 0.0, -17.3), 0.0)
	_building(props, "Building_Small_1", Vector3(10.5, 0.0, -19.3), 0.0)
	# Güney sırası: ön cephe kuzeye (-Z).
	_building(props, "Building_Small_1", Vector3(-26.0, 0.0, 21.8), 180.0)
	_building(props, "Building_Large_2", Vector3(-5.0, 0.0, 19.8), 180.0)
	_building(props, "Building_Medium_2_001", Vector3(13.0, 0.0, 20.1), 180.0)
	_building(props, "Building_Medium_2_001", Vector3(29.0, 0.0, 20.1), 180.0)
	_abandoned_house(Vector3(25, 0, -21))
	# Gece pencereleri: aydınlık iç mekân dokularını parlat.
	for piece in ["Building_Medium_2_001", "Building_Large_2", "Building_Small_1"]:
		var m := CityKit.mesh(piece)
		if m == null:
			continue
		for s in range(m.get_surface_count()):
			var mat := m.surface_get_material(s) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var path := mat.albedo_texture.resource_path
			if path.contains("lit_interior"):
				mat.emission_enabled = true
				mat.emission_texture = mat.albedo_texture
				mat.emission = Color(1.0, 0.72, 0.42)
				mat.emission_energy_multiplier = 0.7
	# Çatı kenarı klimaları ve saksılar.
	for item in [[Vector3(-20, 3.2, -16.2), 0.0], [Vector3(-2, 3.6, -16.0), 0.0], [Vector3(14, 4.0, -16.6), 0.0], [Vector3(-12, 3.4, 18.5), 180.0], [Vector3(20, 3.8, 18.6), 180.0]]:
		CityKit.place(props, "Prop_ACUnit", item[0], item[1], 60.0)
	for pos in [Vector3(-16, 0, -15.6), Vector3(0, 0, -15.6), Vector3(-14, 0, 18.4), Vector3(6, 0, 18.4), Vector3(22, 0, 18.4)]:
		CityKit.place(props, "Prop_Planter_Single", pos, 0.0, 60.0)

func _building(parent: Node3D, piece: String, pos: Vector3, yaw: float) -> void:
	var node := CityKit.place(parent, piece, pos, yaw, 120.0)
	node.name = "Building_%d_%s" % [parent.get_child_count(), piece]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var aabb := CityKit.world_aabb(piece, pos, yaw)
	var body := StaticBody3D.new()
	body.name = piece + "_Collision"
	parent.add_child(body)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# Merdivenler/çıkıntılar yürünebilir kalsın: kutuyu cepheden 1.2 m geri çek.
	var size := aabb.size
	var center := aabb.get_center()
	var front_sign := 1.0 if yaw < 90.0 else -1.0
	size.z = maxf(1.0, size.z - 1.2)
	center.z -= front_sign * 0.6
	shape.size = size
	shape_node.shape = shape
	shape_node.position = center
	body.add_child(shape_node)

# ------------------------------------------------------------------ sokak eşyası

func _build_street_props() -> void:
	_car(Vector3(-8, 0, -7.6), -0.12, 0, true)
	_car(Vector3(11, 0, -9.5), 0.18, 1, false)
	_car(Vector3(-20, 0, -8.5), 0.5, 2, false)
	_car(Vector3(18, 0, -4.6), -0.4, 3, true)
	_car(Vector3(1, 0, 12), 1.4, 4, false)
	_car(Vector3(28, 0, -11.2), 0.0, 1, false)
	_car(Vector3(-2, 0, -11.4), 3.14, 2, false)
	for x in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		_street_lamp(Vector3(x, 0, -14.4), 1.0)
	for x in [-18.0, -6.0, 6.0, 18.0, 30.0]:
		_street_lamp(Vector3(x, 0, 0.4), -1.0)
	_burning_barrel(Vector3(5, 0, 5))
	_burning_barrel(Vector3(-12, 0, 3))
	_burning_barrel(Vector3(20, 0, 6))
	_burning_barrel(Vector3(-20, 0, -15))
	_box(_props(), Vector3(-13, 0.65, -15.0), Vector3(2.2, 1.3, 1.2), dumpster_green, true)
	_box(_props(), Vector3(13, 0.65, 8.5), Vector3(2.2, 1.3, 1.2), dumpster_green, true)
	for crate in [Vector3(8, 0.5, 12), Vector3(9.1, 0.5, 12.2), Vector3(8.5, 1.5, 12.1), Vector3(-9, 0.5, -3), Vector3(-26, 0.5, 4)]:
		var c := _box(_props(), crate, Vector3(1.0, 1.0, 1.0), wood, true)
		c.rotation.y = randf_range(-0.3, 0.3)
	for pos in [Vector3(-11.5, 0, -15.2), Vector3(-12, 0, -14.4), Vector3(14.6, 0, 8.7), Vector3(12.2, 0, 9.6), Vector3(-4, 0, 17.4)]:
		_trash_bag(pos)
	for pos in [Vector3(-30, 0, 1.8), Vector3(-24, 0, 1.8), Vector3(26, 0, 1.8), Vector3(32, 0, 1.8)]:
		CityKit.place(_props(), "Prop_Bollard", pos, 0.0, 50.0)
	_street_model("Sign_Stop", Vector3(-31.5, 0, -14.6), 90.0, 4.6)
	_street_model("Sign_NoParking", Vector3(9.0, 0, 0.6), -90.0, 4.6)
	_street_model("Sign_NoParking", Vector3(-15.0, 0, -14.6), 90.0, 4.6)
	_street_model("TrafficLight", Vector3(33.0, 0, -14.6), 180.0, 5.0)
	_bench(Vector3(-6, 0, 4.5), 0.0)
	_bench(Vector3(16, 0, 15.5), PI)
	_bus_stop(Vector3(-16, 0, 1.0))

func _car(pos: Vector3, angle: float, color_index: int, burning: bool) -> void:
	var root := _vehicle(_props(), CAR_MODELS[color_index % CAR_MODELS.size()], pos, angle, burning)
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
## Kenney Car Kit (CC0) aracı; uzunluğu yerel X ekseninde (eski kutu arabalarla aynı yön),
## gerçek boyuta (~4.4 m) ölçeklenir. Yanmış araçlar kömür rengine boyanır.
func _vehicle(parent: Node3D, model: String, pos: Vector3, angle: float, burning: bool) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "Vehicle_%d" % parent.get_child_count()
	root.position = pos
	root.rotation.y = angle
	parent.add_child(root)
	var car := (load("res://assets/vehicles/%s.glb" % model) as PackedScene).instantiate() as Node3D
	root.add_child(car)
	var box := AABB()
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		box = box.merge(mesh.get_aabb())
		mesh.visibility_range_end = 90.0
		if burning:
			for i in range(mesh.mesh.get_surface_count()):
				var m := mesh.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
				m.emission_enabled = false
				m.albedo_color = m.albedo_color.darkened(0.66)
				m.roughness = 0.89
				mesh.set_surface_override_material(i, m)
	car.position.y = -box.position.y - 0.028
	var size := box.size
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x * 0.96, size.y * 0.8, size.z * 0.92)
	shape.shape = bs
	shape.position = Vector3(0, size.y * 0.45, 0)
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

## Quaternius Street Pack (CC0) fenerli sokak lambası; fener camı ışıldar, altına spot ışık.
func _street_lamp(pos: Vector3, facing: float) -> void:
	var root := _street_model("Streetlight_Single", pos, 0.0 if facing > 0.0 else 180.0, LAMP_SCALE)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.22
	cyl.height = 6.0
	col.shape = cyl
	col.position.y = 3.0
	root.add_child(col)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, LAMP_SCALE * 1.0, 0)
	lamp.rotation_degrees = Vector3(-90, 0, 0)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 2.8
	lamp.spot_range = 13.0
	lamp.spot_angle = 62.0
	lamp.spot_attenuation = 1.3
	lamp.shadow_enabled = false
	root.add_child(lamp)

## Street Pack modeli (FBX): ölçeklenir, "Light"/"Glass" malzemeleri gece ışıldar.
func _street_model(piece: String, pos: Vector3, yaw_deg: float, scale_factor: float) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "%s_%d" % [piece, _props().get_child_count()]
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	_props().add_child(root)
	var model := (load("res://assets/street/%s.fbx" % piece) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * scale_factor
	root.add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.visibility_range_end = 80.0
		for i in range(mesh.mesh.get_surface_count()):
			var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			var n := src.resource_name.to_lower()
			if n.begins_with("light") or n.begins_with("glass"):
				m.emission_enabled = true
				m.emission = Color(1.0, 0.78, 0.45)
				m.emission_energy_multiplier = 4.0 if n.begins_with("light") else 2.2
			elif n.begins_with("pole") or n.begins_with("green") or n.begins_with("grey") or n.begins_with("darkgrey"):
				m.albedo_color = src.albedo_color.darkened(0.45)
				m.roughness = 0.45
				m.metallic = 0.6
			mesh.set_surface_override_material(i, m)
	return root

## Yanan araç ve varillerin yakından duyulan çıtırtısı.
func _fire_sound(node: Node3D, volume_db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("loop_at"):
		sfx.loop_at("fire", node, volume_db, 16.0)

func _burning_barrel(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	_props().add_child(root)
	var rust := _mat(Color(0.28, 0.13, 0.07), 0.85, 0.4)
	_cylinder(root, Vector3(0, 0.5, 0), 0.32, 1.0, rust, true)
	for y in [0.2, 0.8]:
		_cylinder(root, Vector3(0, y, 0), 0.335, 0.05, metal, false)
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

func _flame_emitter(width: float) -> CPUParticles3D:
	var flames := CPUParticles3D.new()
	flames.amount = 22
	flames.lifetime = 0.8
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(width * 0.4, 0.05, width * 0.3)
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.initial_velocity_min = 1.0
	flames.initial_velocity_max = 2.0
	flames.gravity = Vector3(0, 1.2, 0)
	flames.scale_amount_min = 0.7
	flames.scale_amount_max = 1.3
	flames.mesh = _particle_quad(0.55, Color(1.0, 0.55, 0.15), true)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	ramp.add_point(0.4, Color(1.0, 0.4, 0.08, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.4, 0.05, 0.0, 0.0))
	flames.color_ramp = ramp
	flames.visibility_range_end = 60.0
	return flames

func _smoke_emitter() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 4.0
	smoke.position = Vector3(0, 0.8, 0)
	smoke.direction = Vector3.UP
	smoke.spread = 15.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.6
	smoke.gravity = Vector3(0.35, 0.25, 0.1)
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.4
	smoke.mesh = _particle_quad(1.4, Color(0.09, 0.085, 0.08), false)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.2, 0.18, 0.16, 0.55))
	ramp.set_color(1, Color(0.1, 0.1, 0.1, 0.0))
	smoke.color_ramp = ramp
	smoke.visibility_range_end = 70.0
	return smoke

## Cheap ember/spark plume for fires (CPU particles work on the Compatibility renderer).
func _spark_emitter() -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0, 0.35, 0)
	sparks.amount = 14
	sparks.lifetime = 1.6
	sparks.randomness = 0.6
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.2
	sparks.gravity = Vector3(0.15, 0.35, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	sparks.mesh = _particle_quad(0.06, Color(1.0, 0.6, 0.2), true)
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	fade.set_color(1, Color(1.0, 0.2, 0.05, 0.0))
	sparks.color_ramp = fade
	sparks.visibility_range_end = 40.0
	return sparks

func _trash_bag(pos: Vector3) -> void:
	var bag := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.6
	bag.mesh = sphere
	bag.material_override = trash_black
	bag.position = pos + Vector3(0, 0.26, 0)
	bag.scale = Vector3(1.0, 0.85, randf_range(0.8, 1.15))
	bag.rotation.y = randf() * TAU
	_props().add_child(bag)

func _bench(pos: Vector3, yaw: float) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation.y = yaw
	_props().add_child(root)
	_add_box_mesh(root, Vector3(0, 0.45, 0), Vector3(1.8, 0.06, 0.5), wood, true)
	_add_box_mesh(root, Vector3(0, 0.8, 0.24), Vector3(1.8, 0.4, 0.05), wood, false)
	for x in [-0.8, 0.8]:
		_add_box_mesh(root, Vector3(x, 0.22, 0), Vector3(0.06, 0.45, 0.45), metal, false)

func _bus_stop(pos: Vector3) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	var shelter_glass := _mat(Color(0.6, 0.75, 0.8, 0.25), 0.05)
	shelter_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_box_mesh(root, Vector3(0, 2.4, 0.4), Vector3(3.6, 0.1, 1.6), metal, false)
	_add_box_mesh(root, Vector3(0, 1.2, 1.15), Vector3(3.6, 2.3, 0.05), shelter_glass, true)
	for x in [-1.75, 1.75]:
		_add_box_mesh(root, Vector3(x, 1.2, 0.4), Vector3(0.08, 2.4, 1.5), metal, false)
	_add_box_mesh(root, Vector3(1.4, 1.3, 1.1), Vector3(1.0, 1.8, 0.08), _glow(Color(0.85, 0.82, 0.7), 1.2), false)
	_add_box_mesh(root, Vector3(-0.4, 0.45, 0.85), Vector3(2.2, 0.06, 0.4), metal, false)

func _build_walls_and_fences() -> void:
	for i in range(5):
		_box(_props(), Vector3(-25.0 + float(i) * 2.0, 0.8, 15.0), Vector3(1.95, 1.6, 0.45), brick, true)
	_fence(Vector3(22, 0, 4), 10.0)
	_fence(Vector3(-22, 0, -5), 8.0)
	_box(_props(), Vector3(4, 0.45, -2), Vector3(2.1, 0.9, 1.2), concrete, true)
	_box(_props(), Vector3(-3, 0.35, 9), Vector3(1.5, 0.7, 1.0), concrete, true)

func _fence(pos: Vector3, length: float) -> void:
	var root := Node3D.new()
	root.position = pos
	_props().add_child(root)
	var count := int(length / 2.0)
	for i in range(count + 1):
		_cylinder(root, Vector3(float(i) * 2.0, 1.1, 0), 0.04, 2.2, metal, true)
	var mesh_mat := _mat(Color(0.5, 0.52, 0.55, 0.55), 0.5, 0.7)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(root, Vector3(length * 0.5, 1.1, 0), Vector3(length, 2.0, 0.02), mesh_mat, false)
	_box(root, Vector3(length * 0.5, 0.12, 0), Vector3(length, 0.05, 0.05), metal, false)
	_box(root, Vector3(length * 0.5, 2.15, 0), Vector3(length, 0.05, 0.05), metal, false)

## Tahliye noktası: barikatlı polis kontrol noktası (merkezi boş, çevresi korunaklı).
func _build_checkpoint() -> void:
	var root := Node3D.new()
	root.name = "PoliceCheckpoint"
	root.position = EXTRACT_POS
	_props().add_child(root)
	for item in [[Vector3(-1.5, 0, -5.4), 0.0], [Vector3(1.5, 0, -5.4), 0.0], [Vector3(4.6, 0, -3.2), 60.0], [Vector3(-4.4, 0, 3.0), -50.0], [Vector3(1.4, 0, 4.9), 0.0]]:
		_jersey_barrier(root, item[0], item[1])
	# Polis aracı ve ambulans.
	var car := _vehicle(root, "police", Vector3(-3.4, 0, -2.6), deg_to_rad(25.0), false)
	_vehicle(root, "patrol", Vector3(-1.0, 0, 6.8), deg_to_rad(-80.0), false)
	for item in [[Vector3(-0.14, 1.74, -0.4), Color(0.2, 0.35, 1.0)], [Vector3(-0.14, 1.74, 0.4), Color(1.0, 0.1, 0.1)]]:
		var light := OmniLight3D.new()
		light.position = item[0]
		light.light_color = item[1]
		light.omni_range = 11.0
		light.light_energy = 3.0
		car.add_child(light)
		_police_lights.append(light)
	# Projektör ve şerit.
	_cylinder(root, Vector3(3.2, 1.4, 2.6), 0.05, 2.8, metal, true)
	_box(root, Vector3(3.2, 2.85, 2.6), Vector3(0.6, 0.4, 0.3), lamp_glow, false)
	var flood := SpotLight3D.new()
	flood.position = Vector3(3.2, 2.9, 2.4)
	flood.rotation_degrees = Vector3(-35, 140, 0)
	flood.light_color = Color(0.95, 0.97, 1.0)
	flood.light_energy = 4.0
	flood.spot_range = 16.0
	flood.spot_angle = 40.0
	root.add_child(flood)
	_box(root, Vector3(3.0, 0.9, -4.6), Vector3(4.0, 0.06, 0.02), tape_yellow, false)
	_box(root, Vector3(-3.2, 0.9, 4.4), Vector3(3.4, 0.06, 0.02), tape_yellow, false)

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
	if _merging:
		# Görüntüsü birleştirilir; dönüş sonradan verilirse (rubble, kol) ayrı ağ kalır.
		_pending_boxes.append([body, size, material])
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
	if _merging and (parent is StaticBody3D or parent == _props()) and (parent as Node3D).is_inside_tree():
		_merge_box((parent as Node3D).global_transform * Transform3D(Basis(), pos), size, material)
		return
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	parent.add_child(mesh_instance)

## Statik kutular malzeme ve 12 m'lik hücre başına tek ağda birleşir: telefonda çizim çağrısı
## sayısı düşer, her hücre yalnızca yakınındaki ışıklarla çizilir.
var _merging := false
var _pending_boxes: Array = []
var _merge := {}

func _merge_box(xform: Transform3D, size: Vector3, material: Material) -> void:
	var cell := Vector2i(floori(xform.origin.x / 12.0), floori(xform.origin.z / 12.0))
	var key := "%d|%d|%d" % [material.get_instance_id(), cell.x, cell.y]
	if not _merge.has(key):
		_merge[key] = [material, PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var entry: Array = _merge[key]
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base: int = (entry[1] as PackedVector3Array).size()
	var out_v: PackedVector3Array = entry[1]
	var out_n: PackedVector3Array = entry[2]
	var out_uv: PackedVector2Array = entry[3]
	var out_i: PackedInt32Array = entry[4]
	for i in range(verts.size()):
		out_v.append(xform * verts[i])
		out_n.append((xform.basis * normals[i]).normalized())
		out_uv.append(uvs[i])
	for i in idx:
		out_i.append(base + i)
	entry[1] = out_v
	entry[2] = out_n
	entry[3] = out_uv
	entry[4] = out_i

func _flush_merge() -> void:
	for item in _pending_boxes:
		var body: StaticBody3D = item[0]
		if is_instance_valid(body) and body.is_inside_tree():
			_merge_box(body.global_transform, item[1], item[2])
	_pending_boxes.clear()
	for key in _merge:
		var entry: Array = _merge[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = entry[1]
		arrays[Mesh.ARRAY_NORMAL] = entry[2]
		arrays[Mesh.ARRAY_TEX_UV] = entry[3]
		arrays[Mesh.ARRAY_INDEX] = entry[4]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = entry[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Merged_%d" % _props().get_child_count()
		_props().add_child(mi)
	_merge.clear()
	_merging = false

func _abandoned_house(pos: Vector3) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	_props().add_child(root)
	# Zemin döşemesi ince: eskiden 24 cm'lik basamak oyuncuyu kapıda durduruyor, içerideki sandığa ulaşılamıyordu.
	_add_box_mesh(root, Vector3(0, 0.03, 0), Vector3(11.0, 0.06, 8.0), concrete, true)
	_add_box_mesh(root, Vector3(0, 1.65, -3.85), Vector3(11.0, 3.3, 0.3), brick, true)
	_add_box_mesh(root, Vector3(-5.35, 1.65, 0), Vector3(0.3, 3.3, 7.7), brick, true)
	_add_box_mesh(root, Vector3(5.35, 1.65, 0), Vector3(0.3, 3.3, 7.7), brick, true)
	_add_box_mesh(root, Vector3(-3.75, 1.65, 3.85), Vector3(3.2, 3.3, 0.3), brick, true)
	_add_box_mesh(root, Vector3(3.75, 1.65, 3.85), Vector3(3.2, 3.3, 0.3), brick, true)
	_add_box_mesh(root, Vector3(0, 3.05, 3.85), Vector3(4.3, 0.5, 0.3), brick, true)
	_add_box_mesh(root, Vector3(0, 1.25, -1.0), Vector3(0.25, 2.5, 4.8), concrete, true)
	_add_box_mesh(root, Vector3(0, 3.35, 0), Vector3(11.4, 0.28, 8.4), concrete, true)
	# Ev içi: kanepe, masa, dolap, barikatlı pencere.
	_add_box_mesh(root, Vector3(-2.7, 0.37, -1.7), Vector3(2.8, 0.85, 1.0), car_colors[1], false)
	_add_box_mesh(root, Vector3(-2.7, 0.87, -2.0), Vector3(2.8, 0.28, 0.35), car_colors[1], false)
	_add_box_mesh(root, Vector3(1.8, 0.44, -1.0), Vector3(1.5, 0.08, 0.9), wood, false)
	for leg_x in [-0.62, 0.62]:
		for leg_z in [-0.32, 0.32]:
			_add_box_mesh(root, Vector3(1.8 + leg_x, 0.22, -1.0 + leg_z), Vector3(0.07, 0.42, 0.07), wood, false)
	_add_box_mesh(root, Vector3(4.35, 1.02, -2.1), Vector3(0.85, 1.9, 0.65), wood, false)
	for board_i in range(3):
		var board := MeshInstance3D.new()
		var board_mesh := BoxMesh.new()
		board_mesh.size = Vector3(1.8, 0.12, 0.10)
		board.mesh = board_mesh
		board.material_override = wood
		board.position = Vector3(-3.5 + board_i * 0.12, 2.0 + board_i * 0.42, 4.02)
		board.rotation.z = -0.18 if board_i % 2 == 0 else 0.18
		root.add_child(board)
	var interior_light := OmniLight3D.new()
	interior_light.position = Vector3(0.0, 2.7, 0.0)
	interior_light.light_color = Color(1.0, 0.58, 0.32)
	interior_light.light_energy = 0.8
	interior_light.omni_range = 6.5
	interior_light.shadow_enabled = false
	root.add_child(interior_light)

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
	for light in _power_lights:
		if is_instance_valid(light):
			light.visible = on
	for s in _searchlights:
		(s["spot"] as Light3D).visible = on
	for row in _power_glow:
		(row[0] as StandardMaterial3D).emission_energy_multiplier = float(row[1]) if on else 0.03
		(row[0] as StandardMaterial3D).albedo_color = row[2] if on else (row[2] as Color).darkened(0.8)
	for piece in ["Building_Medium_2_001", "Building_Large_2", "Building_Small_1"]:
		var m := CityKit.mesh(piece)
		if m == null:
			continue
		for s in range(m.get_surface_count()):
			var mat := m.surface_get_material(s) as StandardMaterial3D
			if mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.contains("lit_interior"):
				mat.emission_energy_multiplier = 0.7 if on else 0.04
	if is_instance_valid(_generator_lamp):
		_generator_lamp.light_color = Color(0.35, 1.0, 0.5) if on else Color(1.0, 0.25, 0.12)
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
		var paint := _mat(Color("#8a5a1d"), 0.5, 0.35)
		_add_box_mesh(root, Vector3(0, 0.95, 0), Vector3(2.7, 1.45, 1.3), paint, true)
		_add_box_mesh(root, Vector3(0, 0.14, 0), Vector3(3.0, 0.24, 1.5), metal, false)
		_add_box_mesh(root, Vector3(0, 1.72, 0), Vector3(2.8, 0.09, 1.4), metal, false)
		for i in range(7):
			_add_box_mesh(root, Vector3(-1.05 + i * 0.17, 0.95, 0.67), Vector3(0.09, 0.95, 0.03), rubber, false)
		_add_box_mesh(root, Vector3(0.75, 1.1, 0.68), Vector3(0.8, 0.6, 0.05), glass, false)
		_add_box_mesh(root, Vector3(0.95, 2.1, -0.3), Vector3(0.16, 0.8, 0.16), metal, false)
		_generator_lamp = OmniLight3D.new()
		_generator_lamp.position = Vector3(0.75, 1.3, 1.1)
		_generator_lamp.omni_range = 5.0
		_generator_lamp.light_energy = 1.6
		_generator_lamp.light_color = Color(0.35, 1.0, 0.5)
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
		body.rotation.x = -1.35
		body.position = Vector3(0, 0.18, 0.6)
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
var _seam_mat: StandardMaterial3D
var _razor: Array[Transform3D] = []
var _bags: Array[Transform3D] = []
## Aynı ağ+malzemeyle tekrar eden küçük parçalar tek çizim çağrısında toplanır: anahtar -> [ağ, malzeme, dönüşümler].
var _batches := {}

func _batch(key: String, size: Vector3, material: Material, xform: Transform3D) -> void:
	if not _batches.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		_batches[key] = [mesh, material, [] as Array[Transform3D]]
	(_batches[key][2] as Array[Transform3D]).append(xform)

## Avlu çizgileri (tek MultiMesh) ve ışığı yansıtan ıslak birikintiler (tek MultiMesh).
func _ground_details() -> void:
	var paint := _mat(Color(0.78, 0.62, 0.12), 0.8)
	var y := GROUND_Y + 0.035
	for i in range(7):
		_paint(Vector3(0.16, 0.012, 1.6), paint, Transform3D(Basis(), Vector3(0, y, 9.2 - i * 3.0)))
	_paint(Vector3(7.6, 0.012, 0.3), paint, Transform3D(Basis(), Vector3(0, y, 10.6)))
	# Komuta binası önünde park yasağı alanı: çerçeve ve çapraz taramalar.
	var c := Vector3(-12.0, y, -10.6)
	_paint(Vector3(6.0, 0.012, 0.16), paint, Transform3D(Basis(), c + Vector3(0, 0, -1.3)))
	_paint(Vector3(6.0, 0.012, 0.16), paint, Transform3D(Basis(), c + Vector3(0, 0, 1.3)))
	_paint(Vector3(0.16, 0.012, 2.76), paint, Transform3D(Basis(), c + Vector3(-3.0, 0, 0)))
	_paint(Vector3(0.16, 0.012, 2.76), paint, Transform3D(Basis(), c + Vector3(3.0, 0, 0)))
	for i in range(6):
		_paint(Vector3(0.16, 0.012, 2.4), paint, Transform3D(Basis(Vector3.UP, 0.75), c + Vector3(-1.9 + i * 0.76, 0, 0)))
	# Birikintiler: koyu, neredeyse ayna gibi düz elipsler; fener ve projektör ışığını parlatır.
	var puddle_mat := _mat(Color(0.07, 0.08, 0.1), 0.12)
	puddle_mat.metallic_specular = 0.9
	var spots := [
		[Vector3(3.2, 0, 4.0), Vector2(1.6, 0.9), 0.3], [Vector3(-7.0, 0, 6.2), Vector2(1.1, 0.7), 1.2],
		[Vector3(6.5, 0, -3.0), Vector2(2.0, 1.0), 2.0], [Vector3(-9.0, 0, -8.8), Vector2(1.3, 0.8), 0.6],
		[Vector3(14.0, 0, 0.5), Vector2(1.7, 1.1), 2.6], [Vector3(-2.8, 0, -12.5), Vector2(1.2, 0.6), 0.1],
		[Vector3(1.5, 0, 16.5), Vector2(2.2, 1.0), 1.5], [Vector3(-10.0, 0, 21.5), Vector2(1.5, 0.8), 0.9],
		[Vector3(9.0, 0, 20.0), Vector2(1.9, 1.2), 2.2], [Vector3(-16.0, 0, -2.0), Vector2(1.0, 0.7), 0.4],
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := PackedVector3Array()
	for j in range(56):
		var a := TAU * j / 56.0
		var radius := 0.87 + 0.11 * sin(a * 5.0) + 0.09 * sin(a * 9.0) + 0.06 * cos(a * 17.0)
		edge.append(Vector3(cos(a), 0, sin(a)) * radius)
	for j in range(edge.size()):
		for v in [Vector3.ZERO, edge[j], edge[(j + 1) % edge.size()]]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(v.x, v.z))
			surface.add_vertex(v)
	surface.generate_tangents()
	puddle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	puddle_mat.normal_enabled = true
	puddle_mat.normal_texture = _noise_texture(0.045, true)
	puddle_mat.normal_scale = 0.055
	mm.mesh = surface.commit()
	mm.instance_count = spots.size()
	for i in range(spots.size()):
		var spot: Array = spots[i]
		var r: Vector2 = spot[1]
		var basis := Basis(Vector3.UP, float(spot[2])).scaled(Vector3(r.x, 1.0, r.y))
		var pos: Vector3 = spot[0]
		mm.set_instance_transform(i, Transform3D(basis, Vector3(pos.x, y + 0.004, pos.z)))
	var puddles := MultiMeshInstance3D.new()
	puddles.name = "Puddles"
	puddles.multimesh = mm
	puddles.material_override = puddle_mat
	puddles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props().add_child(puddles)

func _paint(size: Vector3, material: Material, xform: Transform3D) -> void:
	_batch("ground_paint", Vector3.ONE, material, Transform3D(xform.basis * Basis.from_scale(size), xform.origin))

func entry_points(faction: String) -> Array:
	if is_harbor:
		return HARBOR.SPAWNS[faction]
	return KARAKOL_ENTRIES.get(faction, [])

func _build_karakol() -> void:
	_merging = true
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
	for item in [[Vector3(-0.14, 1.74, -0.4), Color(0.2, 0.35, 1.0)], [Vector3(-0.14, 1.74, 0.4), Color(1.0, 0.1, 0.1)]]:
		var light := OmniLight3D.new()
		light.position = item[0]
		light.light_color = item[1]
		light.omni_range = 10.0
		light.light_energy = 3.0
		police.add_child(light)
		_police_lights.append(light)
	_car(Vector3(25.0, 0, 25.5), 0.3, 0, true)
	_car(Vector3(-26.0, 0, 27.0), -0.2, 3, false)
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
	_ground_details()
	_finish_multimeshes()
	_flush_merge()
	_backdrop_city()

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
	# Panel derzleri (2 m arayla koyu şerit), üst başlık ve kırmızı uyarı lambaları.
	var cap := Vector3(length + 0.1, 0.25, 1.0) if along_x else Vector3(1.0, 0.25, length + 0.1)
	_box(_props(), mid + Vector3(0, WALL_H + 0.12, 0), cap, metal, false)
	if _seam_mat == null:
		_seam_mat = _mat(Color(0.12, 0.12, 0.12), 0.9)
	var count := int(length / 2.0)
	for i in range(1, count):
		var p := a + dir.normalized() * (float(i) * 2.0)
		var rot := Basis() if along_x else Basis(Vector3.UP, PI * 0.5)
		_batch("seam", Vector3(0.05, WALL_H, 0.84), _seam_mat, Transform3D(rot, p + Vector3(0, WALL_H * 0.5, 0)))
	# Dikenli tel halkaları (tek çizim çağrısı için MultiMesh'e toplanır).
	var step := 0.55
	var n := int(length / step)
	for i in range(n):
		var p := a + dir.normalized() * (float(i) * step + 0.2)
		var basis := Basis(Vector3.UP, 0.0 if along_x else PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5)
		_razor.append(Transform3D(basis, p + Vector3(0, WALL_H + 0.5, 0)))
	for i in range(int(length / 6.0)):
		var p := a + dir.normalized() * (float(i) * 6.0 + 3.0)
		var off := Vector3(0, 0, 0.45) if along_x else Vector3(0.45, 0, 0)
		_batch("wall_lamp", Vector3(0.18, 0.18, 0.18), police_red, Transform3D(Basis(), p + Vector3(0, WALL_H - 0.4, 0) + off * signf(-p.z if along_x else -p.x)))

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
	var sign_mat := _glow(Color(0.95, 0.92, 0.85), 1.4)
	_box(props, Vector3(0, 5.9, 12.75), Vector3(4.6, 0.55, 0.06), sign_mat, false)
	var label := Label3D.new()
	label.text = "KARAKOL  •  GİRİŞ YASAK"
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = Color(0.08, 0.08, 0.1)
	label.position = Vector3(0, 5.9, 12.8)
	label.outline_size = 0
	props.add_child(label)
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
	for i in range(9):
		_batch("rung", Vector3(0.5, 0.06, 0.06), metal, Transform3D(Basis(), pos + Vector3(1.45, 0.4 + i * 0.65, 1.45)))
	if not searchlight:
		return
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 8.7, 0)
	root.add_child(pivot)
	_add_box_mesh(pivot, Vector3(0, 0, 0.3), Vector3(0.6, 0.45, 0.7), _lit(_glow(Color(0.95, 0.97, 1.0), 4.0)), false)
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
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(0.55, 0.65, 0.85, 0.06)
	beam.disable_receive_shadows = true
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
	_add_box_mesh(root, Vector3(0, 2.95, 3.64), Vector3(2.6, 0.06, 0.06), _glow(Color(0.2, 1.0, 0.4), 2.0), false)
	var label := Label3D.new()
	label.text = "KOMUTA"
	label.font_size = 72
	label.pixel_size = 0.008
	label.modulate = Color(0.95, 0.95, 0.9)
	label.position = Vector3(0, 3.55, 3.62)
	root.add_child(label)
	# İçeride masa, telsiz rafları ve ekran ışığı.
	_add_box_mesh(root, Vector3(0, 0.45, -1.5), Vector3(3.0, 0.9, 1.0), wood, true)
	_add_box_mesh(root, Vector3(0, 1.15, -1.7), Vector3(1.6, 0.5, 0.06), _glow(Color(0.3, 0.9, 0.6), 1.6), false)
	_add_box_mesh(root, Vector3(-4.6, 1.0, -2.6), Vector3(1.4, 2.0, 0.6), metal, true)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.2, 0)
	lamp.light_color = Color(0.7, 0.9, 1.0)
	lamp.light_energy = 1.0
	lamp.omni_range = 7.0
	root.add_child(lamp)
	_power_lights.append(lamp)
	# Anten direği ve uydu çanağı.
	_cylinder(root, Vector3(4.6, 6.6, -2.4), 0.06, 5.0, metal, false)
	var dish := _cylinder(root, Vector3(-4.0, 4.8, -2.2), 0.7, 0.12, _mat(Color(0.8, 0.8, 0.78), 0.4, 0.3), false)
	dish.rotation_degrees = Vector3(55, 30, 0)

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
	var label := Label3D.new()
	label.text = "KOĞUŞ"
	label.font_size = 64
	label.pixel_size = 0.008
	label.position = Vector3(2.5, 3.2, 3.25)
	root.add_child(label)

## Yarım daire kum torbası mevzisi; torbalar tek MultiMesh'te, çarpışma basit kutularda.
func _sandbag_nest(center: Vector3, yaw_deg: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	cover_points.append(center)
	for i in range(9):
		var a := lerpf(-1.15, 1.15, float(i) / 8.0)
		var local := Vector3(sin(a) * 2.2, 0, cos(a) * 2.2)
		var world := center + local.rotated(Vector3.UP, yaw)
		var face := yaw + a
		for row in range(3):
			var jitter := 0.08 * float((i + row) % 3 - 1)
			var t := Transform3D(Basis(Vector3.UP, face + jitter), world + Vector3(0, 0.17 + row * 0.3, 0))
			_bags.append(t)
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
	var rib := _mat(color.darkened(0.35), 0.6, 0.45)
	var key := "rib_%s" % color.to_html()
	for i in range(12):
		for side in [1.23, -1.23]:
			var local := Transform3D(Basis(), Vector3(-2.75 + i * 0.5, 1.3, side))
			_batch(key, Vector3(0.08, 2.4, 0.03), rib, root.transform * local)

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
	var light := SpotLight3D.new()
	light.position = Vector3(0, 6.9, 0)
	light.rotation_degrees = rot
	light.light_color = Color(1.0, 0.86, 0.66)
	light.light_energy = 4.5
	light.spot_range = 18.0
	light.spot_angle = 48.0
	light.spot_attenuation = 1.2
	root.add_child(light)
	_power_lights.append(light)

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

func _finish_multimeshes() -> void:
	for key in _batches:
		var entry: Array = _batches[key]
		_multimesh(entry[0], entry[1], entry[2])
	var torus := TorusMesh.new()
	torus.inner_radius = 0.2
	torus.outer_radius = 0.26
	torus.rings = 10
	torus.ring_segments = 4
	_multimesh(torus, _mat(Color(0.55, 0.57, 0.6), 0.35, 0.8), _razor)
	var bag := BoxMesh.new()
	bag.size = Vector3(0.78, 0.3, 0.44)
	var cloth := _mat(Color(0.47, 0.42, 0.3), 0.95)
	_texture_material(cloth, 1.2, 0.4)
	_multimesh(bag, cloth, _bags)

func _multimesh(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props().add_child(node)

## Sınır duvarlarının ötesinde şehir silueti (çarpışmasız, yalnızca görüntü).
func _backdrop_city() -> void:
	var props := _props()
	for item in [["Building_Large_2", Vector3(-24, 0, -44), 0.0], ["Building_Medium_2_001", Vector3(-4, 0, -42), 0.0], ["Building_Large_2", Vector3(16, 0, -45), 0.0], ["Building_Small_1", Vector3(32, 0, -42), 0.0],
			["Building_Medium_2_001", Vector3(-22, 0, 42), 180.0], ["Building_Large_2", Vector3(2, 0, 43), 180.0], ["Building_Medium_2_001", Vector3(24, 0, 42), 180.0]]:
		var node := CityKit.place(props, item[0], item[1], item[2], 140.0)
		node.name = "Building_Backdrop_%d" % props.get_child_count()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for piece in ["Building_Medium_2_001", "Building_Large_2", "Building_Small_1"]:
		var m := CityKit.mesh(piece)
		if m == null:
			continue
		for s in range(m.get_surface_count()):
			var mat := m.surface_get_material(s) as StandardMaterial3D
			if mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.contains("lit_interior"):
				mat.emission_enabled = true
				mat.emission_texture = mat.albedo_texture
				mat.emission = Color(1.0, 0.72, 0.42)
				mat.emission_energy_multiplier = 0.7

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
	var facing := 0.0
	player.global_position = pos
	if side == "defense" and not is_harbor:
		facing = PI
	player.rotation.y = facing
	if "yaw" in player:
		player.set("yaw", facing)
	_spawn_allies(side, pos, facing)
	if NetworkManager.in_match:
		NetworkManager.prepare_round(pos, facing)

## Oyuncunun tarafından müttefik timi: SAVUNMA 2 nöbetçi, TAARRUZ 3 kişilik hücum timi.
func _spawn_allies(side: String, pos: Vector3, facing: float) -> void:
	var names := ["NÖBETÇİ ALİ", "ÇAVUŞ ZEYNEP"] if side == "defense" else ["REİS", "KARTAL", "DEMİRCİ"]
	var count := maxi(0,4 - NetworkManager.roster.size()) if NetworkManager.in_match else names.size()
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
	if is_harbor:
		return p.z <= 12.0
	return absf(p.x) < 22.4 and p.z > -20.4 and p.z < 12.4

func route(from: Vector3, to: Vector3) -> Vector3:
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
