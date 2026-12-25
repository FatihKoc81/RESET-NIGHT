extends SceneTree
## Reset Night açılış videosu: oyunun kendi 3B karakol haritasında, oyunun kendi karakterleriyle
## çekilen sinematik. Godot Movie Maker ile kare kare kaydedilir:
##   godot --path godot --write-movie /tmp/cine/f.png --fixed-fps 30 --resolution 2400x1080 \
##         --script res://_tmp_cine.gd [-- <başlangıç_sn> <kare_sayısı>]
## Ses videoya burada eklenmez; anons (acilis_anonsu.wav) ffmpeg ile, oyunda ise ayrıca çalınır.
## Tüm hareketler zamanın fonksiyonudur, böylece herhangi bir saniyeden önizleme alınabilir.

const FPS := 30.0
const DURATION := 22.0
const MAP := "res://scenes/maps/Map3D.tscn"
const RAIDER := "res://scenes/enemies/HumanRaider.tscn"
const FONT_T := "res://assets/fonts/Anton-Regular.ttf"
const FONT_B := "res://assets/fonts/BarlowCondensed-SemiBold.ttf"
## Anonsun cümleleri ve başlangıç/bitiş saniyeleri (1.10.1 videosundaki altyazı zamanları).
const SUBS := [
	[3.02, 4.08, "BU BİR TATBİKAT DEĞİLDİR."],
	[4.08, 5.72, "Yıllık Arınma Gecesi birazdan başlıyor."],
	[5.72, 8.72, "Siren çaldığı andan şafağa kadar hiçbir kural geçerli değildir."],
	[9.06, 12.6, "Polis, itfaiye ve ambulans hizmetleri gece boyunca askıya alınmıştır."],
	[12.6, 15.3, "Kapılarınızı kilitleyin. Sevdiklerinizi koruyun."],
	[15.3, 16.6, "Tanrı hepimizi korusun."],
]

var start := 0.0
var frames := -1
var frame := 0
var map: Node3D
var cam: Camera3D
var raiders: Array = []
var guards: Array = []
var sub_label: Label
var bug: Control
var bug_dot: ColorRect
var title: Label
var title_sub: Label
var black: ColorRect
var red_flash: ColorRect
var rim: OmniLight3D
var fill: OmniLight3D
var ready_frames := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		start = float(args[0])
	if args.size() > 1:
		frames = int(args[1])
	# Yazılar 2400x1080 düzenine göre yerleşir; oyunun kendi ölçeklemesi kapatılır.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(2400, 1080)
	map = (load(MAP) as PackedScene).instantiate() as Node3D
	root.add_child(map)
	# Her plan ayrı çekilir; ateş, duman, kıvılcım ve lambalar planın kendi saniyesinden devam eder.
	for node in map.find_children("*", "CPUParticles3D", true, false):
		(node as CPUParticles3D).preprocess = 4.0
		(node as CPUParticles3D).restart()
	for node in map.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).material_override as ShaderMaterial
		if mat != null and mat.get_shader_parameter("evre") != null:
			mat.set_shader_parameter("kay", start + 6.0)
	map._time = start
	_unpack()
	var director := map.get_node_or_null("GameDirector")
	if director != null:
		director.queue_free()
	_sky()
	cam = Camera3D.new()
	cam.fov = 48.0
	cam.near = 0.1
	cam.far = 260.0
	map.add_child(cam)
	cam.make_current()
	_cast()
	_overlay()
	root.msaa_3d = Viewport.MSAA_2X
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

## Kareler ekran kartsız makinede çizilir; dokular baştan açılınca çekim beş kat hızlanır.
func _unpack() -> void:
	var cache := {}
	for mat in map.gercek.materials:
		for key in ["alb", "nor", "orm", "lm_a", "lm_b", "yon", "pano", "gurultu"]:
			var tex := mat.get_shader_parameter(key) as Texture2D
			if tex == null:
				continue
			if not cache.has(tex):
				var img := tex.get_image()
				if img.is_compressed():
					img.decompress()
				cache[tex] = ImageTexture.create_from_image(img)
			mat.set_shader_parameter(key, cache[tex])

