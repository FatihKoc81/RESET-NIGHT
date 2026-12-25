extends RefCounted
## Ortak görsel efektler: alev, namlu alevi, kan, toz. Dokular kendi üretimimizdir (tools/harita).
## Hepsi tek yüzlü, ışık hesabı olmayan ucuz malzemelerdir; telefonda parçacık sayısı azdır.

const DIR := "res://assets/gercek/efekt/"
## Alev: akışkan benzetiminden 36 karelik görüntü, tek yüz, kareler arası geçişli (parçacık yok).
const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D kare : source_color, filter_linear_mipmap;
uniform float evre = 0.0;
uniform float kay = 0.0;
uniform float hiz = 24.0;
uniform float guc = 1.7;
// kare numarası üçgen boyunca sabit: ara değerleme yuvarlamayı bozup alevi beneklendirir
varying flat float faz;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 bak = INV_VIEW_MATRIX[3].xyz - at;
	vec2 yon = normalize(bak.xz + vec2(0.0001, 0.0));
	float boy = length(MODEL_MATRIX[1].xyz);
	float en = length(MODEL_MATRIX[0].xyz);
	float egim = sin((TIME + kay) * 0.9 + evre * 9.0) * 0.10 + sin((TIME + kay) * 2.3 + evre * 4.0) * 0.05;
	vec3 w = at + vec3(yon.y, 0.0, -yon.x) * (VERTEX.x * en + VERTEX.y * VERTEX.y * boy * egim) + vec3(0.0, VERTEX.y * boy, 0.0);
	faz = floor(mod((TIME + kay) * hiz + evre * 36.0, 36.0) * 4.0) / 4.0;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = w;
}
vec3 al(vec2 uv, float n) {
	n = mod(n, 36.0);
	return texture(kare, (uv + vec2(mod(n, 6.0), floor(n / 6.0))) / 6.0).rgb;
}
void fragment() {
	vec2 uv = clamp(UV, vec2(0.01), vec2(0.99));
	float n = floor(faz);
	vec3 c = mix(al(uv, n), al(uv, n + 1.0), faz - n);
	ALBEDO = c * guc;
	ALPHA = 1.0;
}
"""
## Duman sütunu: on iki yüz tek çizimde, hareketi köşe gölgelendiricisi hesaplar (parçacık işlemi yok).
const SMOKE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D kare : source_color, filter_linear_mipmap, repeat_disable;
uniform float evre = 0.0;
uniform float kay = 0.0;
varying flat vec2 hucre;
varying flat vec4 renk;
void vertex() {
	float tohum = UV2.x;
	float omur = fract((TIME + kay) / 5.5 + tohum + evre);
	float a = tohum * 41.0 + evre * 7.0;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 p = at + vec3(0.0, 0.5 + omur * 6.2, 0.0) + vec3(1.5, 0.0, 0.5) * omur * omur * 1.5 + vec3(sin(a), 0.0, cos(a * 1.7)) * (0.18 + omur * 0.55);
	float boy = mix(0.55, 1.95, sqrt(omur)) * (0.85 + 0.3 * fract(a));
	float don = a + (fract(a * 3.1) - 0.5) * 1.4 * omur;
	vec2 k = vec2(cos(don) * VERTEX.x - sin(don) * VERTEX.y, sin(don) * VERTEX.x + cos(don) * VERTEX.y) * boy;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = p + INV_VIEW_MATRIX[0].xyz * k.x + INV_VIEW_MATRIX[1].xyz * k.y;
	float n = floor(fract(a * 5.3) * 16.0);
	hucre = vec2(mod(n, 4.0), floor(n / 4.0));
	// ateşin üstünde turuncu aydınlanır, yükseldikçe gece grisine döner
	renk.rgb = mix(vec3(0.62, 0.36, 0.22), vec3(0.25, 0.235, 0.24), smoothstep(0.02, 0.30, omur));
	renk.a = 0.34 * smoothstep(0.0, 0.10, omur) * (1.0 - smoothstep(0.45, 1.0, omur));
}
void fragment() {
	vec4 t = texture(kare, (clamp(UV, 0.01, 0.99) + hucre) * 0.25);
	ALBEDO = renk.rgb * (0.55 + 0.6 * t.r);
	ALPHA = t.a * renk.a;
}
"""
static var _smoke_shader: Shader
static var _smoke_mesh: ArrayMesh

static func smoke() -> MeshInstance3D:
	if _smoke_shader == null:
		_smoke_shader = Shader.new()
		_smoke_shader.code = SMOKE
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(12):
			for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
				st.set_uv(Vector2(corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5))
				st.set_uv2(Vector2(float(i) / 12.0, 0))
				st.add_vertex(Vector3(corner.x, corner.y, 0))
		_smoke_mesh = st.commit()
	_flame_seed = fposmod(_flame_seed + 0.37, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = _smoke_shader
	mat.set_shader_parameter("kare", load(DIR + "duman.png"))
	mat.set_shader_parameter("evre", _flame_seed)
	var node := MeshInstance3D.new()
	node.mesh = _smoke_mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(9, 10, 7))
	node.visibility_range_end = 90.0
	return node

static var _flame_shader: Shader
static var _flame_quad: ArrayMesh
static var _flame_seed := 0.13
static var _mats := {}
static var _quads := {}

