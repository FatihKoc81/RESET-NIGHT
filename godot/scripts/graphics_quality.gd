extends RefCounted
## Device-local preference, separate from saves, profile and the menu's settings.cfg.
## Missing, invalid and older preferences all start at Low.
const PATH := "user://graphics_settings.cfg"
const LOW := 0
const MEDIUM := 1
const HIGH := 2
const NAMES := ["Düşük", "Orta", "Yüksek"]
const SCALES := [0.60, 0.80, 1.0]

static func quality() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return LOW
	var value: Variant = cfg.get_value("graphics", "quality", LOW)
	if typeof(value) != TYPE_INT or value < LOW or value > HIGH:
		return LOW
	return int(value)

static func save_quality(value: int) -> bool:
	if value < LOW or value > HIGH:
		return false
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("graphics", "quality", value)
	return cfg.save(PATH) == OK

static func render_scale(value: int) -> float:
	return SCALES[clampi(value, LOW, HIGH)]

static func configure_viewport(viewport: Viewport, value: int) -> void:
	# UI continues rendering at full resolution, only the 3D buffer changes.
	viewport.scaling_3d_scale = render_scale(value)
	viewport.mesh_lod_threshold = [4.0, 2.0, 1.0][value]
	viewport.msaa_3d = Viewport.MSAA_DISABLED if value < HIGH else Viewport.MSAA_2X


# Independent, device-local camera preference; old saves are never migrated.
static func first_person() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	return bool(cfg.get_value("graphics", "first_person", false))

static func save_first_person(value: bool) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("graphics", "first_person", value)
	return cfg.save(PATH) == OK
