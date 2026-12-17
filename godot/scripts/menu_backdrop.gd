extends Node3D
## Ana menü arka planı: sade ve karanlık Arınma gecesi sokağı. Tek odak noktası var: arkada
## yanıp sönen kırmızı-mavi polis ışığı ve ön planda seçili karakter. Kamera yavaşça süzülür.

const LAMP_SCALE := 5.6

var character := "leader"
var _cam: Camera3D
var _red: OmniLight3D
var _blue: OmniLight3D
var _bar_red: StandardMaterial3D
var _bar_blue: StandardMaterial3D
var _time := 0.0
var _hero: Node3D

func _ready() -> void:
	_build_environment()
	_build_street()
	_build_people()
	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_cam.make_current()
	_update_camera()

func _process(delta: float) -> void:
	_time += delta
	_update_camera()
	# Polis tepe lambası: kırmızı ve mavi sırayla çakar.
	var phase := fmod(_time * 1.6, 1.0)
	var red_on := phase < 0.5 and fmod(_time * 9.0, 1.0) < 0.6
	var blue_on := phase >= 0.5 and fmod(_time * 9.0, 1.0) < 0.6
	if is_instance_valid(_red):
		_red.light_energy = 5.0 if red_on else 0.0
		_blue.light_energy = 5.0 if blue_on else 0.0
		_bar_red.emission_energy_multiplier = 6.0 if red_on else 0.3
		_bar_blue.emission_energy_multiplier = 6.0 if blue_on else 0.3

func _update_camera() -> void:
	if _cam == null:
		return
	var sway := sin(_time * 0.12)
	_cam.position = Vector3(-2.6 + sway * 0.6, 1.5 + sin(_time * 0.2) * 0.08, 5.4)
	_cam.look_at(Vector3(-2.0 + sway * 0.3, 1.3, 0.0), Vector3.UP)

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.01, 0.015, 0.04)
	sky_mat.sky_horizon_color = Color(0.2, 0.08, 0.08)
	sky_mat.ground_horizon_color = Color(0.1, 0.05, 0.05)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.25, 0.38)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.07, 0.1)
	env.fog_density = 0.06
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-40, 150, 0)
	moon.light_color = Color(0.5, 0.6, 0.85)
	moon.light_energy = 0.3
	add_child(moon)

func _build_street() -> void:
	var tiles: Array[Transform3D] = []
	for i in range(8):
		tiles.append(CityKit.xform(Vector3(-21.0 + i * 6.0, 0, -6.0)))
	CityKit.tile(self, "Street_4Lane", tiles)
	var walk: Array[Transform3D] = []
	for ix in range(16):
		for iz in range(3):
			walk.append(CityKit.xform(Vector3(-22.5 + ix * 3.0, 0, 4.5 + iz * 3.0)))
	CityKit.tile(self, "Sidewalk_Straight_3m", walk)
	for item in [["Building_Large_2", Vector3(-12, 0, -16.5)], ["Building_Medium_2_001", Vector3(8, 0, -16.6)], ["Building_Small_1", Vector3(24, 0, -18.0)]]:
		var b := CityKit.place(self, item[0], item[1], 0.0, 200.0)
		for s in range(b.mesh.get_surface_count()):
			var mat := b.mesh.surface_get_material(s) as StandardMaterial3D
			if mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.contains("lit_interior"):
				mat.emission_enabled = true
				mat.emission_texture = mat.albedo_texture
				mat.emission = Color(1.0, 0.72, 0.42)
				mat.emission_energy_multiplier = 0.25
	_lamp(Vector3(-7.0, 0, -1.2))
	_police_lights(Vector3(4.5, 0.0, -6.5))