static func flame(width: float) -> Node3D:
	if _flame_shader == null:
		_flame_shader = Shader.new()
		_flame_shader.code = FLAME
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for corner in [Vector2(-0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(0.5, 0)]:
			st.set_uv(Vector2(corner.x + 0.5, 1.0 - corner.y))
			st.add_vertex(Vector3(corner.x, corner.y, 0))
		_flame_quad = st.commit()
	var root := Node3D.new()
	var wide := width > 1.0
	for layer in range(2 if wide else 1):
		_flame_seed = fposmod(_flame_seed + 0.37, 1.0)
		var mat := ShaderMaterial.new()
		mat.shader = _flame_shader
		mat.set_shader_parameter("kare", load("res://assets/gercek/efekt/%s.jpg" % ("alev_genis" if wide else "alev")))
		mat.set_shader_parameter("evre", _flame_seed)
		var node := MeshInstance3D.new()
		node.mesh = _flame_quad
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := width * (1.75 if wide else 2.0) * (1.0 - 0.25 * layer)
		node.scale = Vector3(side, side * 1.13, side)
		node.position = Vector3(-0.55 * layer * width, -0.12, 0.3 * layer * width)
		node.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 1.6, 2))
		node.visibility_range_end = 90.0
		root.add_child(node)
	return root

static func _puff(texture: String, size: float, frames: int, additive: bool) -> QuadMesh:
	var key := "%s%.2f" % [texture, size]
	if _quads.has(key):
		return _quads[key]
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.particles_anim_h_frames = frames
	mat.particles_anim_v_frames = frames
	mat.particles_anim_loop = false
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = load(DIR + texture)
	quad.material = mat
	_quads[key] = quad
	return quad

static func _burst(mesh: Mesh, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.mesh = mesh
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.anim_offset_max = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

static func _fade(from: Color, to: Color) -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, to)
	return ramp

static func _grow(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c

static func _drop(scene: Node, p: CPUParticles3D, at: Vector3) -> void:
	scene.add_child(p)
	p.global_position = at
	p.emitting = true
	scene.get_tree().create_timer(p.lifetime + 0.4).timeout.connect(p.queue_free)

## Namlu alevi: iki çapraz yüz, kısa ışık ve ince duman.
static func muzzle(scene: Node, from: Vector3, dir: Vector3, power := 1.0, light := true) -> void:
	if scene == null or not scene.is_inside_tree():
		return
	var glow := _burst(_puff("namlu.jpg", 0.62 * power, 2, true), 2, 0.055)
	glow.color = Color(1.0, 0.86, 0.66)
	glow.gravity = Vector3.ZERO
	glow.initial_velocity_min = 0.0
	glow.initial_velocity_max = 0.0
	_drop(scene, glow, from + dir * 0.12)
	var haze := _burst(_puff("duman.png", 0.75 * power, 4, false), 3, 0.8)
	haze.direction = dir
	haze.spread = 14.0
	haze.initial_velocity_min = 0.8
	haze.initial_velocity_max = 2.2
	haze.damping_min = 2.0
	haze.damping_max = 3.0
	haze.gravity = Vector3(0, 0.5, 0)
	haze.scale_amount_curve = _grow(0.35, 1.0)
	haze.color_ramp = _fade(Color(0.42, 0.40, 0.38, 0.24), Color(0.2, 0.2, 0.2, 0.0))
	_drop(scene, haze, from + dir * 0.2)
	if not light:
		return
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.38)
	lamp.light_energy = 7.0 * power
	lamp.omni_range = 9.0
	lamp.omni_attenuation = 1.6
	scene.add_child(lamp)
	lamp.global_position = from + dir * 0.3
	scene.get_tree().create_timer(0.06).timeout.connect(lamp.queue_free)

## İsabet: ince kan bulutu ve damlalar.
static func blood(scene: Node, at: Vector3, dir := Vector3.UP, amount := 1.0) -> void:
	if scene == null:
		return
	var mist := _burst(_puff("kan.png", 0.55 if amount <= 1.0 else 0.75, 2, false), roundi(5 * amount), 0.42)
	mist.direction = dir
	mist.spread = 46.0
	mist.initial_velocity_min = 0.6
	mist.initial_velocity_max = 2.4
	mist.gravity = Vector3(0, -5.0, 0)
	mist.scale_amount_curve = _grow(0.35, 1.0)
	mist.scale_amount_min = 0.6
	mist.color_ramp = _fade(Color(1, 1, 1, 0.9), Color(0.7, 0.7, 0.7, 0.0))
	_drop(scene, mist, at)

## Merminin duvara, betona ya da yere çarpması: toz ve kıvılcım.
static func impact(scene: Node, at: Vector3, normal: Vector3) -> void:
	if scene == null:
		return
	var dust := _burst(_puff("duman.png", 0.6, 4, false), 4, 0.7)
	dust.direction = normal
	dust.spread = 30.0
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.8
	dust.damping_min = 2.0
	dust.damping_max = 3.0
	dust.gravity = Vector3(0, 0.2, 0)
	dust.scale_amount_curve = _grow(0.3, 1.0)
	dust.color_ramp = _fade(Color(0.42, 0.39, 0.35, 0.5), Color(0.3, 0.28, 0.26, 0.0))
	_drop(scene, dust, at + normal * 0.05)
	var spark := _burst(_puff("namlu.jpg", 0.07, 2, true), 6, 0.3)
	spark.direction = normal
	spark.spread = 50.0
	spark.initial_velocity_min = 2.0
	spark.initial_velocity_max = 5.5
	spark.gravity = Vector3(0, -9.0, 0)
	spark.color_ramp = _fade(Color(1.0, 0.8, 0.5, 1.0), Color(1.0, 0.3, 0.05, 0.0))
	_drop(scene, spark, at + normal * 0.05)