func _sky() -> void:
	var env_node := map.get_node("WorldEnvironment") as WorldEnvironment
	var env := env_node.environment
	# Oyundaki gece göğünün aynısı (game_director.gd _setup_atmosphere).
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/gercek/harita/gok_gece.jpg")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	var moon := map.get_node_or_null("Moonlight") as DirectionalLight3D
	if moon != null:
		moon.directional_shadow_max_distance = 80.0
		moon.shadow_blur = 1.5

func _human(model: String, mask: int, weapon: String) -> Node3D:
	var h := (load(RAIDER) as PackedScene).instantiate() as Node3D
	h.set("model", model)
	h.set("mask_style", mask)
	h.set("weapon", weapon)
	map.add_child(h)
	return h

func _cast() -> void:
	# Arınma çetesi: LED maskeli (5, 6) ve klasik maskeli saldırganlar caddede yürür.
	var looks := [["raider_punk", 5, "bat"], ["raider_worker", 6, "pistol"], ["raider_casual", 2, "bat"], ["raider_punk_f", 5, "pistol"], ["boss_suit", 6, "shotgun"], ["raider_worker", 3, "bat"]]
	for i in range(looks.size()):
		var l: Array = looks[i]
		var r := _human(str(l[0]), int(l[1]), str(l[2]))
		raiders.append({"node": r, "lane": 24.4 + float(i % 3) * 1.25, "lag": float(i / 3) * 1.6 + float(i % 3) * 0.45})
	# Karakol nöbetçileri kum torbalarının arkasında, kapıya dönük.
	var spots := [[Vector3(-7.4, 0, 6.8), "swat"], [Vector3(-6.0, 0, 6.6), "defender_f"], [Vector3(6.4, 0, 6.8), "swat"], [Vector3(7.8, 0, 6.6), "survivor"]]
	for s in spots:
		var g := _human(str(s[1]), -2, "shotgun")
		g.position = s[0]
		g.rotation.y = 0.0
		guards.append(g)
	# Çeteyi arkadan kızıl yalayan ışık (yalnız videoda).
	rim = OmniLight3D.new()
	rim.light_color = Color(1.0, 0.2, 0.12)
	rim.light_energy = 3.0
	rim.omni_range = 9.0
	map.add_child(rim)
	# Yüzleri seçtiren soğuk sokak ışığı; duvarlara değmez.
	fill = OmniLight3D.new()
	fill.light_color = Color(0.78, 0.85, 1.0)
	fill.light_energy = 3.0
	fill.omni_range = 13.0
	fill.light_cull_mask &= ~2
	map.add_child(fill)

