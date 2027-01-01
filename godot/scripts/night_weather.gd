extends Node3D
## 20 Temmuz gecelerinin havası: clear / rain / storm / fog. Telefon için ucuz tutulur:
## yağmur tek ağ ve tek çizim çağrısıdır, damlaları gölgelendirici oynatır; ışık eklenmez.

const RAIN := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float fall = 21.0;
uniform vec2 slant = vec2(2.4, 0.8);
varying float fade;
void vertex() {
	vec3 box = vec3(22.0, 12.0, 22.0);
	vec3 drift = vec3(slant.x, -fall, slant.y);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 at = mod(VERTEX + drift * TIME - eye, box) - box * 0.5 + eye;
	vec3 along = normalize(drift);
	vec3 side = normalize(cross(along, at - eye) + vec3(0.000001));
	at += side * (UV.x - 0.5) * 0.016 + along * (UV.y - 0.5) * 0.62;
	float far = distance(at, eye);
	fade = smoothstep(0.7, 2.2, far) * (1.0 - smoothstep(8.0, 11.0, far)) * step(0.02, at.y);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.52, 0.62, 0.78);
	ALPHA = fade * 0.31 * (1.0 - smoothstep(0.18, 0.50, abs(UV.x - 0.5))) * smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
}
"""

var kind := "clear"
var dark := false
var _env: Environment
var _moon: DirectionalLight3D
var _moon_base := 0.22
var _ambient_base := 0.75
var _flash := 0.0
var _next_flash := 5.0
var _thunder_in := -1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	var world := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	_moon = get_parent().get_node_or_null("Moonlight") as DirectionalLight3D
	if world != null:
		# Sahne yeniden açılınca önceki gecenin havası kalmasın diye ortamın kopyası kullanılır.
		_env = world.environment.duplicate() as Environment
		world.environment = _env
	if _env == null or _moon == null:
		set_process(false)
		return
	# Karartmada yol yine seçilsin: ay kalır, şehir ışığı gider.
	if dark:
		_env.ambient_light_energy *= 0.74
		_env.tonemap_exposure *= 0.94
	match kind:
		"fog":
			_env.fog_density = 0.05
			_env.fog_sky_affect = 0.96
			_env.fog_height_density = 0.12
			_moon.light_energy *= 0.8
		"rain":
			_env.fog_density = 0.017
			_env.fog_sky_affect = 0.75
		"storm":
			_env.fog_density = 0.021
			_env.fog_sky_affect = 0.8
			_moon.light_energy *= 0.85
	_moon_base = _moon.light_energy
	_ambient_base = _env.ambient_light_energy
	if kind in ["rain", "storm"]:
		var grade := preload("res://scripts/graphics_quality.gd").quality()
		_make_rain(int((260 if kind == "rain" else 380) * [0.48,0.78,1.0][grade]))
		Sfx.loop("rain", self, -15.0 if kind == "rain" else -11.0)
	set_process(kind == "storm")

func _make_rain(drops: int) -> void:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for i in range(drops):
		var at := Vector3(_rng.randf() * 22.0, _rng.randf() * 12.0, _rng.randf() * 22.0)
		var base := points.size()
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			points.append(at)
			uvs.append(corner)
		order.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	var shader := Shader.new()
	shader.code = RAIN
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if kind == "storm":
		mat.set_shader_parameter("slant", Vector2(7.5, 2.0))
		mat.set_shader_parameter("fall", 24.0)
	mesh.surface_set_material(0, mat)
	var node := MeshInstance3D.new()
	node.name = "Rain"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _process(delta: float) -> void:
	var director := get_tree().get_first_node_in_group("director")
	if is_instance_valid(director) and bool(director.finished):
		set_process(false)
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = _rng.randf_range(6.0, 15.0)
		_flash = 1.0
		_thunder_in = _rng.randf_range(0.35, 1.7)
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			Sfx.play("thunder", _rng.randf_range(-9.0, -4.0), 0.12)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.1)
		# İki kısa çakış: ilki sönerken ikincisi parlar.
		var beat := (0.24 if MobileInputManager.low_motion else 1.0) * _flash * (1.0 if fmod(_flash * 5.0, 1.0) > 0.35 else 0.35)
		_moon.light_energy = _moon_base + beat * 1.4
		_env.ambient_light_energy = _ambient_base + beat * 0.5
		var baked: Node = get_parent().get("gercek")
		if is_instance_valid(baked):
			baked.ek_isik(Vector3(0.55, 0.62, 0.8) * beat * 0.45)
