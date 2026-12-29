extends RefCounted
## User-selectable 3D internal render scale, independent of UI and gameplay.
const PATH := "user://graphics_settings.cfg"
const SCALES := [0.60,0.80,1.0]
const NAMES := ["Düşük (%60)","Orta (%80)","Yüksek (%100)"]
static func selected()->int:
	var cfg:=ConfigFile.new()
	if cfg.load(PATH)!=OK: return 0
	var value:Variant=cfg.get_value("graphics","resolution",0)
	return int(value) if typeof(value)==TYPE_INT and value>=0 and value<3 else 0
static func save(value:int)->bool:
	if value<0 or value>=3: return false
	var cfg:=ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("graphics","resolution",value)
	return cfg.save(PATH)==OK
static func scale()->float:
	return SCALES[selected()]
static func apply(viewport:Viewport)->void:
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale=scale()
