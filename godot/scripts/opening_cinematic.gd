extends Control
## Açılış sinematiği (oyun açılınca): stüdyo logosu → helikopterli, patlamalı gece şehri →
## acil durum haber yayını (sahibin sabit anonsu) → Bölüm 1 tanıtımı → ana menü.
## Her an ATLA ile ya da ekrana dokunarak geçilebilir.

const MENU_SCENE := "res://scenes/ui/MainMenu3D.tscn"
const FONTS := preload("res://scripts/ui_fonts.gd")
## SABİT AÇILIŞ ANONSU — sahip onaylı; dosyayı değiştirme. Ayrıntı: assets/audio/README.md
const ACILIS_ANONSU_PATH := "res://assets/audio/acilis_anonsu.wav"
const ANCHOR_IMAGE := "res://assets/ui/menu/anchor.jpg"

const LOGO_END := 3.4
const CITY_END := 10.5
const NEWS_END := 27.6
const CARD_END := 31.5

var _t := 0.0
var _done := false
var _world: SubViewportContainer
var _viewport: SubViewport
var _camera: Camera3D
var _helis: Array = []
var _fires: Array = []
var _blasts: Array = []
var _next_blast := 4.6
var _logo: Control
var _city_caption: Label
var _news: Control
var _card: Control
var _fade: ColorRect
var _ticker: Label
var _anons: AudioStreamPlayer
var _heli_sound: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _roof_spots: Array = []

func _ready() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 2026
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_build_world()
	_build_logo()
	_build_city_caption()
	_build_news()
	_build_card()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	var skip := Button.new()
	skip.text = "ATLA  ›"
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -150.0
	skip.offset_right = -20.0
	skip.offset_top = 16.0
	skip.offset_bottom = 58.0
	skip.add_theme_font_size_override("font_size", 20)
	skip.pressed.connect(_finish)
	add_child(skip)
	_sfx("logo_hit", -2.0)

func _sfx(sound: String, volume_db := 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound, volume_db, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if _t < 1.0:
		return
	if (event is InputEventScreenTouch and event.pressed) or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(_anons):
		_anons.stop()
	get_tree().change_scene_to_file(MENU_SCENE)

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_animate_world(delta)
	# Logo
	_logo.modulate.a = _window(_t, 0.2, LOGO_END, 0.5)
	var city_alpha := _window(_t, LOGO_END, CITY_END, 0.7)
	var card_alpha := _window(_t, NEWS_END, CARD_END, 0.6)
	_world.visible = _t > LOGO_END - 0.3
	_city_caption.modulate.a = _window(_t, LOGO_END + 1.5, CITY_END - 0.3, 0.6)
	_news.visible = _t > CITY_END - 0.4 and _t < NEWS_END + 0.6
	_news.modulate.a = _window(_t, CITY_END, NEWS_END, 0.5)
	_card.modulate.a = card_alpha
	# Haber yayınında 3B şehir sağdaki "canlı görüntü" kutusuna küçülür.
	if _t >= CITY_END and _t < NEWS_END:
		_place_world_in_tv()
	else:
		_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color.a = 1.0 - maxf(maxf(_logo.modulate.a, city_alpha), maxf(_news.modulate.a, card_alpha))
	if _t >= CITY_END and not is_instance_valid(_anons):
		_start_anons()
	if is_instance_valid(_ticker):
		_ticker.position.x -= 90.0 * delta
		if _ticker.position.x < -_ticker.size.x:
			_ticker.position.x = size.x
	if is_instance_valid(_heli_sound):
		_heli_sound.volume_db = lerpf(-60.0, -14.0, city_alpha) if _t < CITY_END + 1.0 else -40.0
	if _t >= CARD_END:
		_finish()

func _window(t: float, a: float, b: float, fade: float) -> float:
	if t < a or t > b:
		return 0.0
	return clampf(minf((t - a) / fade, (b - t) / fade), 0.0, 1.0)

# ------------------------------------------------------------------ 3B şehir

func _build_world() -> void:
	_world = SubViewportContainer.new()
	_world.stretch = true
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world.visible = false
	add_child(_world)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_world.add_child(_viewport)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# Gökyüzü: tepede koyu lacivert, ufukta yangınların kızıllığı.
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.01, 0.015, 0.04)
	sky_mat.sky_horizon_color = Color(0.32, 0.1, 0.06)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.0, 0.0, 0.0)
	sky_mat.ground_horizon_color = Color(0.2, 0.06, 0.04)
	sky_mat.sun_angle_max = 0.0
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.16, 0.2, 0.32)
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color(0.09, 0.05, 0.06)
	e.fog_density = 0.0065
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_viewport.add_child(env)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-35, -40, 0)
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.35
	_viewport.add_child(moon)
	_build_skyline()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.03, 0.03, 0.04)
	gm.roughness = 0.35
	ground.material_override = gm
	_viewport.add_child(ground)
	for spot in _roof_spots:
		_fires.append(_fire(spot))
	var moon_mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 14.0
	sphere.height = 28.0
	moon_mesh.mesh = sphere
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.85, 0.9, 1.0)
	moon_mat.disable_fog = true
	moon_mesh.material_override = moon_mat
	moon_mesh.position = Vector3(120, 170, -520)
	_viewport.add_child(moon_mesh)
	for i in range(3):
		_helis.append(_helicopter(i))
	_camera = Camera3D.new()
	_camera.fov = 55.0
	_camera.far = 900.0
	_viewport.add_child(_camera)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		_heli_sound = sfx.loop("heli", self, -60.0)

