extends Node3D
## RESET NIGHT — Bölüm 1 sokağı: ıslak cadde, neon dükkânlar, yanan arabalar, tel örgülü bahçeli ev.
## Her şey prosedürel: zemin/cephe gölgelendiricileri + MeshKit eşyaları (parça parça birleştirilir).

const LOOT_SCENE := preload("res://scenes/interactables/LootContainer3D.tscn")
const DIRECTOR_SCRIPT := preload("res://scripts/game_director.gd")
const KIT := preload("res://scripts/mesh_kit.gd")
const PROPS := preload("res://scripts/props_kit.gd")
const FIRE := preload("res://scripts/fire_fx.gd")
const FX := preload("res://scripts/fx.gd")
const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const FACADE_SHADER := preload("res://shaders/facade.gdshader")
const CONE_SHADER := preload("res://shaders/light_cone.gdshader")
const CHAIN_SHADER := preload("res://shaders/chainlink.gdshader")
const SKY_SHADER := preload("res://shaders/night_sky.gdshader")
const CHAR_SHADER := preload("res://shaders/character.gdshader")

const ROAD_Z0 := -8.5
const ROAD_Z1 := -0.5
const WALK_H := 0.1
const CHUNK := 14.0
const SODIUM := Color(1.0, 0.7, 0.42)
const PRODUCT_COLORS := [Color("#7a2a22"), Color("#2a4a6a"), Color("#8a7a3a"), Color("#3a5a3a"), Color("#6a3a5a"), Color("#9a6a3a"), Color("#d8d0c0"), Color("#1a1a1a")]

var _props_root: Node3D
var _ground_root: Node3D
var _static: StaticBody3D
var _chunks := {}
var _prop_mat: ShaderMaterial
var _facade_mat: ShaderMaterial
var _ground_mats := {}
var _flicker: Array = []
var _police: Array = []
var _time := 0.0
var _rain: CPUParticles3D
var _neon_font: Font

func _ready() -> void:
	_props_root = $NavigationRegion3D/EnvironmentProps3D
	_ground_root = $NavigationRegion3D/GroundTiles/GridMap3D
	_static = StaticBody3D.new()
	_static.name = "StreetCollision"
	_ground_root.add_child(_static)
	_prop_mat = ShaderMaterial.new()
	_prop_mat.shader = CHAR_SHADER
	_prop_mat.set_shader_parameter("grain", 0.1)
	_prop_mat.set_shader_parameter("grime", 0.32)
	_prop_mat.set_shader_parameter("rim_strength", 0.0)
	_prop_mat.set_shader_parameter("wet", 1.0)
	_facade_mat = ShaderMaterial.new()
	_facade_mat.shader = FACADE_SHADER
	_facade_mat.set_shader_parameter("noise_tex", FIRE.noise())
	_setup_environment()
	_build_ground()
	_build_north_block()
	_build_street()
	_build_south_side()
	_build_player_house()
	_build_boundaries()
	_build_skyline()
	_build_loot_containers()
	_commit_chunks()
	_build_rain()
	_build_reflection_probe()
	_start_director()

# ------------------------------------------------------------------ ortam

func _setup_environment() -> void:
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		add_child(we)
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("noise_tex", FIRE.noise())
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.13, 0.155, 0.22)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.2
	env.tonemap_white = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.05
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.0)
	env.set_glow_level(2, 0.6)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.8)
	env.set_glow_level(5, 0.5)
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.095, 0.13)
	env.fog_light_energy = 1.0
	env.fog_density = 0.03
	env.fog_sky_affect = 0.3
	env.fog_height = 0.8
	env.fog_height_density = 0.08
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.9
	we.environment = env
	var moon := get_node_or_null("Moonlight") as DirectionalLight3D
	if moon != null:
		moon.light_color = Color(0.46, 0.56, 0.8)
		moon.light_energy = 0.38
		moon.rotation_degrees = Vector3(-50, -35, 0)
		moon.shadow_enabled = true
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		moon.directional_shadow_max_distance = 30.0
		moon.shadow_blur = 1.4

# ------------------------------------------------------------------ yardımcılar

func _kit_at(p: Vector3):
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _chunks.has(key):
		var k := KIT.new()
		k.skinned = false
		_chunks[key] = k
	return _chunks[key]

func _place(kind: String, pos: Vector3, yaw: float = 0.0, tint: Color = Color(1, 1, 1, 1)) -> Transform3D:
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	_kit_at(pos).append(PROPS.get_kit(kind), xf, tint)
	return xf

func _place_xf(kind: String, xf: Transform3D) -> void:
	_kit_at(xf.origin).append(PROPS.get_kit(kind), xf)

## Yerinde kurulan tek seferlik geometri için parça kiti.
func _k(p: Vector3):
	return _kit_at(p)

func _commit_chunks() -> void:
	for key in _chunks:
		var k = _chunks[key]
		if k.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Props_%d_%d" % [key.x, key.y]
		mi.mesh = k.commit()
		mi.material_override = _prop_mat
		mi.visibility_range_end = 70.0
		mi.visibility_range_end_margin = 6.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_props_root.add_child(mi)
	_chunks.clear()

