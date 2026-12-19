extends StaticBody3D
## Çakma tahta barikat: iki dikme, eğri çakılmış tahtalar ve çapraz destek.
## Malzemeler bütün barikatlarda ortaktır, böylece telefonda ek shader derlenmez.

@export var health := 90.0

static var _wood: Array[StandardMaterial3D] = []
static var _post_material: StandardMaterial3D

func _ready() -> void:
    _build_visual()

func burn(amount: float) -> void:
    health -= amount
    if health <= 0.0:
        queue_free()
    else:
        var saver := get_node_or_null("/root/SaveManager")
        if is_instance_valid(saver):
            saver.request_save()

static func _materials() -> void:
    if not _wood.is_empty():
        return
    var grain := FastNoiseLite.new()
    grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    grain.frequency = 0.02
    var texture := NoiseTexture2D.new()
    texture.width = 128
    texture.height = 128
    texture.seamless = true
    texture.noise = grain
    var ramp := Gradient.new()
    ramp.set_color(0, Color(0.6, 0.6, 0.6))
    ramp.set_color(1, Color(1.0, 1.0, 1.0))
    texture.color_ramp = ramp
    for tint in [Color(0.33, 0.22, 0.14), Color(0.27, 0.19, 0.13), Color(0.38, 0.27, 0.17)]:
        var material := StandardMaterial3D.new()
        material.albedo_color = tint
        material.albedo_texture = texture
        # Uzunlamasına damar görüntüsü.
        material.uv1_scale = Vector3(6.0, 0.6, 1.0)
        material.roughness = 0.88
        _wood.append(material)
    _post_material = StandardMaterial3D.new()
    _post_material.albedo_color = Color(0.2, 0.14, 0.1)
    _post_material.albedo_texture = texture
    _post_material.roughness = 0.92

func _build_visual() -> void:
    _materials()
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(str(get_instance_id()))
    for x in [-1.25, 1.25]:
        _piece(Vector3(x, 0.8, -0.06), Vector3(0.14, 1.6, 0.14), Vector3.ZERO, _post_material)
    var heights := [0.32, 0.68, 1.02, 1.36]
    for i in range(heights.size()):
        var tilt := rng.randf_range(-4.0, 4.0)
        var width := 3.0 + rng.randf_range(-0.15, 0.2)
        var offset := rng.randf_range(-0.12, 0.12)
        _piece(Vector3(offset, heights[i], 0.05), Vector3(width, 0.24, 0.05), Vector3(0, 0, tilt), _wood[i % _wood.size()])
    # Çapraz destek.
    _piece(Vector3(0.0, 0.84, 0.1), Vector3(2.9, 0.16, 0.04), Vector3(0, 0, 24.0 + rng.randf_range(-3.0, 3.0)), _wood[1])

func _piece(pos: Vector3, size: Vector3, rotation_deg: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh_instance.mesh = box
    mesh_instance.material_override = material
    add_child(mesh_instance)
    mesh_instance.position = pos
    mesh_instance.rotation_degrees = rotation_deg
