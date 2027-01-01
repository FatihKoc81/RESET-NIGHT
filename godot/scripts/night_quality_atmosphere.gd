extends Node3D
## Original camera-local ambient flecks and damp surface mist. One draw call.
## No physics, gameplay, permissions or external data; quality limits stay deterministic.
const Q := preload("res://scripts/graphics_quality.gd")
const MESH_SHADER := preload("res://shaders/night_air.gdshader")
var weather := "clear"
var interior := false
var count := 0

func _ready() -> void:
	var quality := Q.quality()
	count = [44, 100, 180][quality] if not interior else [20, 44, 76][quality]
	var rng := RandomNumberGenerator.new()
	rng.seed = 38132 + int(interior)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var material := ShaderMaterial.new()
	material.shader = MESH_SHADER
	material.set_shader_parameter("wet", weather in ["rain", "storm"])
	material.set_shader_parameter("mist", weather == "fog")
	material.set_shader_parameter("interior", interior)
	quad.material = material
	mm.mesh = quad
	mm.use_custom_data = true
	mm.instance_count = count
	for i in range(count):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-14,14),rng.randf_range(0.1,6.5),rng.randf_range(-14,14))))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var flecks := MultiMeshInstance3D.new()
	flecks.name = "AmbientAirBatch"
	flecks.multimesh = mm
	flecks.custom_aabb = AABB(Vector3(-160,-20,-160), Vector3(320,100,320))
	flecks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flecks)
	if interior:
		Sfx.loop("sea_air", self, -25.0)
