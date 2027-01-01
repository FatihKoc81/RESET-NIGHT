extends SubViewportContainer
## 3B vitrin: oyundaki gerçek modeller (karakter, silah, araç) stüdyo ışığında durur; parmakla çevrilir.

const HUMAN_MODEL := preload("res://scripts/human_model.gd")
var _view: SubViewport
var _pivot: Node3D
var _camera: Camera3D
var _turn := 0.0
var _goal := 0.0
var _spin := 0.0
var _held := false
var _item: Node3D
var _table: Node3D
var _reach := 0.0
var _fill := 0.6
var _lift := 0.0
var _low := 0.0
var _key: DirectionalLight3D
var _air: Environment

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.own_world_3d = true
	var quality := preload("res://scripts/graphics_quality.gd")
	quality.configure_viewport(_view, quality.quality())
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var dome := ProceduralSkyMaterial.new()
	dome.sky_top_color = Color(0.40, 0.43, 0.50)
	dome.sky_horizon_color = Color(0.15, 0.15, 0.17)
	dome.ground_bottom_color = Color(0.05, 0.04, 0.04)
	dome.ground_horizon_color = Color(0.2, 0.15, 0.14)
	dome.sun_angle_max = 0.0
	sky.sky_material = dome
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.15
	env.environment = e
	_air = e
	_view.add_child(env)
	_key = _sun(Vector3(-34, 38, 0), Color(1.0, 0.9, 0.78), 1.35)
	_sun(Vector3(-8, 214, 0), Color(1.0, 0.36, 0.24), 0.9)
	_sun(Vector3(-14, 138, 0), Color(0.6, 0.72, 1.0), 1.1)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_camera = Camera3D.new()
	_camera.fov = 26.0
	_view.add_child(_camera)
	gui_input.connect(_drag)
	resized.connect(_fit)

func _sun(angle: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angle
	lamp.light_color = color
	lamp.light_energy = energy
	_view.add_child(lamp)
	return lamp

func _swap(node: Node3D) -> void:
	if is_instance_valid(_item):
		_item.queue_free()
	_item = node
	_pivot.add_child(node)

func person(model: String, weapon: String, outfit := "plain", start := -0.45) -> void:
	var body := Node3D.new()
	body.set_script(HUMAN_MODEL)
	body.set("model", model)
	body.set("weapon", weapon)
	body.set("outfit", outfit)
	body.rotation.y = PI
	_swap(body)
	_goal = start
	_turn = start
	_spin = 0.0
	_reach = 0.0
	_camera.position = Vector3(0, 1.03, 4.4)
	_camera.rotation_degrees = Vector3(-2.2, 0, 0)
	_podium(0.62, 0.0)

func gun(model: String) -> void:
	# Kara çelik kara kalsın: silaha daha az ışık.
	_key.light_energy = 0.8
	_key.light_color = Color(0.94, 0.97, 1.0)
	_air.ambient_light_energy = 0.46
	_air.tonemap_exposure = 1.22
	_halo()
	var holder := Node3D.new()
	var body := (load(HUMAN_MODEL.WEAPONS[model]) as PackedScene).instantiate() as Node3D
	holder.add_child(body)
	body.rotation.y = -PI / 2
	if model in ["pistol","kartal50"]:
		body.rotation = Vector3(0, -PI / 2, 0)
		holder.rotation.z = -0.52
	elif model == "bat":
		body.rotation = Vector3(0, 0, -PI / 2 + 0.12)
	_swap(holder)
	_lift = 0.0
	_frame(holder, 0.92)
	_goal = 0.42
	_turn = 1.5
	_spin = 0.12

## Silahın arkasında yumuşak ışık: kara namlu kara zeminde kaybolmaz.
func _halo() -> void:
	if _view.has_node("Hale"):
		return
	var renk := Gradient.new()
	renk.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	renk.colors = PackedColorArray([Color(0.50, 0.53, 0.60, 0.62), Color(0.34, 0.33, 0.38, 0.30), Color(0.2, 0.18, 0.2, 0.0)])
	var doku := GradientTexture2D.new()
	doku.gradient = renk
	doku.fill = GradientTexture2D.FILL_RADIAL
	doku.fill_from = Vector2(0.5, 0.5)
	doku.fill_to = Vector2(0.98, 0.5)
	doku.width = 128
	doku.height = 128
	var boya := StandardMaterial3D.new()
	boya.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	boya.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	boya.albedo_texture = doku
	var kare := QuadMesh.new()
	kare.size = Vector2(3.4, 1.9)
	kare.material = boya
	var hale := MeshInstance3D.new()
	hale.name = "Hale"
	hale.mesh = kare
	hale.position = Vector3(0, 0, -1.4)
	_view.add_child(hale)

func car(model: String) -> void:
	var body := (load("res://assets/gercek/araclar/%s.glb" % model) as PackedScene).instantiate() as Node3D
	_swap(body)
	_lift = 0.2
	_frame(body, 0.86)
	_podium(_reach * 0.56, _low)
	_goal = 0.7
	_turn = 2.2
	_spin = 0.16

## Modeli kutusuna göre ortalar.
func _frame(node: Node3D, fill: float) -> void:
	var box := AABB()
	var first := true
	for part in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		var local := _pivot.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	node.position -= box.get_center()
	_low = -box.size.y * 0.5
	_reach = maxf(box.size.x, box.size.z)
	_fill = fill
	_fit()

## Kamerayı modelin tamamı sığacak uzaklığa koyar; kutu boyu değişince yeniden.
func _fit() -> void:
	if _reach <= 0.0:
		return
	var aspect := size.x / size.y if size.x > 1.0 and size.y > 1.0 else 1.4
	var away := _reach * 0.5 / (tan(deg_to_rad(_camera.fov * 0.5)) * _fill * minf(aspect, 1.6)) + _reach * 0.3
	_camera.position = Vector3(0, away * _lift, away)
	_camera.look_at(Vector3(0, _low * 0.25 * signf(_lift), 0), Vector3.UP)

## Sahnenin döner tablası: koyu çelik, kenarında kızıl ışık.
func _podium(radius: float, y: float) -> void:
	if is_instance_valid(_table):
		_table.queue_free()
	_table = Node3D.new()
	_table.position.y = y
	_view.add_child(_table)
	var plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius * 1.03
	disc.height = radius * 0.06
	disc.radial_segments = 64
	disc.rings = 0
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.07, 0.075, 0.085)
	steel.metallic = 0.7
	steel.roughness = 0.42
	disc.material = steel
	plate.mesh = disc
	plate.position.y = -radius * 0.031
	_table.add_child(plate)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = radius * 0.985
	ring.outer_radius = radius * 1.01
	ring.rings = 64
	ring.ring_segments = 6
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.2, 0.11)
	ring.material = glow
	rim.mesh = ring
	_table.add_child(rim)

func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
	elif event is InputEventMouseMotion and _held:
		_goal += event.relative.x * 0.011
		_spin = 0.0

func _process(delta: float) -> void:
	if not _held:
		_goal += _spin * delta
	_turn = lerp_angle(_turn, _goal, minf(1.0, delta * 7.0))
	_pivot.rotation.y = _turn
