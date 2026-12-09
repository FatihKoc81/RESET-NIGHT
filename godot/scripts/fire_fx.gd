extends Node3D
## Yangın: alev billboard'ları, titreyen ışık, kıvılcımlar ve duman sütunu. FireFx.create(boyut).

const FLAME_SHADER := preload("res://shaders/flame.gdshader")
const SMOKE_SHADER := preload("res://shaders/smoke.gdshader")

static var _noise: NoiseTexture2D
static var _ember_mat: StandardMaterial3D
static var _ember_mesh: QuadMesh

var light: OmniLight3D
var base_energy := 3.0
var _t := 0.0
var _seed := 0.0

static func noise() -> NoiseTexture2D:
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = fn
	return _noise

static func create(size: float = 1.0, with_smoke: bool = true, with_light: bool = true) -> Node3D:
	var fire: Node3D = new()
	fire.name = "Fire"
	fire._seed = randf() * 10.0
	for i in 3:
		var q := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		var w := size * (1.0 - 0.18 * float(i))
		mesh.size = Vector2(w * 1.05, w * 1.7)
		q.mesh = mesh
		var m := ShaderMaterial.new()
		m.shader = FLAME_SHADER
		m.set_shader_parameter("noise_tex", noise())
		m.set_shader_parameter("seed", randf() * 10.0)
		m.set_shader_parameter("speed", randf_range(0.85, 1.25))
		m.set_shader_parameter("intensity", 0.9 - 0.12 * float(i))
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(randf_range(-0.25, 0.25) * size, w * 0.8, randf_range(-0.25, 0.25) * size)
		fire.add_child(q)
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.18)
		fire.base_energy = 1.7 + 1.1 * size
		l.light_energy = fire.base_energy
		l.omni_range = 5.0 + 4.5 * size
		l.omni_attenuation = 1.4
		l.position = Vector3(0, 0.9 * size + 0.3, 0)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		l.distance_fade_length = 8.0
		fire.add_child(l)
		fire.light = l
	if _ember_mat == null:
		_ember_mat = StandardMaterial3D.new()
		_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ember_mat.albedo_color = Color(3.0, 1.3, 0.35)
		_ember_mat.vertex_color_use_as_albedo = true
		_ember_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ember_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_ember_mesh = QuadMesh.new()
		_ember_mesh.size = Vector2(0.035, 0.035)
	var embers := CPUParticles3D.new()
	embers.amount = int(10 + 10 * size)
	embers.lifetime = 2.2
	embers.mesh = _ember_mesh
	embers.material_override = _ember_mat
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.45 * size
	embers.direction = Vector3.UP
	embers.spread = 25.0
	embers.initial_velocity_min = 0.8
	embers.initial_velocity_max = 2.2
	embers.gravity = Vector3(0.35, 0.6, 0.1)
	embers.damping_min = 0.2
	embers.damping_max = 0.6
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 0.3, 0.1, 0))
	embers.color_ramp = ramp
	embers.position = Vector3(0, 0.6 * size, 0)
	fire.add_child(embers)
	if with_smoke:
		for i in 2:
			var s := MeshInstance3D.new()
			var sm := QuadMesh.new()
			sm.size = Vector2(3.2 * size + 1.0, 7.5 * size + 2.0)
			s.mesh = sm
			var mat := ShaderMaterial.new()
			mat.shader = SMOKE_SHADER
			mat.set_shader_parameter("noise_tex", noise())
			mat.set_shader_parameter("seed", randf() * 10.0)
			mat.set_shader_parameter("density", 0.7 - 0.25 * float(i))
			s.material_override = mat
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.position = Vector3(0.2 * float(i), sm.size.y * 0.5 + 0.4 * size, -0.15 * float(i))
			s.sorting_offset = -1.0
			fire.add_child(s)
	return fire

func _process(delta: float) -> void:
	if light == null:
		return
	_t += delta
	var f := sin(_t * 11.0 + _seed) * 0.5 + sin(_t * 23.0 + _seed * 2.0) * 0.3 + sin(_t * 5.3) * 0.2
	light.light_energy = base_energy * (0.82 + 0.18 * f)