func _police_lights(pos: Vector3) -> void:
	# Uzakta park etmiş polis aracının yalnız tepe lambası seçilir; gerisi karanlıkta kalır.
	var bar := Node3D.new()
	bar.position = pos + Vector3(0, 1.55, 0)
	add_child(bar)
	_bar_red = StandardMaterial3D.new()
	_bar_red.albedo_color = Color(0.3, 0.02, 0.02)
	_bar_red.emission_enabled = true
	_bar_red.emission = Color(1.0, 0.08, 0.08)
	_bar_blue = StandardMaterial3D.new()
	_bar_blue.albedo_color = Color(0.02, 0.04, 0.3)
	_bar_blue.emission_enabled = true
	_bar_blue.emission = Color(0.15, 0.35, 1.0)
	for side in [[-0.35, _bar_red], [0.35, _bar_blue]]:
		var piece := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.6, 0.14, 0.3)
		piece.mesh = box
		piece.material_override = side[1]
		bar.add_child(piece)
		piece.position.x = side[0]
	_red = OmniLight3D.new()
	_red.light_color = Color(1.0, 0.12, 0.1)
	_red.omni_range = 14.0
	bar.add_child(_red)
	_red.position = Vector3(-0.6, 0.4, 0.4)
	_blue = OmniLight3D.new()
	_blue.light_color = Color(0.2, 0.4, 1.0)
	_blue.omni_range = 14.0
	bar.add_child(_blue)
	_blue.position = Vector3(0.6, 0.4, 0.4)
	var car := (load("res://assets/vehicles/k-car-sedan.glb") as PackedScene).instantiate() as Node3D
	car.scale = Vector3.ONE * 1.6
	car.position = pos + Vector3(0, 0.48, 0)
	car.rotation_degrees.y = 90.0
	add_child(car)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.065)
	dark.roughness = 0.5
	dark.metallic = 0.4
	for node in car.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = dark

func _soft_dot() -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	return tex

func _lamp(pos: Vector3) -> void:
	var model := (load("res://assets/street/Streetlight_Single.fbx") as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * LAMP_SCALE
	model.position = pos
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i in range(mesh.mesh.get_surface_count()):
			var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			var n := src.resource_name.to_lower()
			if n.begins_with("light") or n.begins_with("glass"):
				m.emission_enabled = true
				m.emission = Color(1.0, 0.78, 0.45)
				m.emission_energy_multiplier = 4.0
			else:
				m.albedo_color = src.albedo_color.darkened(0.45)
				m.metallic = 0.6
				m.roughness = 0.45
			mesh.set_surface_override_material(i, m)
	var spot := SpotLight3D.new()
	spot.position = pos + Vector3(0, LAMP_SCALE, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.light_color = Color(1.0, 0.72, 0.42)
	spot.light_energy = 3.5
	spot.spot_range = 13.0
	spot.spot_angle = 60.0
	add_child(spot)

func _build_people() -> void:
	refresh_hero()
	var key := SpotLight3D.new()
	key.position = Vector3(-3.5, 2.6, 4.0)
	key.light_color = Color(1.0, 0.82, 0.65)
	key.light_energy = 2.4
	key.spot_range = 10.0
	key.spot_angle = 28.0
	add_child(key)
	key.look_at(Vector3(0.2, 1.1, 1.0), Vector3.UP)
	var rim := SpotLight3D.new()
	rim.position = Vector3(2.5, 3.2, -1.5)
	rim.light_color = Color(0.45, 0.6, 1.0)
	rim.light_energy = 4.0
	rim.spot_range = 9.0
	rim.spot_angle = 30.0
	add_child(rim)
	rim.look_at(Vector3(0.2, 1.2, 1.0), Vector3.UP)

## Menüde seçilen karakter değişince ön plandaki modeli yeniler.
func refresh_hero() -> void:
	if is_instance_valid(_hero):
		_hero.queue_free()
	_hero = _human("survivor" if character != "vanguard" else "swat", "shotgun", -2, Vector3(0.2, 0, 1.0), 155.0)
	if _hero.get("anim") != null:
		_hero.anim.play("Idle_Gun")

func _human(model: String, weapon: String, mask: int, pos: Vector3, yaw: float) -> Node3D:
	var h := Node3D.new()
	h.set_script(load("res://scripts/human_model.gd"))
	h.set("model", model)
	h.set("weapon", weapon)
	h.set("mask_style", mask)
	h.position = pos
	h.rotation_degrees.y = yaw
	add_child(h)
	return h
