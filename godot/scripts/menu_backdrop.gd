extends Node3D
## Ana menü arka planı: Arınma gecesi sokağı, seçili karakter ön planda, arkada maskeli çete,
## yanan araç ve sokak lambaları. Kamera yavaşça süzülür.

const LAMP_SCALE := 5.6

var character := "leader"
var _cam: Camera3D
var _fire: OmniLight3D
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
	if is_instance_valid(_fire):
		_fire.light_energy = 3.2 + sin(_time * 13.0) * 0.6 + sin(_time * 7.1) * 0.4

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
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.07, 0.1)
	env.fog_density = 0.045
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-40, 150, 0)
	moon.light_color = Color(0.5, 0.6, 0.85)
	moon.light_energy = 0.5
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
				mat.emission_energy_multiplier = 0.7
	for x in [-7.0, 5.5]:
		_lamp(Vector3(x, 0, -1.2))
	# Yanan araç.
	var car := (load("res://assets/vehicles/k-car-sedan.glb") as PackedScene).instantiate() as Node3D
	car.scale = Vector3.ONE * 1.6
	car.position = Vector3(3.5, 0.48, -5.5)
	car.rotation_degrees.y = 70.0
	add_child(car)
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.09, 0.08, 0.075)
		dark.roughness = 1.0
		mesh.material_override = dark
	_fire = OmniLight3D.new()
	_fire.position = Vector3(3.5, 1.6, -5.0)
	_fire.light_color = Color(1.0, 0.45, 0.12)
	_fire.omni_range = 12.0
	_fire.light_energy = 3.2
	add_child(_fire)
	var flames := CPUParticles3D.new()
	flames.position = Vector3(3.5, 1.75, -5.5)
	flames.amount = 40
	flames.lifetime = 0.9
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(1.2, 0.1, 0.6)
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.gravity = Vector3(0, 2.5, 0)
	flames.initial_velocity_min = 0.6
	flames.initial_velocity_max = 1.4
	flames.scale_amount_min = 0.5
	flames.scale_amount_max = 1.1
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flame_mat.vertex_color_use_as_albedo = true
	flame_mat.albedo_texture = _soft_dot()
	quad.material = flame_mat
	flames.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	ramp.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	flames.color_ramp = ramp
	add_child(flames)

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
	spot.light_energy = 6.0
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
	var poses := [[Vector3(1.7, 0, -2.2), 200.0, "Idle_Sword"], [Vector3(3.0, 0, -3.1), 215.0, "Idle_Sword"], [Vector3(-1.0, 0, -3.4), 175.0, "Idle_Gun"]]
	var i := 0
	for p in poses:
		var raider := _human("raider_punk" if i == 0 else ("raider_worker" if i == 1 else "raider_casual"), "bat" if p[2] == "Idle_Sword" else "pistol", i % 5, p[0], p[1])
		raider.anim.play(p[2])
		raider.anim.seek(float(i) * 0.7, true)
		i += 1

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