## Gökdelenler tek bir MultiMesh: pencereleri gölgelendirici rastgele yakar (tek çizim çağrısı).
func _build_skyline() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back;
varying vec3 wpos;
varying vec3 nrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 cell = abs(nrm.x) > 0.5 ? wpos.zy : wpos.xy;
	vec2 g = cell / vec2(3.2, 3.6);
	vec2 id = floor(g);
	vec2 f = fract(g);
	float win = step(0.22, f.x) * step(f.x, 0.78) * step(0.25, f.y) * step(f.y, 0.75);
	float lit = step(0.8, h(id + floor(wpos.xz * 0.05)));
	float top = step(abs(nrm.y), 0.5);
	vec3 base = vec3(0.035, 0.04, 0.055);
	ALBEDO = base;
	ROUGHNESS = 0.8;
	EMISSION = vec3(1.0, 0.72, 0.42) * win * lit * top * (0.6 + 0.6 * h(id * 3.1));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = 170
	var i := 0
	for row in range(10):
		for col in range(17):
			var x := -170.0 + col * 20.0 + _rng.randf_range(-5, 5)
			var z := -60.0 - row * 22.0 + _rng.randf_range(-6, 6)
			var w := _rng.randf_range(9, 16)
			var d := _rng.randf_range(9, 16)
			var ht := _rng.randf_range(14, 48) * (1.0 + row * 0.08)
			if absf(x) < 14.0 and row < 3:
				ht *= 0.4
			if (row == 2 or row == 5 or row == 8) and (col == 4 or col == 11):
				_roof_spots.append(Vector3(x, ht, z))
			var basis := Basis().scaled(Vector3(w, ht, d))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(x, ht * 0.5, z)))
			i += 1
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(inst)

