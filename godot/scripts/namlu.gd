extends Node3D
## Namlu alevi: silahın ucunda durur, atışta birkaç kare görünür. Yandan uzun alev, önden yıldız,
## oyuncuda ayrıca kısa ışık ve ince duman.

const DIR := "res://assets/gercek/efekt/"
const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D yan : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D on : source_color, filter_linear_mipmap, repeat_disable;
uniform float kare = 0.0;
uniform float guc = 1.0;
varying flat float yildiz;
void vertex() {
	yildiz = UV2.x;
	if (UV2.x > 0.5) {
		vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0);
		float a = kare * 1.7;
		vec2 k = vec2(cos(a) * VERTEX.x - sin(a) * VERTEX.y, sin(a) * VERTEX.x + cos(a) * VERTEX.y) * length(MODEL_MATRIX[1].xyz);
		POSITION = PROJECTION_MATRIX * vec4(c.xyz + vec3(k, 0.06), 1.0);
	}
}
void fragment() {
	vec2 uv = clamp(UV, 0.01, 0.99);
	vec3 c = yildiz > 0.5 ? texture(on, (uv + vec2(mod(kare, 2.0), floor(kare / 2.0))) * 0.5).rgb : texture(yan, vec2(uv.x, (uv.y + kare) * 0.25)).rgb;
	ALBEDO = c * guc;
	ALPHA = 1.0;
}
"""
static var _mesh: ArrayMesh
static var _shader: Shader
var _mat: ShaderMaterial
var _flame: MeshInstance3D
var _lamp: OmniLight3D
var _smoke: CPUParticles3D
var _left := 0.0
var _smoke_left := 0.0
var _power := 1.0

func _ready() -> void:
	if _mesh == null:
		_shader = Shader.new()
		_shader.code = CODE
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for turn in range(3):
			var side := Vector3.UP.rotated(Vector3.BACK, PI * float(turn) / 3.0)
			for corner in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, -1), Vector2(1, 1), Vector2(0, 1)]:
				st.set_uv(Vector2(corner.x, corner.y * 0.5 + 0.5))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(side * corner.y * 0.1 + Vector3(0, 0, -corner.x * 0.62 + 0.03))
		for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_uv(Vector2(corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5))
			st.set_uv2(Vector2(1, 0))
			st.add_vertex(Vector3(corner.x * 0.34, corner.y * 0.34, -0.06))
		_mesh = st.commit()
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("yan", load(DIR + "namlu_yan.jpg"))
	_mat.set_shader_parameter("on", load(DIR + "namlu.jpg"))
	_flame = MeshInstance3D.new()
	_flame.mesh = _mesh
	_flame.material_override = _mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.custom_aabb = AABB(Vector3(-1, -1, -1.5), Vector3(2, 2, 2.5))
	_flame.visibility_range_end = 80.0
	_flame.visible = false
	add_child(_flame)
	set_process(false)

func flash(power := 1.0, light := false) -> void:
	_power = power
	_left = 0.05
	_flame.visible = true
	_flame.scale = Vector3(1, 1, randf_range(0.8, 1.25)) * power
	_mat.set_shader_parameter("kare", float(randi() % 4))
	_mat.set_shader_parameter("guc", randf_range(1.5, 2.1))
	if light:
		if _lamp == null:
			_build_player_parts()
		_lamp.visible = true
		_lamp.light_energy = randf_range(4.5, 6.5) * power
		_smoke.emitting = true
		_smoke_left = 0.16
	set_process(true)

func _build_player_parts() -> void:
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.38)
	_lamp.omni_range = 9.0
	_lamp.omni_attenuation = 1.5
	_lamp.position = Vector3(0, 0.05, -0.35)
	add_child(_lamp)
	_smoke = CPUParticles3D.new()
	_smoke.amount = 10
	_smoke.lifetime = 0.9
	_smoke.local_coords = false
	_smoke.mesh = preload("res://scripts/efekt.gd")._puff("duman.png", 0.6, 4, false)
	_smoke.angle_min = -180.0
	_smoke.angle_max = 180.0
	_smoke.anim_offset_max = 1.0
	_smoke.direction = Vector3.FORWARD
	_smoke.spread = 16.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.8
	_smoke.damping_min = 1.6
	_smoke.damping_max = 2.6
	_smoke.gravity = Vector3(0.1, 0.55, 0)
	_smoke.scale_amount_curve = preload("res://scripts/efekt.gd")._grow(0.25, 1.0)
	_smoke.color_ramp = preload("res://scripts/efekt.gd")._fade(Color(0.5, 0.48, 0.46, 0.16), Color(0.25, 0.25, 0.25, 0.0))
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.emitting = false
	add_child(_smoke)

func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_flame.visible = false
			if _lamp != null:
				_lamp.visible = false
	if _smoke_left > 0.0:
		_smoke_left -= delta
		if _smoke_left <= 0.0:
			_smoke.emitting = false
	if _left <= 0.0 and _smoke_left <= 0.0:
		set_process(false)
