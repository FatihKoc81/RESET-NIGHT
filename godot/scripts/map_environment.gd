extends Node3D
## RESET NIGHT — Bölüm 1 haritası "Kestane Sokağı": gerçek dokulu şehir binaları (Quaternius
## Downtown City MegaKit, CC0), 4 şeritli cadde, kaldırım meydanı, polis kontrol noktası,
## yanan araçlar ve Arınma gecesi aydınlatması. Oynanış koordinatları (sandıklar, tahliye
## noktası, sınırlar) game_director.gd ve doğrulama betiğiyle aynıdır.

const LOOT_SCENE := preload("res://scenes/interactables/LootContainer3D.tscn")
const DIRECTOR_SCRIPT := preload("res://scripts/game_director.gd")
const EXTRACT_POS := Vector3(-29.0, 0.0, -3.0)
const GROUND_Y := -0.05
const VEHICLE_SCALE := 1.6
const LAMP_SCALE := 5.6
const CAR_MODELS := ["k-car-sedan", "k-car-suv", "k-car-hatchback-sports", "k-car-van", "k-car-taxi", "k-car-truck", "k-car-sedan"]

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
	_make_materials()
	_build_ground()
	_build_buildings()
	_build_street_props()
	_build_walls_and_fences()
	_build_checkpoint()
	_build_loot_containers()
	_build_boundary()
	_apply_mobile_visibility_ranges()
	_start_director()

func _process(delta: float) -> void:
	_time += delta
	# Polis tepe lambaları ve yangın titremesi.
	for i in range(_police_lights.size()):
		var light := _police_lights[i]
		if is_instance_valid(light):
			var phase := fmod(_time * 2.6 + float(i) * 0.5, 1.0)
			light.light_energy = 3.2 if phase < 0.5 else 0.15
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
	lamp_glow = _glow(Color(1.0, 0.78, 0.5), 3.4)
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
	# Ana cadde: 4 şerit + iki kaldırım (parça 6 m boy, 18 m en), x boyunca.
	var avenue: Array = []
	for i in range(12):
		avenue.append(CityKit.xform(Vector3(-33.0 + float(i) * 6.0, 0.0, -7.0)))
	CityKit.tile(tiles, "Street_4Lane", avenue)
	# Güney meydanı ve kuzey bina önü: 3 m kaldırım karoları.
	var plaza: Array = []
	for ix in range(24):
		for iz in range(6):
			plaza.append(CityKit.xform(Vector3(-34.5 + float(ix) * 3.0, 0.0, 3.5 + float(iz) * 3.0)))
	for ix in range(24):
		plaza.append(CityKit.xform(Vector3(-34.5 + float(ix) * 3.0, 0.0, -17.5)))
		plaza.append(CityKit.xform(Vector3(-34.5 + float(ix) * 3.0, 0.0, -20.5)))
	CityKit.tile(tiles, "Sidewalk_Straight_3m", plaza)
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
	# Kapak, mazgal, yaya geçidi.
	for pos in [Vector3(-14, 0, -7.5), Vector3(8, 0, -4.5), Vector3(22, 0, -9.5)]:
		CityKit.place(_props(), "Prop_ManholeCover", pos + Vector3(0, -0.14, 0), randf() * 90.0)
	for pos in [Vector3(-20, 0, -1.4), Vector3(4, 0, -1.4), Vector3(16, 0, -12.6)]:
		CityKit.place(_props(), "Prop_Drain", pos + Vector3(0, -0.14, 0), 0.0 if pos.z > -7.0 else 180.0)
	# Çatlaklar/kan lekeleri: koyu düz yamalar.
	var stain := _mat(Color(0.12, 0.015, 0.02, 0.85), 0.25)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for pos in [Vector3(3, 0, -6), Vector3(-9, 0, 8), Vector3(18, 0, -3), Vector3(-24, 0, -10)]:
		var patch := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(randf_range(0.8, 1.6), randf_range(0.6, 1.2))
		patch.mesh = plane
		patch.material_override = stain
		patch.position = pos + Vector3(0, -0.13 if pos.z < -1.0 else 0.012, 0)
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
	car.rotation.y = PI * 0.5
	car.scale = Vector3.ONE * VEHICLE_SCALE
	car.position.y = 0.3 * VEHICLE_SCALE
	root.add_child(car)
	var box := AABB()
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		box = box.merge(mesh.get_aabb())
		mesh.visibility_range_end = 90.0
		for i in range(mesh.get_surface_override_material_count()):
			var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			m.vertex_color_use_as_albedo = false
			if burning:
				m.albedo_color = Color(0.11, 0.1, 0.09)
				m.roughness = 1.0
			else:
				# Gece ıslak boya: hafif metalik parlama, renkler bir ton koyu.
				m.albedo_color = Color(0.78, 0.78, 0.82)
				m.roughness = 0.32
				m.metallic = 0.35
				m.metallic_specular = 0.7
			mesh.set_surface_override_material(i, m)
	# Model yerelinde uzunluk Z'de; kökte X'te.
	var size := Vector3(box.size.z, box.size.y, box.size.x) * VEHICLE_SCALE
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x * 0.96, size.y * 0.8, size.z * 0.92)
	shape.shape = bs
	shape.position = Vector3(0, size.y * 0.45, 0)
	root.add_child(shape)
	if not burning:
		for z in [-0.55, 0.55]:
			_add_box_mesh(root, Vector3(-size.x * 0.5 + 0.02, 0.85, z * size.z * 0.9), Vector3(0.05, 0.1, 0.26), tail_glow, false)
	return root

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
	var car := _vehicle(root, "k-car-police", Vector3(-3.4, 0, -2.6), deg_to_rad(25.0), false)
	_vehicle(root, "k-car-ambulance", Vector3(-1.0, 0, 6.8), deg_to_rad(-80.0), false)
	for item in [[Vector3(0.0, 2.3, -0.4), Color(0.2, 0.35, 1.0)], [Vector3(0.0, 2.3, 0.4), Color(1.0, 0.1, 0.1)]]:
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
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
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
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		shape_node.position = pos
		parent.add_child(shape_node)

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
	_spawn_loot(Vector3(27.5, 0.06, -22.0), "Terk edilmiş evdeki erzak")
	_spawn_loot(Vector3(14.0, 0.0, 2.0), "Araç bagajı")
	_spawn_loot(Vector3(-17.0, 0.0, 10.0), "Malzeme dolabı")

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
