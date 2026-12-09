extends StaticBody3D

const PROPS := preload("res://scripts/props_kit.gd")
const CHAR_SHADER := preload("res://shaders/character.gdshader")

@export var health := 90.0

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

func _ready() -> void:
    # Kutu yerine çivili tahta barikat modeli (çarpışma kutusu aynı kalır).
    var mesh_node := get_node_or_null("Mesh") as MeshInstance3D
    if mesh_node == null:
        return
    if _mesh == null:
        _mesh = PROPS.get_kit("barricade").commit()
        _mat = ShaderMaterial.new()
        _mat.shader = CHAR_SHADER
        _mat.set_shader_parameter("grain", 0.12)
        _mat.set_shader_parameter("grime", 0.3)
        _mat.set_shader_parameter("rim_strength", 0.0)
        _mat.set_shader_parameter("wet", 0.8)
    mesh_node.mesh = _mesh
    mesh_node.material_override = _mat
    mesh_node.position = Vector3.ZERO

func burn(amount: float) -> void:
    health -= amount
    if health <= 0.0:
        queue_free()
    else:
        var saver := get_node_or_null("/root/SaveManager")
        if is_instance_valid(saver):
            saver.save_game()