func _fire(pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	_viewport.add_child(root)
	var flames := _particles(60, 1.1, Vector3(0, 6, 0), 3.5, Color(1.0, 0.55, 0.15), Color(0.6, 0.08, 0.0, 0.0), 2.4, true)
	root.add_child(flames)
	var smoke := _particles(40, 7.0, Vector3(0, 9, 0), 5.0, Color(0.22, 0.17, 0.16, 0.8), Color(0.05, 0.05, 0.06, 0.0), 16.0, false)
	smoke.position.y = 4.0
	root.add_child(smoke)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 3.0
	light.omni_range = 45.0
	light.position.y = 6.0
	root.add_child(light)
	return {"light": light, "seed": _rng.randf() * 10.0}

func _particles(amount: int, life: float, velocity: Vector3, spread_radius: float, start: Color, end: Color, quad: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread_radius
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = velocity.y * 0.5
	p.initial_velocity_max = velocity.y
	p.gravity = Vector3(0, 0.5, 0)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(quad, quad)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	mat.albedo_texture = tex
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, start)
	ramp.set_color(1, end)
	p.color_ramp = ramp
	p.emitting = true
	return p

## Basit helikopter: gövde, kuyruk, dönen pervane, kırmızı yanıp sönen ışık ve arama ışığı.
func _helicopter(index: int) -> Dictionary:
	var root := Node3D.new()
	_viewport.add_child(root)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.07, 0.08)
	dark.roughness = 0.5
	dark.metallic = 0.4
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 1.2
	cap.height = 5.0
	body.mesh = cap
	body.rotation_degrees = Vector3(0, 0, 90)
	body.material_override = dark
	root.add_child(body)
	var tail := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.4
	cyl.height = 5.5
	tail.mesh = cyl
	tail.rotation_degrees = Vector3(0, 0, 90)
	tail.position = Vector3(4.6, 0.4, 0)
	tail.material_override = dark
	root.add_child(tail)
	var rotor := MeshInstance3D.new()
	var blade := BoxMesh.new()
	blade.size = Vector3(11.0, 0.06, 0.35)
	rotor.mesh = blade
	rotor.position = Vector3(0, 1.45, 0)
	rotor.material_override = dark
	root.add_child(rotor)
	var rotor2 := rotor.duplicate() as MeshInstance3D
	rotor2.rotation_degrees.y = 90
	rotor.add_child(rotor2)
	rotor2.position = Vector3.ZERO
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1, 0.1, 0.1)
	beacon.omni_range = 6.0
	beacon.position = Vector3(0, -1.2, 0)
	root.add_child(beacon)
	var search := SpotLight3D.new()
	search.light_color = Color(0.85, 0.92, 1.0)
	search.light_energy = 6.0
	search.spot_range = 140.0
	search.spot_angle = 9.0
	search.rotation_degrees = Vector3(-62, 0, 0)
	search.position = Vector3(-2.0, -1.2, 0)
	root.add_child(search)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 13.0
	cm.height = 95.0
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(0.5, 0.6, 0.8, 0.06)
	cone.material_override = beam
	cone.position = Vector3(0, -47.5, 0)
	var cone_pivot := Node3D.new()
	cone_pivot.rotation_degrees = Vector3(28, 0, 0)
	cone_pivot.position = Vector3(-2.0, -1.2, 0)
	cone_pivot.add_child(cone)
	root.add_child(cone_pivot)
	return {"root": root, "rotor": rotor, "beacon": beacon, "phase": index * 2.1, "lane": index}

func _animate_world(delta: float) -> void:
	if not _world.visible:
		return
	var ct := _t - LOGO_END
	# Kamera: şehrin üstünden yavaşça süzülür ve hafifçe döner.
	var cam_pos := Vector3(lerpf(-70.0, 40.0, clampf(ct / 26.0, 0.0, 1.0)), lerpf(70.0, 46.0, clampf(ct / 20.0, 0.0, 1.0)), 40.0 - ct * 1.6)
	_camera.position = cam_pos
	_camera.look_at(Vector3(cam_pos.x * 0.3 + 10.0, 40.0, -260.0), Vector3.UP)
	for h in _helis:
		var root: Node3D = h["root"]
		var lane: int = h["lane"]
		var ph: float = h["phase"]
		var tt := ct * (0.06 + lane * 0.015) + ph
		root.position = Vector3(sin(tt) * (70.0 + lane * 25.0), 60.0 + lane * 9.0 + sin(ct * 0.7 + ph) * 2.0, -90.0 - lane * 45.0 + cos(tt) * 30.0)
		root.rotation.y = -tt + PI * 0.5
		root.rotation.z = sin(ct * 0.5 + ph) * 0.08
		(h["rotor"] as Node3D).rotation.y += delta * 32.0
		(h["beacon"] as OmniLight3D).light_energy = 2.5 if fmod(ct + ph, 1.0) < 0.12 else 0.0
	for f in _fires:
		var light: OmniLight3D = f["light"]
		light.light_energy = 2.6 + sin(ct * 13.0 + float(f["seed"])) * 0.5 + sin(ct * 7.3) * 0.4
	if _t >= _next_blast and _t < NEWS_END:
		_next_blast = _t + _rng.randf_range(2.2, 4.0)
		_blast(Vector3(_rng.randf_range(-120, 120), 4.0, _rng.randf_range(-260, -110)))
	for b in _blasts.duplicate():
		var age: float = _t - float(b["born"])
		var light: OmniLight3D = b["light"]
		light.light_energy = maxf(0.0, 22.0 * (1.0 - age / 0.9))
		if age > 6.0:
			(b["root"] as Node3D).queue_free()
			_blasts.erase(b)