func _solid(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_static.add_child(cs)

func _ground_mat(mode: int) -> ShaderMaterial:
	if _ground_mats.has(mode):
		return _ground_mats[mode]
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("noise_tex", FIRE.noise())
	m.set_shader_parameter("road_z0", ROAD_Z0)
	m.set_shader_parameter("road_z1", ROAD_Z1)
	m.set_shader_parameter("wetness", 0.0 if mode == 2 else 1.0)
	m.set_shader_parameter("puddles", 0.0 if mode == 2 else 1.0)
	_ground_mats[mode] = m
	return m

func _box_mesh(center: Vector3, size: Vector3, material: Material, parent: Node = null, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	(parent if parent != null else _props_root).add_child(mi)
	return mi

func _facade_box(center: Vector3, size: Vector3, wall: Color, seed: float, shop_floor: float, collide: bool = true) -> MeshInstance3D:
	var mi := _box_mesh(center, size, _facade_mat)
	mi.set_instance_shader_parameter("seed", seed)
	mi.set_instance_shader_parameter("wall_color", wall)
	mi.set_instance_shader_parameter("shop_floor", shop_floor)
	if collide:
		_solid(center, size)
	return mi

func _light(pos: Vector3, color: Color, energy: float, rng: float, fade: float = 34.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade
	l.distance_fade_length = 8.0
	l.position = pos
	_props_root.add_child(l)
	return l

func _glow_pool(pos: Vector3, color: Color, size: Vector3, energy: float = 0.7) -> void:
	var d := Decal.new()
	d.texture_emission = FX.tinted(FX._soft_glow(), color)
	d.modulate = Color(color.r, color.g, color.b, 1.0)
	d.emission_energy = energy
	d.albedo_mix = 0.0
	d.size = size
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.position = pos
	_props_root.add_child(d)

func _font() -> Font:
	if _neon_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Roboto Condensed", "Roboto", "Noto Sans", "DejaVu Sans Condensed", "Liberation Sans", "sans-serif"])
		sf.font_weight = 800
		_neon_font = sf
	return _neon_font

## Neon tabela: parlak yazı, renkli ışık ve ıslak zemindeki yansıma lekesi.
## mode: 0 sabit, 1 cızırtılı titreme, 2 bozuk (çoğu zaman sönük).
func _neon(text: String, pos: Vector3, color: Color, height: float, mode: int = 0, light_energy: float = 1.5) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font()
	l.font_size = 128
	l.pixel_size = height / 128.0
	l.modulate = Color(color.r * 2.6, color.g * 2.6, color.b * 2.6, 1.0)
	l.outline_size = 22
	l.outline_modulate = Color(color.r * 0.9, color.g * 0.9, color.b * 0.9, 0.42)
	l.position = pos
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props_root.add_child(l)
	var light := _light(pos + Vector3(0, -0.35, 1.1), color, light_energy, 7.5)
	_glow_pool(Vector3(pos.x, 0.0, pos.z + 2.8), color, Vector3(5.0, 1.6, 4.4), 0.16)
	if mode > 0:
		_flicker.append({"label": l, "light": light, "base": light_energy, "col": l.modulate, "mode": mode, "seed": randf() * 50.0})

func _lamp(pos: Vector3, yaw: float, state: int) -> void:
	var xf := _place("lamp_on" if state > 0 else "lamp_off", pos, yaw)
	_solid(pos + Vector3(0, 3.0, 0), Vector3(0.3, 6.0, 0.3))
	if state == 0:
		return
	var head := xf * Vector3(0, 6.15, -2.05)
	var spot := SpotLight3D.new()
	spot.light_color = SODIUM
	spot.light_energy = 3.4
	spot.spot_range = 13.0
	spot.spot_angle = 54.0
	spot.spot_angle_attenuation = 0.9
	spot.spot_attenuation = 1.2
	spot.shadow_enabled = false
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 38.0
	spot.distance_fade_length = 8.0
	spot.position = head
	spot.rotation_degrees = Vector3(-90, 0, 0)
	_props_root.add_child(spot)
	var cone := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 2.7
	cyl.height = 6.0
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	cone.mesh = cyl
	var cm := ShaderMaterial.new()
	cm.shader = CONE_SHADER
	cm.set_shader_parameter("color", SODIUM)
	cm.set_shader_parameter("intensity", 0.075)
	cm.set_shader_parameter("height", 6.0)
	cone.material_override = cm
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.position = head - Vector3(0, 3.0, 0)
	_props_root.add_child(cone)
	if state == 2:
		_flicker.append({"spot": spot, "cone": cone, "base": 3.4, "mode": 2, "seed": randf() * 50.0})

func _car(kind: String, pos: Vector3, yaw: float, flipped: bool = false) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw)
	var origin := pos
	if flipped:
		basis = basis * Basis(Vector3.BACK, PI)
		origin.y += 1.5
	var xf := Transform3D(basis, origin)
	_place_xf(kind, xf)
	_solid(pos + Vector3(0, 0.75, 0), Vector3(1.85, 1.5, 4.5), yaw)
	return xf

func _fire(pos: Vector3, size: float, smoke: bool = true, light: bool = true) -> void:
	var f := FIRE.create(size, smoke, light)
	_props_root.add_child(f)
	f.position = pos

func _fence(a: Vector3, b: Vector3, height: float = 2.1) -> void:
	var d := b - a
	var length := Vector2(d.x, d.z).length()
	if length < 0.2:
		return
	var dir := d / length
	var yaw := atan2(-dir.z, dir.x)
	var panel := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(length, height - 0.1)
	panel.mesh = q
	var m := _chain_mat()
	panel.material_override = m
	panel.transform = Transform3D(Basis(Vector3.UP, yaw), (a + b) * 0.5 + Vector3(0, height * 0.5 + 0.05, 0))
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_props_root.add_child(panel)
	var k = _k((a + b) * 0.5)
	var post := KIT.metal(Color("#4a4d50"), 0.5)
	var posts := maxi(1, ceili(length / 2.6))
	for i in posts + 1:
		var p := a.lerp(b, float(i) / float(posts))
		k.rod(p, p + Vector3(0, height + 0.05, 0), 0.035, 0.035, {"col": post, "seg": 6})
	k.rod(a + Vector3(0, height, 0), b + Vector3(0, height, 0), 0.025, 0.025, {"col": post, "seg": 6, "cap0": false, "cap1": false})
	_solid((a + b) * 0.5 + Vector3(0, height * 0.5, 0), Vector3(length, height, 0.08), yaw)

var _chain: ShaderMaterial
func _chain_mat() -> ShaderMaterial:
	if _chain == null:
		_chain = ShaderMaterial.new()
		_chain.shader = CHAIN_SHADER
	return _chain

func _wire(a: Vector3, b: Vector3, sag: float) -> void:
	var pts := PackedVector3Array()
	for i in 13:
		var t := float(i) / 12.0
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	_k((a + b) * 0.5).wire(pts, 0.014, {"col": KIT.cloth(Color("#0a0a0a"), 0.6), "seg": 4})

# ------------------------------------------------------------------ zemin

func _build_ground() -> void:
	var tile := PlaneMesh.new()
	tile.size = Vector2(12, 12)
	var street := _ground_mat(0)
	for ix in range(-4, 4):
		for iz in range(-1, 3):
			var mi := MeshInstance3D.new()
			mi.mesh = tile
			mi.material_override = street
			mi.position = Vector3(float(ix) * 12.0 + 6.0, 0.0, float(iz) * 12.0 + 6.0)
			_ground_root.add_child(mi)
	_solid(Vector3(0, -1.0, 6.0), Vector3(110, 2.0, 66))
	var walk := _ground_mat(1)
	for z0: float in [-12.0, ROAD_Z1]:
		var depth := 3.5
		for ix in range(-4, 4):
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(12.0, WALK_H, depth)
			mi.mesh = bm
			mi.material_override = walk
			mi.position = Vector3(float(ix) * 12.0 + 6.0, WALK_H * 0.5, z0 + depth * 0.5)
			_ground_root.add_child(mi)
		_solid(Vector3(0, WALK_H * 0.5, z0 + depth * 0.5), Vector3(96, WALK_H, depth))
	# Rögar kapakları ve yol izleri.
	for p: Vector3 in [Vector3(-18, 0.004, -4.6), Vector3(3, 0.004, -6.4), Vector3(24, 0.004, -2.9)]:
		_k(p).ellipsoid(p, Vector3(0.38, 0.012, 0.38), {"lat0": 0.0, "rings": 2, "seg": 16, "col": KIT.metal(Color("#1d1e1f"), 0.35)})

# ------------------------------------------------------------------ kuzey: dükkânlar ve apartmanlar

func _build_north_block() -> void:
	# [x0, x1, yükseklik, duvar rengi, tabela, neon rengi, kip, kepenk]
	var blocks := [
		[-46.0, -34.0, 13.0, Color("#4a2c24"), "", Color(), 0, true],
		[-34.0, -24.0, 10.0, Color("#56584e"), "ECZANE", Color(0.15, 1.0, 0.45), 0, false],
		[-24.0, -15.0, 16.0, Color("#4e3426"), "OTEL", Color(1.0, 0.12, 0.1), 1, true],
		[-15.0, -5.0, 9.0, Color("#5e5648"), "BÜFE 24", Color(1.0, 0.62, 0.12), 0, false],
		[-5.0, 6.0, 12.0, Color("#5a3026"), "BERBER", Color(0.2, 0.85, 1.0), 0, false],
		[6.0, 15.0, 14.0, Color("#3c3d40"), "LOKANTA", Color(1.0, 0.2, 0.45), 2, true],
		[15.0, 25.0, 11.0, Color("#4c2e26"), "OYUN SALONU", Color(0.35, 0.4, 1.0), 1, false],
		[25.0, 34.0, 9.0, Color("#5c544c"), "KUAFÖR", Color(1.0, 0.3, 0.75), 0, false],
		[34.0, 46.0, 15.0, Color("#3e3a36"), "", Color(), 0, true],
	]
	var i := 0
	for b in blocks:
		var x0: float = b[0]
		var x1: float = b[1]
		var h: float = b[2]
		var w := x1 - x0
		var cx := (x0 + x1) * 0.5
		_facade_box(Vector3(cx, h * 0.5, -18.0), Vector3(w, h, 12.0), b[3], float(i) * 7.31 + 0.5, 4.2, false)
		# Çatı kenarı ve su deposu/anten siluetleri.
		var k = _k(Vector3(cx, 0, -12.5))
		k.rbox(Vector3(cx, h + 0.25, -12.15), Vector3(w, 0.5, 0.3), {"col": KIT.cloth(Color("#1c1c1e"), 0.8), "seg": 6})
		if i % 2 == 0:
			k.rbox(Vector3(cx - w * 0.2, h + 1.1, -16.0), Vector3(2.0, 1.6, 1.6), {"col": KIT.metal(Color("#2a2c2e"), 0.6), "seg": 8})
		else:
			k.rod(Vector3(cx + w * 0.25, h, -15.0), Vector3(cx + w * 0.25, h + 3.5, -15.0), 0.03, 0.02, {"col": KIT.metal(Color("#2a2c2e"), 0.5), "seg": 5})
		_shopfront(x0, x1, str(b[4]), b[5], int(b[6]), bool(b[7]), i)
		i += 1
	_solid(Vector3(0, 10.0, -18.0), Vector3(92, 20.0, 12.0))

func _shopfront(x0: float, x1: float, sign: String, color: Color, mode: int, shutter: bool, index: int) -> void:
	var cx := (x0 + x1) * 0.5
	var w := x1 - x0
	var k = _k(Vector3(cx, 0, -12.0))
	var z := -11.96
	var dark := KIT.cloth(Color("#0e0e0f"), 0.6)
	var frame := KIT.metal(Color("#202224"), 0.45)
	var shop_w := w - 2.2
	# Tabela panosu.
	if sign != "":
		k.rbox(Vector3(cx, 3.5, z + 0.1), Vector3(minf(shop_w + 0.6, 1.2 + float(sign.length()) * 0.5), 0.95, 0.16), {"col": KIT.cloth(Color("#0b0b0c"), 0.5), "seg": 6})
	# Kolonlar ve vitrin çerçevesi.
	k.rbox(Vector3(x0 + 0.5, 2.1, z + 0.08), Vector3(0.6, 4.2, 0.2), {"col": KIT.cloth(Color("#2a2826"), 0.8), "seg": 6})
	k.rbox(Vector3(x1 - 0.5, 2.1, z + 0.08), Vector3(0.6, 4.2, 0.2), {"col": KIT.cloth(Color("#2a2826"), 0.8), "seg": 6})
	if shutter:
		# Paslı kepenk; biraz aralık kalmış, içeriden ışık sızıyor.
		var rust := Color("#4a3a30")
		var shutter_paint := func(p: Vector3, _d: Vector3, _i: int) -> Color:
			var band := fposmod(p.y * 9.0, 1.0)
			var h := fposmod(sin(p.x * 3.1 + p.y * 0.7) * 437.5, 1.0)
			var base := Color("#4c4e50").lerp(rust, smoothstep(0.55, 0.95, h))
			if absf(p.x - cx + 1.0) < 1.2 and p.y > 1.0 and p.y < 2.2:
				base = Color("#6a1a40").lerp(Color("#1a4a5a"), smoothstep(0.3, 0.7, h))
			return KIT.metal(base * (0.75 + 0.25 * band), 0.55)
		k.rbox(Vector3(cx, 1.85, z + 0.06), Vector3(shop_w, 3.3, 0.06), {"paint": shutter_paint, "seg": 6, "bevel": 0.1})
		k.rbox(Vector3(cx, 3.6, z + 0.14), Vector3(shop_w + 0.2, 0.5, 0.3), {"col": frame, "seg": 6})
		k.rbox(Vector3(cx, 0.12, z + 0.02), Vector3(shop_w - 0.2, 0.14, 0.02), {"col": KIT.glow(Color("#3a2410")), "seg": 4})
	else:
		# İç mekân ışığı: tavana yakın daha parlak, aşağı doğru kararan sıcak dolgu.
		var tint := color.lerp(Color(1, 0.86, 0.66), 0.7)
		var backdrop := func(p: Vector3, _d: Vector3, _i: int) -> Color:
			var hy := clampf((p.y - 0.3) / 2.7, 0.0, 1.0)
			var side := 1.0 - 0.35 * absf(p.x - cx) / maxf(shop_w * 0.5, 0.1)
			return KIT.glow(tint * (0.05 + 0.11 * hy * hy) * side)
		k.rbox(Vector3(cx, 1.65, z + 0.02), Vector3(shop_w, 2.7, 0.04), {"paint": backdrop, "seg": 8})
		# Raflar / ürün siluetleri camın ardında.
		for r in 3:
			var y := 0.55 + float(r) * 0.75
			k.rbox(Vector3(cx - shop_w * 0.12, y, z + 0.05), Vector3(shop_w * 0.6, 0.06, 0.02), {"col": dark, "seg": 4})
			var n := int(shop_w * 2.0)
			for j in n:
				if (j * 7 + r * 3 + index) % 4 == 0:
					continue
				var px := cx - shop_w * 0.42 + float(j) / float(n) * shop_w * 0.6
				var pc: Color = PRODUCT_COLORS[(j * 5 + r * 3 + index) % PRODUCT_COLORS.size()]
				k.rbox(Vector3(px, y + 0.16, z + 0.055), Vector3(0.16, 0.24 + 0.08 * float((j + r) % 3), 0.02), {"col": KIT.cloth(pc, 0.7), "seg": 4})
		for f in 4:
			var px := cx - shop_w * 0.5 + float(f) / 3.0 * shop_w
			k.rbox(Vector3(px, 1.65, z + 0.08), Vector3(0.07, 2.8, 0.06), {"col": frame, "seg": 4})
		k.rbox(Vector3(cx, 3.05, z + 0.08), Vector3(shop_w, 0.08, 0.06), {"col": frame, "seg": 4})
		k.rbox(Vector3(cx, 0.25, z + 0.08), Vector3(shop_w, 0.5, 0.06), {"col": KIT.cloth(Color("#1a1a1b"), 0.7), "seg": 4})
		k.rbox(Vector3(cx + shop_w * 0.36, 1.2, z + 0.11), Vector3(1.0, 2.3, 0.05), {"col": KIT.cloth(Color("#0a0a0a"), 0.4), "seg": 4})
		_light(Vector3(cx, 2.2, -10.9), color.lerp(Color(1, 0.85, 0.6), 0.55), 0.9, 5.5)
	if index % 3 == 1:
		# Tente.
		var stripes := func(p: Vector3, _d: Vector3, _i: int) -> Color:
			return KIT.cloth(Color("#5a1614") if fposmod((p.x - x0) * 1.2, 1.0) < 0.5 else Color("#3a3634"), 0.95)
		k.rbox(Vector3(cx, 3.0, z + 0.75), Vector3(shop_w + 0.4, 0.06, 1.5), {"paint": stripes, "seg": 6, "basis": Basis(Vector3.RIGHT, 0.32)})
	if sign != "":
		_neon(sign, Vector3(cx, 3.5, z + 0.21), color, 0.56 if sign.length() < 8 else 0.5, mode)
	if sign == "ECZANE":
		# Yeşil haç, duvardan dışarı.
		var gx := x1 - 1.4
		k.rbox(Vector3(gx, 5.2, z + 0.4), Vector3(0.08, 0.9, 0.9), {"col": KIT.cloth(Color("#0a0a0a"), 0.5), "seg": 4})
		k.rbox(Vector3(gx, 5.2, z + 0.4), Vector3(0.12, 0.7, 0.24), {"col": KIT.glow(Color("#1aff6a") * 0.5), "seg": 4})
		k.rbox(Vector3(gx, 5.2, z + 0.4), Vector3(0.12, 0.24, 0.7), {"col": KIT.glow(Color("#1aff6a") * 0.5), "seg": 4})
		_light(Vector3(gx, 5.2, z + 1.2), Color(0.2, 1.0, 0.4), 1.0, 6.0)
	if sign == "BERBER":
		var px := x0 + 1.25
		k.rod(Vector3(px, 2.0, z + 0.3), Vector3(px, 3.0, z + 0.3), 0.09, 0.09, {"col": KIT.glow(Color("#c8c0b8") * 0.35), "seg": 10})
		var helix := PackedVector3Array()
		for j in 30:
			var t := float(j) / 29.0
			helix.append(Vector3(px + cos(t * TAU * 3.0) * 0.095, 2.0 + t, z + 0.3 + sin(t * TAU * 3.0) * 0.095))
		k.wire(helix, 0.012, {"col": KIT.glow(Color("#ff2020") * 0.5), "seg": 4})
	if sign == "OTEL":
		# Dikey OTEL tabelası.
		var vx := x0 + 2.0
		k.rbox(Vector3(vx, 7.0, z + 0.55), Vector3(0.18, 3.4, 0.9), {"col": KIT.cloth(Color("#0b0b0c"), 0.5), "seg": 6})
		var letters := ["O", "T", "E", "L"]
		for j in 4:
			var l := Label3D.new()
			l.text = letters[j]
			l.font = _font()
			l.font_size = 128
			l.pixel_size = 0.0055
			l.modulate = Color(2.6, 0.32, 0.26)
			l.outline_size = 20
			l.outline_modulate = Color(0.9, 0.1, 0.08, 0.4)
			l.position = Vector3(vx + 0.1, 8.2 - float(j) * 0.78, z + 0.55)
			l.rotation.y = PI * 0.5
			_props_root.add_child(l)
			if j == 2:
				_flicker.append({"label": l, "base": 0.0, "col": l.modulate, "mode": 2, "seed": 13.0})
		_light(Vector3(vx + 0.9, 7.0, z + 0.6), Color(1.0, 0.15, 0.1), 1.6, 8.0)

# ------------------------------------------------------------------ cadde

func _build_street() -> void:
	# Sokak lambaları: kuzey kaldırım yola bakıyor (+Z), güney kaldırım kuzeye (-Z).
	var north := [[-27.0, 1], [-13.0, 0], [1.0, 1], [15.0, 1], [29.0, 1]]
	for e in north:
		_lamp(Vector3(e[0], WALK_H, -9.0), PI, int(e[1]))
	var south := [[-20.0, 1], [-6.0, 1], [8.0, 1], [22.0, 2]]
	for e in south:
		_lamp(Vector3(e[0], WALK_H, -0.05), 0.0, int(e[1]))
	# Yanan araba yolun ortasında.
	var burn := _car("car_burned", Vector3(6.0, 0, -3.9), 0.42)
	_fire(burn * Vector3(0, 0.75, -1.3), 1.25)
	_fire(burn * Vector3(0.1, 1.15, 0.4), 0.9, false)
	FX.blood_pool(_props_root, Vector3(9.5, 0.0, -1.6), 1.4, false)
	# Bagajı açık terk edilmiş araba (yağma noktası).
	_car("car_wreck", Vector3(-14.0, 0, -6.2), -0.15)
	# Ters dönmüş araba.
	_car("car_wreck_red", Vector3(19.5, 0, -6.4), 1.25, true)
	_place("debris", Vector3(17.6, 0.0, -4.2), 0.4)
	# Kaldırıma park edilmiş araba.
	_car("car_parked", Vector3(-2.5, 0, -7.35), PI * 0.5 + 0.04)
	# Molotof izleri ve küçük yangınlar.
	_fire(Vector3(-4.0, 0.0, -3.0), 0.35, false, false)
	_fire(Vector3(12.5, 0.0, -1.4), 0.3, false, false)
	# Bariyerler, koniler, molozlar.
	for e in [[-8.5, -2.4, 0.3], [-7.0, -1.5, 0.5], [12.0, -7.6, -0.2], [25.0, -4.5, 1.2], [-22.0, -7.4, 0.15]]:
		_place("jersey", Vector3(e[0], 0, e[1]), e[2])
		_solid(Vector3(e[0], 0.4, e[1]), Vector3(2.0, 0.8, 0.6), e[2])
	for p: Vector3 in [Vector3(-10.5, 0, -4.0), Vector3(-10.0, 0, -5.4), Vector3(13.6, 0, -6.4), Vector3(-25.0, 0, -3.0)]:
		_place("cone", p, randf() * TAU)
	_place("debris", Vector3(-6.5, 0.0, -6.0), 1.0)
	_place("debris", Vector3(27.0, 0.0, -7.2), 2.0)
	# Kuzey kaldırım: çöp, varil, otobüs durağı (tahliye noktası).
	_place("bags", Vector3(-3.6, WALK_H, -11.3), 0.3)
	_place("bags", Vector3(14.2, WALK_H, -11.4), 1.7)
	_place("dumpster", Vector3(23.6, WALK_H, -10.9), 0.05)
	_solid(Vector3(23.6, 0.8, -10.9), Vector3(1.9, 1.5, 1.2), 0.05)
	_place("barrel", Vector3(-17.2, WALK_H, -11.2), 0.0)
	_place("bus_stop", Vector3(-29.0, WALK_H, -10.9), PI)
	_solid(Vector3(-29.0, 1.2, -11.5), Vector3(3.6, 2.4, 0.15))
	# Elektrik direkleri ve teller.
	var poles := [Vector3(-30, WALK_H, 2.6), Vector3(-10, WALK_H, 2.6), Vector3(10, WALK_H, 2.6), Vector3(30, WALK_H, 2.6)]
	for p: Vector3 in poles:
		_place("pole", p, 0.0)
		_solid(p + Vector3(0, 4.0, 0), Vector3(0.3, 8.0, 0.3))
	for j in poles.size() - 1:
		var a: Vector3 = poles[j]
		var b: Vector3 = poles[j + 1]
		for sx: float in [-0.95, -0.35, 0.35, 0.95]:
			_wire(a + Vector3(sx, 7.9, 0), b + Vector3(sx, 7.9, 0), 0.7 + 0.1 * sx)
	for p: Vector3 in poles:
		_wire(p + Vector3(-0.35, 7.9, 0), Vector3(p.x + 3.0, 7.6, -12.0), 1.1)
	_wire(Vector3(-24.0, 9.0, -12.0), Vector3(-16.0, 10.0, -12.0), 0.8)
	_wire(Vector3(4.0, 8.5, -12.0), Vector3(16.0, 8.0, -12.0), 1.2)

# ------------------------------------------------------------------ güney: arsa, komşu ev, sokak arası

func _build_south_side() -> void:
	# Batı: yanmış boş arsa.
	_fence(Vector3(-33.0, 0, 3.6), Vector3(-26.0, 0, 3.6))
	_fence(Vector3(-23.5, 0, 3.6), Vector3(-17.5, 0, 3.6))
	_place("kiosk", Vector3(-28.0, 0, 12.5), 0.3)
	_solid(Vector3(-28.0, 1.25, 12.5), Vector3(2.8, 2.5, 2.2), 0.3)
	_car("car_burned", Vector3(-21.0, 0, 10.0), 0.9)
	_fire(Vector3(-21.4, 0.7, 9.2), 0.45, true, true)
	_place("barrel_burnt", Vector3(-24.5, 0, 6.6), 0.0)
	_solid(Vector3(-24.5, 0.45, 6.6), Vector3(0.6, 0.9, 0.6))
	_fire(Vector3(-24.5, 0.75, 6.6), 0.5, false)
	_place("tires", Vector3(-30.0, 0, 6.8), 0.0)
	_place("bags", Vector3(-19.0, 0, 5.0), 2.0)
	_place("debris", Vector3(-26.0, 0, 17.0), 0.0)
	_place("debris", Vector3(-31.0, 0, 15.0), 1.4)
	# Komşu ev: iki katlı, tahta çakılmış pencereler.
	_facade_box(Vector3(-8.5, 3.1, 13.0), Vector3(11.0, 6.2, 10.0), Color("#5a5a50"), 41.7, 0.6)
	_gable_roof(Vector3(-8.5, 6.2, 13.0), 11.6, 10.6, 2.2, Color("#3a1c16"))
	var k = _k(Vector3(-8.5, 0, 8.0))
	k.rbox(Vector3(-8.5, 1.1, 7.94), Vector3(1.2, 2.2, 0.1), {"col": KIT.cloth(Color("#1e140e"), 0.7), "seg": 6})
	k.rbox(Vector3(-8.5, 0.05, 7.4), Vector3(2.6, 0.1, 1.1), {"col": KIT.cloth(Color("#3a3836"), 0.85), "seg": 6})
	# Komşunun alçak bahçe duvarı.
	_facade_box(Vector3(-12.5, 0.55, 3.8), Vector3(6.0, 1.1, 0.3), Color("#4a3a30"), 3.3, 99.0)
	_facade_box(Vector3(-4.75, 0.55, 3.8), Vector3(6.5, 1.1, 0.3), Color("#4a3a30"), 3.9, 99.0)
	_place("bags", Vector3(-2.6, 0, 5.2), 0.8)
	# Doğu sokak arası: konteynerler, kulübe.
	_place("dumpster", Vector3(27.0, 0, 9.0), 0.2)
	_solid(Vector3(27.0, 0.75, 9.0), Vector3(1.9, 1.5, 1.2), 0.2)
	_place("dumpster", Vector3(30.6, 0, 14.0), -0.4)
	_solid(Vector3(30.6, 0.75, 14.0), Vector3(1.9, 1.5, 1.2), -0.4)
	_place("bags", Vector3(28.6, 0, 10.6), 0.0)
	_place("bags", Vector3(25.6, 0, 6.2), 1.1)
	_facade_box(Vector3(29.0, 1.3, 19.5), Vector3(4.0, 2.6, 3.0), Color("#3a3632"), 17.1, 99.0)
	_place("crates", Vector3(26.4, 0, 18.6), 0.4)
	_place("tires", Vector3(24.6, 0, 15.0), 0.0)

func _gable_roof(center: Vector3, length: float, depth: float, rise: float, color: Color) -> void:
	var k = _k(center)
	var half := depth * 0.5
	var slope := sqrt(half * half + rise * rise)
	var ang := atan2(rise, half)
	var tiles := func(p: Vector3, _d: Vector3, _i: int) -> Color:
		var row := fposmod(p.y * 6.0, 1.0)
		return KIT.cloth(color * (0.7 + 0.3 * row), 0.6)
	k.rbox(center + Vector3(0, rise * 0.5, -half * 0.5), Vector3(length, 0.14, slope + 0.5), {"paint": tiles, "seg": 6, "basis": Basis(Vector3.RIGHT, -ang)})
	k.rbox(center + Vector3(0, rise * 0.5, half * 0.5), Vector3(length, 0.14, slope + 0.5), {"paint": tiles, "seg": 6, "basis": Basis(Vector3.RIGHT, ang)})
	# Üçgen alınlıklar (3 köşeli halka).
	for sx: float in [-1.0, 1.0]:
		var x := center.x + sx * (length * 0.5 - 0.35)
		var r := rise / 1.5
		var cy := center.y + r * 0.5
		var rz := half / 0.866
		k.tube([{"c": Vector3(x - 0.1, cy, center.z), "rx": r, "rz": rz}, {"c": Vector3(x + 0.1, cy, center.z), "rx": r, "rz": rz}], {"seg": 3, "a": Vector3.UP, "b": Vector3.BACK, "col": KIT.cloth(Color("#3a3832"), 0.9), "cap0": true, "cap1": true})
	k.rbox(center + Vector3(length * 0.25, rise + 0.4, 0.8), Vector3(0.6, 1.4, 0.6), {"col": KIT.cloth(Color("#3a2a24"), 0.85), "seg": 6})

# ------------------------------------------------------------------ oyuncunun evi

func _build_player_house() -> void:
	var x0 := 7.0
	var x1 := 19.0
	var z0 := 11.0
	var z1 := 21.0
	var floor_y := 0.2
	var h := 2.9
	var t := 0.2
	var plaster := Color("#6a645a")
	var wall := func(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
		var c := (a + b) * 0.5
		var size := Vector3(absf(b.x - a.x) + t, y1 - y0, absf(b.z - a.z) + t)
		var col := func(p: Vector3, _d: Vector3, _i: int) -> Color:
			var n := 0.5 + 0.5 * sin(p.x * 1.7 + p.y * 0.9) * sin(p.z * 1.3 - p.y * 2.1)
			var grime := smoothstep(1.2, 0.0, p.y - floor_y) * 0.35
			return KIT.cloth(plaster * (0.82 + 0.18 * n - grime), 0.9)
		_k(c).rbox(Vector3(c.x, (y0 + y1) * 0.5, c.z), size, {"paint": col, "seg": 6, "bevel": 0.04})
		_solid(Vector3(c.x, (y0 + y1) * 0.5, c.z), size)
	# Dış duvarlar (ön duvarda kapı boşluğu 12.3-13.7).
	wall.call(Vector3(x0, 0, z0), Vector3(12.2, 0, z0), 0.0, h + floor_y)
	wall.call(Vector3(13.8, 0, z0), Vector3(x1, 0, z0), 0.0, h + floor_y)
	wall.call(Vector3(12.2, 0, z0), Vector3(13.8, 0, z0), 2.35, h + floor_y)
	wall.call(Vector3(x0, 0, z1), Vector3(x1, 0, z1), 0.0, h + floor_y)
	wall.call(Vector3(x0, 0, z0), Vector3(x0, 0, z1), 0.0, h + floor_y)
	wall.call(Vector3(x1, 0, z0), Vector3(x1, 0, z1), 0.0, h + floor_y)
	# İç bölmeler: oturma odası (batı) kapısı z 13.9-15.4, mutfak (doğu) kapısı z 15.9-17.4.
	wall.call(Vector3(11.0, 0, z0), Vector3(11.0, 0, 13.8), floor_y, h + floor_y)
	wall.call(Vector3(11.0, 0, 15.5), Vector3(11.0, 0, z1), floor_y, h + floor_y)
	wall.call(Vector3(11.0, 0, 13.8), Vector3(11.0, 0, 15.5), 2.35, h + floor_y)
	wall.call(Vector3(15.0, 0, z0), Vector3(15.0, 0, 15.8), floor_y, h + floor_y)
	wall.call(Vector3(15.0, 0, 17.5), Vector3(15.0, 0, z1), floor_y, h + floor_y)
	wall.call(Vector3(15.0, 0, 15.8), Vector3(15.0, 0, 17.5), 2.35, h + floor_y)
	# Döşeme, tavan, çatı.
	var floor_mi := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(x1 - x0, floor_y, z1 - z0)
	floor_mi.mesh = fb
	floor_mi.material_override = _ground_mat(2)
	floor_mi.position = Vector3((x0 + x1) * 0.5, floor_y * 0.5, (z0 + z1) * 0.5)
	_ground_root.add_child(floor_mi)
	_solid(floor_mi.position, fb.size)
	var k = _k(Vector3(13, 0, 16))
	k.rbox(Vector3(13.0, h + floor_y + 0.05, 16.0), Vector3(x1 - x0 + 0.2, 0.1, z1 - z0 + 0.2), {"col": KIT.cloth(Color("#2a2622"), 0.9), "seg": 6})
	_gable_roof(Vector3(13.0, h + floor_y + 0.1, 16.0), x1 - x0 + 0.9, z1 - z0 + 0.9, 2.1, Color("#2e1a14"))
	# Veranda.
	var porch := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(5.0, 0.1, 2.0)
	porch.mesh = pb
	porch.material_override = _ground_mat(3)
	porch.position = Vector3(13.0, 0.05, 10.0)
	_ground_root.add_child(porch)
	_solid(porch.position, pb.size)
	var wood := KIT.cloth(Color("#2e2218"), 0.8)
	k = _k(Vector3(13, 0, 10))
	k.rbox(Vector3(13.0, 2.75, 10.1), Vector3(5.2, 0.1, 2.3), {"col": wood, "seg": 6, "basis": Basis(Vector3.RIGHT, -0.08)})
	for sx: float in [10.8, 15.2]:
		k.rbox(Vector3(sx, 1.4, 9.15), Vector3(0.14, 2.7, 0.14), {"col": wood, "seg": 6})
	k.rbox(Vector3(13.0, 2.62, 10.85), Vector3(0.12, 0.08, 0.12), {"col": KIT.glow(Color("#ffc070")), "seg": 4})
	_light(Vector3(13.0, 2.45, 10.4), Color(1.0, 0.66, 0.36), 1.5, 7.0)
	# Kapı aralık.
	k.rbox(Vector3(12.55, 1.25, 11.55), Vector3(0.06, 2.05, 1.05), {"col": KIT.cloth(Color("#3a2416"), 0.6), "seg": 6, "basis": Basis(Vector3.UP, -0.25)})
	# Tahta çakılmış pencereler (içten ışık sızıyor).
	for e in [[8.6, z0, 0.0], [17.4, z0, 0.0], [x0, 15.5, 1.0], [x1, 13.5, 1.0], [x1, 18.5, 1.0], [9.0, z1, 0.0]]:
		_boarded_window(Vector3(e[0], 0, e[1]), float(e[2]) > 0.5)
	# Mobilya.
	_place("sofa", Vector3(7.7, floor_y, 16.5), -PI * 0.5)
	_place("tv", Vector3(10.55, floor_y, 16.5), PI * 0.5)
	_place("shelf", Vector3(8.6, floor_y, 20.65), 0.0)
	k = _k(Vector3(9, 0, 16))
	k.rbox(Vector3(9.1, floor_y + 0.006, 16.5), Vector3(2.2, 0.012, 1.7), {"col": KIT.cloth(Color("#3a1414"), 0.95), "seg": 6})
	k.rbox(Vector3(9.0, floor_y + 0.22, 16.5), Vector3(0.6, 0.06, 1.0), {"col": KIT.cloth(Color("#2a1e14"), 0.55), "seg": 6})
	_place("table", Vector3(17.0, floor_y, 13.6), 0.0)
	_place("chair", Vector3(17.0, floor_y, 12.75), PI)
	_place("chair", Vector3(16.1, floor_y, 13.9), PI * 0.5 + 0.4)
	_place("chair", Vector3(17.9, floor_y, 14.4), -PI * 0.5 - 0.2)
	_place("counter", Vector3(18.55, floor_y, 18.4), PI * 0.5)
	_place("fridge", Vector3(18.5, floor_y, 15.6), PI * 0.5)
	_place("cabinet", Vector3(16.6, floor_y, 20.6), 0.0)
	_place("stairs", Vector3(12.0, floor_y, 20.4), 0.0)
	_solid(Vector3(12.0, 1.5, 18.9), Vector3(1.1, 3.0, 3.3))
	_solid(Vector3(8.0, 0.5, 16.5), Vector3(0.9, 1.0, 2.0))
	_solid(Vector3(18.55, 0.6, 18.4), Vector3(0.65, 1.0, 2.4))
	_solid(Vector3(18.5, 1.0, 15.6), Vector3(0.7, 1.8, 0.7))
	_solid(Vector3(16.6, 1.0, 20.75), Vector3(1.3, 1.9, 0.4))
	# İç ışıklar: oturma odasında titreyen sıcak lamba, mutfakta soğuk floresan.
	k = _k(Vector3(13, 0, 16))
	k.ellipsoid(Vector3(9.0, h + floor_y - 0.2, 16.5), Vector3(0.18, 0.12, 0.18), {"col": KIT.glow(Color("#ffb060") * 0.6), "seg": 8, "rings": 4})
	k.rbox(Vector3(17.0, h + floor_y - 0.06, 16.5), Vector3(1.2, 0.05, 0.16), {"col": KIT.glow(Color("#c8dcff") * 0.5), "seg": 4})
	var living := _light(Vector3(9.0, 2.6, 16.5), Color(1.0, 0.6, 0.3), 1.8, 7.5)
	var kitchen := _light(Vector3(17.0, 2.65, 16.5), Color(0.75, 0.85, 1.0), 1.1, 6.0)
	_light(Vector3(13.0, 2.6, 13.0), Color(1.0, 0.7, 0.45), 0.7, 5.0)
	_flicker.append({"light": living, "base": 1.8, "mode": 1, "seed": 3.0})
	_flicker.append({"light": kitchen, "base": 1.1, "mode": 2, "seed": 9.0})
	FX.blood_pool(_props_root, Vector3(13.4, floor_y, 13.2), 1.1, false)
	# Bahçe: tel örgü, kapı aralık, kum torbaları.
	_fence(Vector3(4.0, 0, 3.6), Vector3(12.4, 0, 3.6))
	_fence(Vector3(14.6, 0, 3.6), Vector3(19.4, 0, 3.6))
	_fence(Vector3(4.0, 0, 3.6), Vector3(4.0, 0, 21.6))
	_fence(Vector3(22.0, 0, 6.8), Vector3(22.0, 0, 21.6))
	_fence(Vector3(4.0, 0, 21.6), Vector3(7.0, 0, 21.6))
	_fence(Vector3(19.0, 0, 21.6), Vector3(22.0, 0, 21.6))
	var gate_a := Vector3(12.4, 0, 3.6)
	_fence(gate_a, gate_a + Vector3(cos(-1.15), 0, -sin(-1.15)) * 2.0, 1.9)
	_place("sandbags", Vector3(10.6, 0, 4.4), 0.0)
	_place("sandbags", Vector3(16.4, 0, 4.4), 0.1)
	_solid(Vector3(10.6, 0.3, 4.4), Vector3(2.2, 0.6, 0.5))
	_solid(Vector3(16.4, 0.3, 4.4), Vector3(2.2, 0.6, 0.5), 0.1)
	_place("tires", Vector3(5.6, 0, 8.6), 0.0)
	_place("barrel", Vector3(5.2, 0, 19.6), 0.0)
	# Bahçe çitine çarpıp yanan araba.
	var crash := _car("car_burned", Vector3(21.2, 0, 4.7), 2.5)
	_fire(crash * Vector3(0, 0.8, -1.4), 1.35)
	_fire(crash * Vector3(0, 1.1, 0.3), 0.8, false)
	_place("debris", Vector3(19.8, 0, 6.6), 0.6)

func _boarded_window(p: Vector3, side: bool) -> void:
	var yaw := PI * 0.5 if side else 0.0
	var basis := Basis(Vector3.UP, yaw)
	var k = _k(p)
	var wood := KIT.cloth(Color("#3e2c1c"), 0.85)
	var wood2 := KIT.cloth(Color("#2c1f14"), 0.85)
	for s: float in [-1.0, 1.0]:
		var face := p + basis * Vector3(0, 0, 0.13 * s)
		k.rbox(face + Vector3(0, 1.65, 0), (basis * Vector3(1.9, 1.2, 0.02)).abs(), {"col": KIT.glow(Color("#2a1608")) if s > 0.0 else KIT.cloth(Color("#060606"), 1.0), "seg": 4})
		for i in 3:
			var y := 1.25 + float(i) * 0.4
			var tilt := (float(i) - 1.0) * 0.12
			k.rbox(face + basis * Vector3(0, 0, 0.02 * s) + Vector3(0, y, 0), Vector3(2.2, 0.18, 0.04), {"col": wood if i != 1 else wood2, "seg": 4, "basis": basis * Basis(Vector3.BACK, tilt)})

# ------------------------------------------------------------------ sınırlar

func _build_boundaries() -> void:
	# Güney tuğla duvar ve arkasındaki ağaç siluetleri.
	_facade_box(Vector3(0.0, 1.3, 23.6), Vector3(68.0, 2.6, 0.35), Color("#4a3026"), 77.0, 99.0)
	for x in range(-30, 34, 7):
		_place("tree", Vector3(float(x) + randf_range(-1.5, 1.5), 0, 26.5 + randf_range(0.0, 3.0)), randf() * TAU)
	# Batı: polis barikatı (tahliye noktasının ötesi kapalı).
	for z in range(-11, 3, 2):
		var p := Vector3(-33.4, WALK_H if (z < -8 or z > -1) else 0.0, float(z) + 0.4)
		_place("jersey", p, PI * 0.5)
	var k = _k(Vector3(-33.4, 0, -4))
	var helix := PackedVector3Array()
	for i in 160:
		var t := float(i) / 159.0
		var a := t * TAU * 26.0
		helix.append(Vector3(-33.4 + cos(a) * 0.22, 1.0 + sin(a) * 0.22, lerpf(-11.8, 3.2, t)))
	k.wire(helix, 0.007, {"col": KIT.metal(Color("#8a8c90"), 0.35), "seg": 4})
	_car("car_police", Vector3(-30.6, 0, -5.8), PI * 0.5 + 0.35)
	var red := _light(Vector3(-30.6, 2.0, -5.5), Color(1.0, 0.08, 0.05), 2.2, 9.0, 40.0)
	var blue := _light(Vector3(-30.6, 2.0, -6.1), Color(0.1, 0.25, 1.0), 2.2, 9.0, 40.0)
	_police = [red, blue]
	_facade_box(Vector3(-33.8, 1.3, 13.5), Vector3(0.35, 2.6, 20.0), Color("#3e2a22"), 12.0, 99.0)
	_solid(Vector3(-34.2, 2.0, -4.5), Vector3(0.6, 4.0, 16.0))
	# Doğu: yanmış araçlar ve bariyerlerle kapanmış yol.
	for z in range(-11, 3, 2):
		var p := Vector3(33.4, WALK_H if (z < -8 or z > -1) else 0.0, float(z) + 0.4)
		_place("jersey", p, PI * 0.5 + randf_range(-0.12, 0.12))
	_car("car_burned", Vector3(31.4, 0, -5.4), 1.35)
	_fire(Vector3(31.0, 0.9, -5.0), 0.6, true, true)
	_place("barrel_burnt", Vector3(31.2, 0, -1.4), 0.0)
	_fire(Vector3(31.2, 0.8, -1.4), 0.5, false)
	_place("tires", Vector3(31.0, 0, -9.6), 0.0)
	_facade_box(Vector3(33.8, 1.3, 13.5), Vector3(0.35, 2.6, 20.0), Color("#3e2a22"), 19.0, 99.0)
	_solid(Vector3(34.2, 2.0, -4.5), Vector3(0.6, 4.0, 16.0))

func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	for i in 16:
		var side := i % 4
		var along := rng.randf_range(-70.0, 70.0)
		var w := rng.randf_range(10.0, 22.0)
		var h := rng.randf_range(18.0, 42.0)
		var d := rng.randf_range(10.0, 18.0)
		var c := Vector3.ZERO
		match side:
			0:
				c = Vector3(along, h * 0.5, rng.randf_range(-48.0, -62.0))
			1:
				c = Vector3(along, h * 0.5, rng.randf_range(48.0, 62.0))
			2:
				c = Vector3(rng.randf_range(-62.0, -54.0), h * 0.5, along * 0.6)
			_:
				c = Vector3(rng.randf_range(54.0, 62.0), h * 0.5, along * 0.6)
		var mi := _facade_box(c, Vector3(w, h, d), Color(0.16, 0.15, 0.15), 100.0 + float(i) * 3.7, 3.0, false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ufukta yangın parıltısı.
	for p: Vector3 in [Vector3(-40, 1.0, -50), Vector3(46, 1.0, 40), Vector3(60, 1.0, -20)]:
		_light(p, Color(1.0, 0.45, 0.15), 6.0, 30.0, 120.0)

# ------------------------------------------------------------------ yağma noktaları

func _build_loot_containers() -> void:
	_spawn_loot(Vector3(-14.35, 0.0, -3.1), "Araç bagajı")
	_place("crates", Vector3(-7.2, WALK_H, -11.35), 0.15)
	_spawn_loot(Vector3(-7.2, WALK_H, -10.5), "Market deposu")
	_spawn_loot(Vector3(16.6, 0.2, 20.0), "Ev içi malzeme dolabı")

func _spawn_loot(pos: Vector3, label: String) -> void:
	var container := LOOT_SCENE.instantiate()
	container.position = pos
	container.container_label = label
	_props_root.add_child(container)
	var crate := container.get_node_or_null("CrateMesh") as Node3D
	if crate != null:
		crate.visible = false

# ------------------------------------------------------------------ yağmur, yansıma, canlı ışıklar

func _build_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.name = "Rain"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var w := axis * 0.008
		var quad := [-w, w, w + Vector3(0, 0.55, 0), -w + Vector3(0, 0.55, 0)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for q in tri:
				st.set_uv(Vector2(0.5, 1.0 - quad[q].y / 0.55))
				st.add_vertex(quad[q])
	_rain.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.62, 0.68, 0.78, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	_rain.material_override = m
	_rain.amount = 420
	_rain.lifetime = 1.0
	_rain.local_coords = false
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(13.0, 0.5, 13.0)
	_rain.direction = Vector3(0.1, -1.0, 0.04)
	_rain.spread = 3.0
	_rain.initial_velocity_min = 14.0
	_rain.initial_velocity_max = 17.0
	_rain.gravity = Vector3(0, -4.0, 0)
	_rain.particle_flag_align_y = true
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.position = Vector3(0, 9.0, 0)
	add_child(_rain)

func _build_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "StreetReflections"
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.size = Vector3(80.0, 14.0, 34.0)
	probe.position = Vector3(0.0, 1.6, -4.5)
	probe.origin_offset = Vector3.ZERO
	probe.box_projection = true
	probe.intensity = 0.75
	probe.max_distance = 60.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)

func _process(delta: float) -> void:
	_time += delta
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(_rain) and cam != null:
		var cp := cam.global_position
		_rain.global_position = Vector3(cp.x, cp.y + 8.0, cp.z)
		# Ev içinde yağmur görünmesin.
		_rain.visible = not (cp.x > 6.8 and cp.x < 19.2 and cp.z > 10.8 and cp.z < 21.2 and cp.y < 3.2)
	if _police.size() == 2:
		var phase := fmod(_time * 2.6, 2.0)
		var strobe := 1.0 if fmod(_time * 13.0, 1.0) < 0.6 else 0.25
		(_police[0] as OmniLight3D).light_energy = (2.6 if phase < 1.0 else 0.0) * strobe
		(_police[1] as OmniLight3D).light_energy = (2.6 if phase >= 1.0 else 0.0) * strobe
	for f in _flicker:
		var s: float = f["seed"]
		var on := 1.0
		match int(f["mode"]):
			1:
				var buzz := sin(_time * 31.0 + s) * sin(_time * 7.3 + s * 2.0)
				on = 0.15 if buzz > 0.82 else (0.85 + 0.15 * sin(_time * 50.0 + s))
			2:
				var cycle := fmod(_time + s, 6.5)
				if cycle < 4.2:
					on = 0.06
				else:
					on = 1.0 if sin(_time * 40.0 + s) > -0.3 else 0.1
		if f.has("label"):
			var l := f["label"] as Label3D
			var c: Color = f["col"]
			l.modulate = Color(c.r * on, c.g * on, c.b * on, 1.0)
		if f.has("light"):
			(f["light"] as OmniLight3D).light_energy = float(f["base"]) * on
		if f.has("spot"):
			(f["spot"] as SpotLight3D).light_energy = float(f["base"]) * on
			(f["cone"] as MeshInstance3D).visible = on > 0.5

func _start_director() -> void:
	var director := Node.new()
	director.name = "GameDirector"
	director.set_script(DIRECTOR_SCRIPT)
	add_child(director)
