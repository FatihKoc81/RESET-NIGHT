extends RefCounted
## RESET NIGHT anlık efektleri: kan, kıvılcım, namlu alevi, iz mermisi, kan gölü, vuruş duraksaması.
## Hepsi statik; doku ve malzemeler bir kez üretilip paylaşılır.

static var _tex := {}
static var _mats := {}
static var _meshes := {}
static var _pools: Array = []
const MAX_POOLS := 14

static func _soft_dot() -> ImageTexture:
	if _tex.has("dot"):
		return _tex["dot"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	var t := ImageTexture.create_from_image(img)
	_tex["dot"] = t
	return t

static func _soft_glow() -> ImageTexture:
	if _tex.has("glow"):
		return _tex["glow"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(a, a, a, 1.0))
	var t := ImageTexture.create_from_image(img)
	_tex["glow"] = t
	return t

## Godot 4.3'te dekal emisyonu modulate ile renklenmez: rengi dokuya pişir.
static func tinted(base: ImageTexture, color: Color) -> ImageTexture:
	var key := "t%d_%s" % [base.get_instance_id(), color.to_html()]
	if _tex.has(key):
		return _tex[key]
	var img := base.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * color.r, c.g * color.g, c.b * color.b, c.a))
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

## Yerde parlayan halka (görev işareti); emisyon dekalı için renk kanalında da düşüş var.
static func ring_texture() -> ImageTexture:
	if _tex.has("ring"):
		return _tex["ring"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var ring := clampf(1.0 - absf(d - 0.86) / 0.08, 0.0, 1.0)
			var inner := clampf(1.0 - d, 0.0, 1.0) * 0.18
			var a := clampf(ring * ring * (3.0 - 2.0 * ring) + inner * inner, 0.0, 1.0)
			img.set_pixel(x, y, Color(a, a, a, a))
	var t := ImageTexture.create_from_image(img)
	_tex["ring"] = t
	return t

static func _splat() -> ImageTexture:
	if _tex.has("splat"):
		return _tex["splat"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var blobs: Array = []
	blobs.append([Vector2(64, 64), 30.0])
	for i in 22:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(10.0, 54.0)
		blobs.append([Vector2(64, 64) + Vector2(cos(ang), sin(ang)) * dist, rng.randf_range(2.0, 12.0) * (1.0 - dist / 70.0) + 1.5])
	for y in size:
		for x in size:
			var p := Vector2(x, y)
			var v := 0.0
			for b in blobs:
				var r: float = b[1]
				var d := p.distance_to(b[0])
				v = maxf(v, clampf((r - d) / 3.0 + 0.5, 0.0, 1.0))
			var wob := 0.85 + 0.15 * sin(x * 0.31 + y * 0.17) * sin(y * 0.23 - x * 0.11)
			img.set_pixel(x, y, Color(0.32 * wob, 0.012, 0.018, v * 0.92))
	var t := ImageTexture.create_from_image(img)
	_tex["splat"] = t
	return t

static func _particle_mat(key: String, color: Color, emissive: float, additive: bool) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _soft_dot()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emissive > 0.0 else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if emissive > 0.0:
		m.albedo_color = Color(color.r * emissive, color.g * emissive, color.b * emissive, color.a)
	m.disable_receive_shadows = true
	_mats[key] = m
	return m

static func _quad(key: String, size: float) -> QuadMesh:
	if _meshes.has(key):
		return _meshes[key]
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	_meshes[key] = q
	return q

static func _fade_ramp(start: Color, finish: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, start)
	g.set_color(1, finish)
	return g

static func _emit(parent: Node, pos: Vector3, p: CPUParticles3D) -> void:
	if parent == null:
		return
	p.one_shot = true
	p.explosiveness = 0.95
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.4).timeout.connect(p.queue_free)

static func blood(parent: Node, pos: Vector3, dir: Vector3, amount: int = 22) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.7
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 4.6
	p.gravity = Vector3(0, -11.0, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	p.mesh = _quad("blood", 0.09)
	p.material_override = _particle_mat("blood", Color(0.36, 0.015, 0.02, 1.0), 0.0, false)
	p.color_ramp = _fade_ramp(Color(1, 1, 1, 1), Color(0.7, 0.7, 0.7, 0))
	_emit(parent, pos, p)
	var mist := CPUParticles3D.new()
	mist.amount = 6
	mist.lifetime = 0.45
	mist.direction = p.direction
	mist.spread = 60.0
	mist.initial_velocity_min = 0.4
	mist.initial_velocity_max = 1.2
	mist.gravity = Vector3(0, -1.0, 0)
	mist.scale_amount_min = 1.5
	mist.scale_amount_max = 2.6
	mist.mesh = _quad("blood_mist", 0.22)
	mist.material_override = _particle_mat("blood_mist", Color(0.3, 0.02, 0.02, 0.55), 0.0, false)
	mist.color_ramp = _fade_ramp(Color(1, 1, 1, 0.8), Color(1, 1, 1, 0))
	_emit(parent, pos, mist)

static func sparks(parent: Node, pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.32
	p.direction = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.8
	p.mesh = _quad("spark", 0.06)
	p.material_override = _particle_mat("spark", Color(1.0, 0.62, 0.25, 1.0), 4.0, true)
	p.color_ramp = _fade_ramp(Color(1, 1, 1, 1), Color(1, 0.3, 0.1, 0))
	_emit(parent, pos, p)
	var dust := CPUParticles3D.new()
	dust.amount = 5
	dust.lifetime = 0.8
	dust.direction = p.direction
	dust.spread = 40.0
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.9
	dust.gravity = Vector3(0, 0.3, 0)
	dust.scale_amount_min = 1.4
	dust.scale_amount_max = 2.4
	dust.mesh = _quad("dust", 0.25)
	dust.material_override = _particle_mat("dust", Color(0.5, 0.52, 0.55, 0.35), 0.0, false)
	dust.color_ramp = _fade_ramp(Color(1, 1, 1, 0.7), Color(1, 1, 1, 0))
	_emit(parent, pos, dust)

static func muzzle(parent: Node, xform: Transform3D) -> void:
	if parent == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_transform = xform
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.32)
	light.light_energy = 7.0
	light.omni_range = 10.0
	light.position = Vector3(0, 0, -0.15)
	root.add_child(light)
	var flame := MeshInstance3D.new()
	if not _meshes.has("muzzle"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Üç kanatlı yıldız alev: namlu yönünde uzayan çapraz düzlemler.
		for i in 3:
			var a := float(i) / 3.0 * PI
			var side := Vector3(cos(a), sin(a), 0.0)
			var pts := [side * -0.07, side * 0.07, side * 0.03 + Vector3(0, 0, -0.42), side * -0.03 + Vector3(0, 0, -0.42)]
			var uvs := [Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 1), Vector2(0, 1)]
			for tri in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
				for q in tri:
					st.set_uv(uvs[q])
					st.add_vertex(pts[q])
		_meshes["muzzle"] = st.commit()
	flame.mesh = _meshes["muzzle"]
	if not _mats.has("muzzle"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _soft_dot()
		m.albedo_color = Color(3.2, 2.0, 0.9, 1.0)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.uv1_scale = Vector3(1, 1, 1)
		_mats["muzzle"] = m
	flame.material_override = _mats["muzzle"]
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.rotation.z = randf() * TAU
	flame.scale = Vector3.ONE * randf_range(0.9, 1.25)
	root.add_child(flame)
	var smoke := CPUParticles3D.new()
	smoke.amount = 7
	smoke.lifetime = 0.9
	smoke.direction = Vector3(0, 0.2, -1)
	smoke.spread = 18.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.6
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.damping_min = 1.5
	smoke.damping_max = 2.5
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.2
	smoke.local_coords = false
	smoke.mesh = _quad("smoke", 0.28)
	smoke.material_override = _particle_mat("gun_smoke", Color(0.62, 0.62, 0.64, 0.4), 0.0, false)
	smoke.color_ramp = _fade_ramp(Color(1, 1, 1, 0.55), Color(1, 1, 1, 0))
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	root.add_child(smoke)
	smoke.emitting = true
	# Zamanlayıcılar kökün altında: sahne kapanırsa onlarla birlikte silinir (boşa çağrı yok).
	_after(root, 0.055, flame.queue_free)
	_after(root, 0.055, light.queue_free)
	_after(root, 1.3, root.queue_free)

static func _after(host: Node, seconds: float, action: Callable) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	timer.autostart = true
	timer.timeout.connect(action)
	timer.timeout.connect(timer.queue_free)
	host.add_child(timer)

static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	if parent == null or from.distance_to(to) < 0.5:
		return
	if not _meshes.has("tracer"):
		var box := BoxMesh.new()
		box.size = Vector3(0.012, 0.012, 1.0)
		_meshes["tracer"] = box
	if not _mats.has("tracer"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(2.4, 1.7, 0.9, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mats["tracer"] = m
	var t := MeshInstance3D.new()
	t.mesh = _meshes["tracer"]
	t.material_override = _mats["tracer"]
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(t)
	var start := from.lerp(to, randf_range(0.0, 0.25))
	var length := start.distance_to(to)
	t.global_transform = Transform3D(Basis.looking_at((to - start).normalized(), Vector3.UP if absf((to - start).normalized().y) < 0.95 else Vector3.RIGHT), (start + to) * 0.5)
	t.scale = Vector3(1, 1, length)
	parent.get_tree().create_timer(0.045).timeout.connect(t.queue_free)

static func blood_pool(parent: Node, pos: Vector3, size: float = 1.5, track: bool = true) -> void:
	if parent == null:
		return
	var d := Decal.new()
	d.texture_albedo = _splat()
	d.size = Vector3(size, 0.8, size)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.albedo_mix = 0.95
	d.modulate = Color(1, 1, 1, 0.95)
	parent.add_child(d)
	d.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	d.rotation.y = randf() * TAU
	d.scale = Vector3(0.3, 1, 0.3)
	var tw := d.create_tween()
	tw.tween_property(d, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not track:
		return
	_pools.append(d)
	while _pools.size() > MAX_POOLS:
		var old: Variant = _pools.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()

## Vuruş anında oyunu çok kısa durdurur (darbe hissi). Başsız testlerde kapalı.
static func hit_stop(tree: SceneTree, duration: float = 0.05) -> void:
	if tree == null or DisplayServer.get_name() == "headless" or Engine.time_scale < 0.99:
		return
	Engine.time_scale = 0.06
	tree.create_timer(duration, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
