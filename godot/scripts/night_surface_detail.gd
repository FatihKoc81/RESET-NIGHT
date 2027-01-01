extends RefCounted
## A shared texture, generated on the device, with no external asset or new disk data.
## It augments existing licensed artwork, not the material's authored albedo.
static var _normal: NoiseTexture2D
static var _materials := {}
static func grain() -> NoiseTexture2D:
	if _normal == null:
		var noise := FastNoiseLite.new()
		noise.seed = 77383
		noise.frequency = 0.18
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_normal = NoiseTexture2D.new()
		_normal.width = 128
		_normal.height = 128
		_normal.seamless = true
		_normal.as_normal_map = true
		_normal.bump_strength = 2.0
		_normal.noise = noise
	return _normal

static func apply_actor(root: Node3D, high: bool) -> void:
	# Reuse one converted material per original. Keep textures, palette and skeleton.
	for instance in root.find_children("*", "MeshInstance3D", true, false):
		var mi := instance as MeshInstance3D
		if mi.mesh == null: continue
		for index in range(mi.mesh.get_surface_count()):
			var src := mi.get_active_material(index) as StandardMaterial3D
			if src == null or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			var key := "%s:%s" % [src.get_instance_id(), high]
			if not _materials.has(key):
				var mat := src.duplicate() as StandardMaterial3D
				mat.roughness = clampf(src.roughness*.92, .32, .98)
				mat.metallic_specular = clampf(src.metallic_specular*.86, .20, .72)
				if not src.normal_enabled and high:
					mat.normal_enabled = true
					mat.normal_texture = grain()
					mat.normal_scale = .16
				_materials[key] = mat
			mi.set_surface_override_material(index, _materials[key])
