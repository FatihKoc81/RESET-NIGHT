extends RefCounted
## Telefonda akıcılık için sahne ayarları. game_director harita kurulduktan sonra apply() çağırır.
## Compatibility renderer'da bir nesneye değen her ışık o nesneyi bir kez daha çizdirir; gölgeli
## ışıklar sahneyi baştan çizer. Bu yüzden: dev bina modellerini sokak ışıklarından ayırır,
## uzaktaki ışıkları söndürür, gölgeleri ucuzlatır, küre/silindir ve partikül sayısını azaltır.

const Resolution := preload("res://scripts/resolution_settings.gd")
const BUILDING_LAYER := 2
const LIGHT_FADE_BEGIN := 20.0
const LIGHT_FADE_BEGIN_MOBILE := 15.0
const LIGHT_FADE_LENGTH := 6.0

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

static func apply(root: Node) -> void:
	if root == null:
		return
	var mobile := is_mobile()
	var viewport:=root.get_viewport()
	Resolution.apply(viewport)
	print("RN_RENDER_SETTINGS preset=%d scale=%.2f viewport=%s"%[Resolution.selected(),viewport.scaling_3d_scale,viewport.get_visible_rect().size])
	for node in root.find_children("*", "MeshInstance3D", true, false):
		_tune_mesh(node as MeshInstance3D)
	for node in root.find_children("*", "Light3D", true, false):
		_tune_light(node as Light3D, mobile)
	if mobile:
		for node in root.find_children("*", "CPUParticles3D", true, false):
			var particles := node as CPUParticles3D
			particles.amount = maxi(4, int(particles.amount * 0.6))
		if root.get_node_or_null("KareBekcisi") == null:
			var guard := preload("res://scripts/frame_guard.gd").new()
			guard.name = "KareBekcisi"
			guard.configure(Resolution.scale())
			root.add_child(guard)

static func is_building(mesh_instance: MeshInstance3D) -> bool:
	var node: Node = mesh_instance
	for i in range(6):
		if node == null:
			break
		if String(node.name).begins_with("Building") or node.scene_file_path.get_file().begins_with("Building"):
			return true
		node = node.get_parent()
	var mesh := mesh_instance.mesh
	return mesh != null and (mesh.resource_name.begins_with("Building") or mesh.resource_path.get_file().begins_with("Building"))

static func _tune_mesh(mesh_instance: MeshInstance3D) -> void:
	if is_building(mesh_instance):
		# Binaları yalnız ay ışığı ve ortam ışığı aydınlatır; sokak lambaları bu katmanı görmez.
		mesh_instance.layers = 1 << (BUILDING_LAYER - 1)
	var mesh := mesh_instance.mesh
	if mesh is SphereMesh:
		var sphere := mesh as SphereMesh
		sphere.radial_segments = mini(sphere.radial_segments, 14)
		sphere.rings = mini(sphere.rings, 7)
	elif mesh is CylinderMesh:
		var cylinder := mesh as CylinderMesh
		cylinder.radial_segments = mini(cylinder.radial_segments, 12)
		cylinder.rings = 0
	elif mesh is CapsuleMesh:
		var capsule := mesh as CapsuleMesh
		capsule.radial_segments = mini(capsule.radial_segments, 12)
		capsule.rings = mini(capsule.rings, 4)

static func _tune_light(light: Light3D, mobile: bool) -> void:
	if light is DirectionalLight3D:
		var moon := light as DirectionalLight3D
		# Tek parça gölge haritası: dört parçalı PSSM sahneyi dört kez daha çizer.
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		moon.directional_shadow_max_distance = 22.0 if mobile else 30.0
		moon.shadow_blur = 1.0
		return
	if is_flashlight(light):
		if mobile:
			light.shadow_enabled = false
		return
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_BEGIN_MOBILE if mobile else LIGHT_FADE_BEGIN
	light.distance_fade_length = LIGHT_FADE_LENGTH
	# Lambaların sabit yüzeydeki ışığı haritaya pişmiştir (gercek_harita.gd): canlı eşleri yalnız insan ve araçları aydınlatır.
	if light.has_meta("pismis"):
		light.light_cull_mask &= ~(1 << (BUILDING_LAYER - 1))

static func is_flashlight(light: Light3D) -> bool:
	var script := light.get_script() as Script
	return script != null and script.resource_path.ends_with("flashlight.gd")