func _blast(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	_viewport.add_child(root)
	var burst := _particles(70, 0.9, Vector3(0, 22, 0), 3.0, Color(1.0, 0.75, 0.3), Color(0.8, 0.12, 0.0, 0.0), 7.0, true)
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.spread = 70.0
	root.add_child(burst)
	var smoke := _particles(30, 5.5, Vector3(0, 6, 0), 5.0, Color(0.2, 0.18, 0.18, 0.85), Color(0.05, 0.05, 0.06, 0.0), 14.0, false)
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	root.add_child(smoke)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = 90.0
	light.position.y = 10.0
	root.add_child(light)
	_blasts.append({"root": root, "light": light, "born": _t})
	var dist := _camera.global_position.distance_to(pos)
	_sfx("explosion", lerpf(-4.0, -16.0, clampf((dist - 120.0) / 200.0, 0.0, 1.0)))

# ------------------------------------------------------------------ katmanlar

func _build_logo() -> void:
	_logo = VBoxContainer.new()
	_logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_logo as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_logo.add_child(row)
	var a := Label.new()
	a.text = "RESET"
	FONTS.make_title(a, 110)
	a.add_theme_color_override("font_color", Color("#ece6de"))
	row.add_child(a)
	var b := Label.new()
	b.text = "NIGHT"
	FONTS.make_title(b, 110)
	b.add_theme_color_override("font_color", Color("#e0241c"))
	row.add_child(b)
	var sub := Label.new()
	sub.text = "B Ö L Ü M   1   ·   K A R A K O L"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("#cfc8c0"))
	_logo.add_child(sub)

func _build_city_caption() -> void:
	_city_caption = Label.new()
	_city_caption.text = "Bölge kontrolü için iki taraf karşı karşıya…\nSAVUNMA ve TAARRUZ."
	_city_caption.anchor_top = 1.0
	_city_caption.anchor_bottom = 1.0
	_city_caption.offset_left = 60.0
	_city_caption.offset_right = 900.0
	_city_caption.offset_top = -170.0
	_city_caption.offset_bottom = -60.0
	_city_caption.add_theme_font_size_override("font_size", 30)
	_city_caption.add_theme_color_override("font_color", Color("#f1ece6"))
	_city_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_city_caption.add_theme_constant_override("shadow_offset_y", 3)
	_city_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_city_caption)