func _label(font_path: String, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	var f := FontFile.new()
	f.load_dynamic_font(ProjectSettings.globalize_path(font_path))
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	# Sinema kenar çizgileri hafif: 20:9 zaten geniş, yalnız ince siyah şerit.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0
		bar.anchor_bottom = 0.0 if top else 1.0
		bar.offset_top = 0.0 if top else -54.0
		bar.offset_bottom = 54.0 if top else 0.0
		ui.add_child(bar)
	# Sol üst yayın künyesi.
	bug = Control.new()
	bug.position = Vector2(90, 84)
	ui.add_child(bug)
	var plate := ColorRect.new()
	plate.color = Color(0.72, 0.04, 0.05, 0.92)
	plate.size = Vector2(470, 62)
	bug.add_child(plate)
	bug_dot = ColorRect.new()
	bug_dot.color = Color.WHITE
	bug_dot.size = Vector2(18, 18)
	bug_dot.position = Vector2(20, 22)
	bug.add_child(bug_dot)
	var bl := _label(FONT_T, 34, Color.WHITE, 0)
	bl.text = "ACİL DURUM YAYINI  •  CANLI"
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bl.position = Vector2(52, 4)
	bl.size = Vector2(420, 54)
	bug.add_child(bl)
	sub_label = _label(FONT_B, 54, Color(1.0, 0.97, 0.9), 10)
	sub_label.anchor_left = 0.12
	sub_label.anchor_right = 0.88
	sub_label.anchor_top = 1.0
	sub_label.anchor_bottom = 1.0
	sub_label.offset_top = -230.0
	sub_label.offset_bottom = -80.0
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(sub_label)
	red_flash = ColorRect.new()
	red_flash.color = Color(0.9, 0.02, 0.02, 0.0)
	red_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(red_flash)
	title = _label(FONT_T, 230, Color(0.96, 0.95, 0.92), 18)
	title.text = "RESET NIGHT"
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.offset_top = -90.0
	title.offset_bottom = -90.0
	ui.add_child(title)
	title_sub = _label(FONT_B, 60, Color(0.95, 0.25, 0.2), 8)
	title_sub.text = "BÖLÜM 1  •  KARAKOL"
	title_sub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_sub.offset_top = 120.0
	title_sub.offset_bottom = 120.0
	ui.add_child(title_sub)
	black = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(black)

static func sm(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _shot(t: float) -> void:
	var pos := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 48.0
	var shake := 0.03
	if t < 3.0:
		# Yanan arabanın arkasından caddeye ve karakol kapısına alçalan vinç çekimi.
		var u := sm(t / 3.0)
		pos = Vector3(35, 13, 34).lerp(Vector3(28, 6.0, 30), u)
		look = Vector3(4, 2, 10).lerp(Vector3(6, 2.5, 14), u)
		fov = 46.0
		shake = 0.0
	elif t < 5.72:
		# Cadde: yanan araba ve kapıya doğru süzülen alçak kamera.
		var u := sm((t - 3.0) / 2.72)
		pos = Vector3(31, 1.1, 31.5).lerp(Vector3(17, 1.4, 31), u)
		look = Vector3(25, 1.0, 25.5).lerp(Vector3(2, 2.6, 14), u)
		fov = 44.0
	elif t < 9.06:
		# Çete caddede kameraya doğru yürür; alçak açı, geri çekilen kamera.
		var u := (t - 5.72) / 3.34
		pos = Vector3(-7.8 + u * 1.0, 0.6, 25.7)
		look = Vector3(-17.0 + u * 5.0, 1.45, 25.4)
		fov = 40.0
		shake = 0.05
	elif t < 12.6:
		# Terk edilmiş polis aracı, dönen tepe lambaları; yavaş yörünge.
		var u := sm((t - 9.06) / 3.54)
		# Kamera aracın duvar tarafında; çete arkada caddeden geçer.
		var a := lerpf(2.25, 3.45, u)
		var c := Vector3(-11.0, 0.9, 19.0)
		pos = c + Vector3(sin(a) * 5.6, 1.0 + u * 0.6, cos(a) * 5.6)
		look = c
		fov = 46.0
	elif t < 15.3:
		# Karakolun içi: nöbetçilerin arkasından kapıya doğru ilerleyen kamera.
		var u := sm((t - 12.6) / 2.7)
		pos = Vector3(-8.9, 1.95, 3.2).lerp(Vector3(-8.0, 1.75, 5.0), u)
		look = Vector3(-2.0, 1.7, 16.0)
		fov = 50.0
	elif t < 17.2:
		# Komuta binasının üstünden: projektörler kızarır, alarm.
		var u := sm((t - 15.3) / 1.9)
		pos = Vector3(-16, 10, -26).lerp(Vector3(-11, 8, -21), u)
		look = Vector3(0, 2, 6)
		fov = 52.0
		shake = 0.02
	else:
		# Başlık: kapının önünden yükselen geniş plan.
		var u := sm((t - 17.2) / 4.8)
		pos = Vector3(0, 3.2, 29.6).lerp(Vector3(0, 6.4, 30.4), u)
		look = Vector3(0, 3.5, 2).lerp(Vector3(0, 2.0, 0), u)
		fov = 50.0
		shake = 0.0
	var n := Vector3(sin(t * 1.7) + sin(t * 3.1) * 0.5, sin(t * 2.3 + 1.0) * 0.6, sin(t * 1.3 + 2.0)) * shake
	cam.fov = fov
	cam.global_position = pos + n
	cam.look_at(look + n * 0.5, Vector3.UP)

func _actors(t: float) -> void:
	# Çete -30'dan +6'ya yürür (x yönünde, z ≈ 25 caddede).
	for r in raiders:
		var node: Node3D = r["node"]
		var tt := t - 5.0 - float(r["lag"])
		var x := -17.5 + maxf(0.0, tt) * 1.6
		node.position = Vector3(x, 0.0, float(r["lane"]))
		node.rotation.y = -PI * 0.5
		node.visible = t >= 4.0
		if node.has_method("locomotion"):
			node.locomotion(1.6 if tt > 0.0 else 0.0, false)
	rim.position = Vector3(-17.5 + maxf(0.0, t - 5.0) * 1.6 - 3.5, 2.2, 25.0)
	fill.position = Vector3(-8.0, 3.2, 23.0) if t < 12.6 else Vector3(-9.5, 3.4, 9.5)
	for g in guards:
		if g.has_method("locomotion"):
			g.locomotion(0.0, true)
	if map.has_method("set_alarm"):
		map.set_alarm(t >= 15.3)

func _ui(t: float) -> void:
	# Kararmalar: açılış, sahne geçişlerinde çok kısa siyah, sonda kapanış.
	var a := 1.0 - sm(t / 0.9)
	for cut in [3.0, 5.72, 9.06, 12.6, 15.3, 17.2]:
		var d := absf(t - cut)
		if d < 0.1:
			a = maxf(a, 1.0 - d / 0.1)
	a = maxf(a, sm((t - 21.0) / 1.0))
	black.color.a = a
	bug.visible = t < 17.2
	bug_dot.visible = int(t * 2.0) % 2 == 0
	var text := ""
	var alpha := 0.0
	for s in SUBS:
		if t >= float(s[0]) and t < float(s[1]):
			text = str(s[2])
			alpha = minf(1.0, (t - float(s[0])) / 0.12)
	sub_label.text = text
	sub_label.modulate.a = alpha
	var flash := 0.0
	if t >= 15.3 and t < 17.2:
		flash = 0.16 * (0.5 + 0.5 * sin(t * 18.0))
	if t >= 17.6 and t < 18.2:
		flash = maxf(flash, 0.45 * (1.0 - (t - 17.6) / 0.6))
	red_flash.color.a = flash
	title.modulate.a = sm((t - 17.6) / 0.35) * (1.0 - sm((t - 21.0) / 0.8))
	title.scale = Vector2.ONE
	title.pivot_offset = title.size * 0.5
	var grow := 1.0 + 0.04 * sm((t - 17.6) / 4.0)
	title.scale = Vector2(grow, grow)
	title_sub.modulate.a = sm((t - 18.6) / 0.5) * (1.0 - sm((t - 21.0) / 0.8))

func _process(_delta: float) -> bool:
	if frame < 4:
		# Haritanın açtığı oyun yöneticisi ve arayüzü videoda olmaz.
		for d in root.get_tree().get_nodes_in_group("director"):
			d.queue_free()
		var gd := map.get_node_or_null("GameDirector")
		if gd != null:
			gd.queue_free()
	# İlk kareler: modellerin yüklenmesi ve gölge haritalarının oturması için bekle (kayda girer,
	# ffmpeg tarafında atılır: ilk 8 kare).
	var t := start + maxf(0.0, float(frame - 8)) / FPS
	_shot(t)
	_actors(t)
	_ui(t)
	frame += 1
	var total := frames if frames > 0 else int(DURATION * FPS)
	if frame >= total + 8:
		quit()
	return false
