extends RefCounted
class_name CityKit
## Quaternius "Downtown City MegaKit" (CC0) parçaları: dokulu binalar, cadde ve kaldırımlar.
## Kaynak sürümde boya/aşınma maskesi vertex renginde durduğu için içe aktarılan malzemelerde
## vertex rengi albedo olarak kapatılır (yoksa her yüzey kırmızıya boyanır).

const DIR := "res://assets/city/"
static var _scenes := {}
static var _meshes := {}

static func scene(piece: String) -> PackedScene:
	if not _scenes.has(piece):
		_scenes[piece] = load(DIR + piece + ".gltf") as PackedScene
	return _scenes[piece]

static func mesh(piece: String) -> Mesh:
	if _meshes.has(piece):
		return _meshes[piece]
	var packed := scene(piece)
	var result: Mesh = null
	if packed != null:
		var inst := packed.instantiate()
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			result = (node as MeshInstance3D).mesh
			break
		inst.free()
	if result != null:
		for i in range(result.get_surface_count()):
			var mat := result.surface_get_material(i) as BaseMaterial3D
			if mat != null:
				mat.vertex_color_use_as_albedo = false
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_meshes[piece] = result
	return result

## Tek bir parça (bina, bariyer vb.) yerleştirir.
static func place(parent: Node, piece: String, pos: Vector3, yaw_deg := 0.0, visibility := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = piece
	node.mesh = mesh(piece)
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	if visibility > 0.0:
		node.visibility_range_end = visibility
		node.visibility_range_end_margin = 8.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(node)
	return node

## Aynı parçayı çok kez çizer (tek çizim çağrısı; cadde, kaldırım).
static func tile(parent: Node, piece: String, transforms: Array) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh(piece)
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = piece + "_Tiles"
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func xform(pos: Vector3, yaw_deg := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)

## Parçanın dönüşüm sonrası dünya AABB'si (çarpışma kutusu için).
static func world_aabb(piece: String, pos: Vector3, yaw_deg: float) -> AABB:
	var m := mesh(piece)
	if m == null:
		return AABB(pos, Vector3.ZERO)
	return xform(pos, yaw_deg) * m.get_aabb()