## Haber yayını: solda spiker, sağda canlı şehir görüntüsü, alt bant ve kayan yazı.
func _build_news() -> void:
	_news = Control.new()
	_news.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.visible = false
	add_child(_news)
	var studio := ColorRect.new()
	studio.color = Color(0.03, 0.05, 0.1)
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_news.add_child(studio)
	var anchor := TextureRect.new()
	anchor.texture = load(ANCHOR_IMAGE) as Texture2D
	anchor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anchor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	anchor.anchor_right = 0.5
	anchor.anchor_bottom = 0.78
	_news.add_child(anchor)
	# Sağ taraf: canlı görüntü çerçevesi (3B şehir buraya yerleşir).
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = Color(0.75, 0.8, 0.9, 0.7)
	fs.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", fs)
	frame.anchor_left = 0.52
	frame.anchor_right = 0.97
	frame.anchor_top = 0.13
	frame.anchor_bottom = 0.68
	frame.name = "LiveFrame"
	frame.z_index = 2
	_news.add_child(frame)
	var live := _tag("CANLI", Color("#e0241c"), 18)
	live.anchor_left = 0.52
	live.anchor_top = 0.13
	live.offset_left = 10.0
	live.offset_top = 10.0
	live.z_index = 3
	_news.add_child(live)
	var band := ColorRect.new()
	band.color = Color(0.04, 0.04, 0.06, 0.94)
	band.anchor_top = 0.72
	band.anchor_right = 1.0
	band.anchor_bottom = 0.92
	_news.add_child(band)
	var tag := _tag("ACİL DURUM YAYINI", Color("#c8161a"), 26)
	tag.anchor_top = 0.72
	tag.offset_left = 30.0
	tag.offset_top = -26.0
	_news.add_child(tag)
	var text := Label.new()
	text.text = "Şehirde silahlı gruplar arasındaki çatışmalar büyüyor.\nKarakol bölgesi kritik durumda: iki ekip göreve çıkıyor."
	text.anchor_top = 0.72
	text.anchor_bottom = 0.92
	text.anchor_right = 1.0
	text.offset_left = 30.0
	text.offset_top = 22.0
	text.add_theme_font_size_override("font_size", 26)
	text.add_theme_color_override("font_color", Color("#f4f0ea"))
	_news.add_child(text)
	var ticker_bg := ColorRect.new()
	ticker_bg.color = Color("#b8121a")
	ticker_bg.anchor_top = 0.92
	ticker_bg.anchor_right = 1.0
	ticker_bg.anchor_bottom = 1.0
	_news.add_child(ticker_bg)
	_ticker = Label.new()
	_ticker.text = "SON DAKİKA  •  Polis ve acil servisler gece boyunca askıya alındı  •  Vatandaşların evlerinden çıkmaması isteniyor  •  Karakol çevresinde ağır çatışma  •  Şafağa kadar hiçbir kural geçerli değil  •"
	_ticker.anchor_top = 0.92
	_ticker.anchor_bottom = 1.0
	_ticker.offset_top = 6.0
	_ticker.add_theme_font_size_override("font_size", 22)
	_ticker.add_theme_color_override("font_color", Color.WHITE)
	_ticker.autowrap_mode = TextServer.AUTOWRAP_OFF
	_news.add_child(_ticker)
	_ticker.position.x = 1300.0
	# TV tarama çizgileri: ince yatay şeritler.
	var scan := ColorRect.new()
	scan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	float line = step(0.5, fract(FRAGCOORD.y * 0.25));
	vec2 c = SCREEN_UV - 0.5;
	float vig = smoothstep(0.75, 0.25, length(c));
	COLOR = vec4(0.0, 0.0, 0.0, line * 0.12 + (1.0 - vig) * 0.45);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	scan.material = sm
	scan.z_index = 4
	_news.add_child(scan)

func _tag(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = "  " + text + "  "
	FONTS.make_title(label, font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	var box := StyleBoxFlat.new()
	box.bg_color = color
	label.add_theme_stylebox_override("normal", box)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _place_world_in_tv() -> void:
	var view := size
	_world.anchor_left = 0.0
	_world.anchor_top = 0.0
	_world.anchor_right = 0.0
	_world.anchor_bottom = 0.0
	_world.position = Vector2(view.x * 0.52, view.y * 0.13)
	_world.size = Vector2(view.x * 0.45, view.y * 0.55)
	_world.z_index = 1

func _start_anons() -> void:
	var stream := load(ACILIS_ANONSU_PATH) as AudioStream
	_anons = AudioStreamPlayer.new()
	_anons.name = "AcilisAnonsu"
	add_child(_anons)
	if stream != null:
		_anons.stream = stream
		_anons.volume_db = 0.0
		_anons.play()

func _build_card() -> void:
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.modulate.a = 0.0
	_card.z_index = 5
	add_child(_card)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.0, 0.0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(shade)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(column)
	for line in [["BÖLÜM 1", 40, "#e0241c"], ["KARAKOL OPERASYONU", 92, "#f2ede6"], ["Şehir kontrolü · İlk temas", 26, "#d8d0c8"]]:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if int(line[1]) >= 40:
			FONTS.make_title(label, int(line[1]))
		else:
			label.add_theme_font_size_override("font_size", int(line[1]))
		label.add_theme_color_override("font_color", Color(str(line[2])))
		column.add_child(label)
