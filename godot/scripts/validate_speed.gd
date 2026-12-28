extends SceneTree
## Hız karşılaştırması: aynı makinede, aynı noktadan, aynı sayıda insanla kare süresi ve çizim yükü.
## godot --path godot --rendering-driver opengl3 --script res://scripts/validate_speed.gd -- <etiket> <bölümler>
func _initialize() -> void:
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for c in args[1].split(","):
		await _night(args[0], int(c))
	quit(0)

func _night(tag: String, chapter: int) -> void:
	var net := root.get_node("NetworkManager")
	net.chapter = chapter
	net.set_player_side("defense")
	Engine.set_meta("rn_anons_heard", true)
	root.get_node("SaveManager")._busy = true
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(6)
	var d := get_first_node_in_group("director")
	var p: Node3D = get_first_node_in_group("player")
	d.skip_intro()
	p.invulnerable = 99999.0
	var spawner := current_scene.get_node("EnemySpawner")
	spawner.timer = 99999.0
	seed(7)
	if tag.contains("acik"):
		_unpack(tag)
	var base := Vector3(0, .05, 10.5) if not d.harbor else Vector3(0, .05, -15.5)
	var kinds := ["walker", "runner", "gunner", "walker", "runner", "gunner", "walker", "runner"]
	for i in range(kinds.size()):
		var e: Node3D = spawner.spawn_one(kinds[i])
		if e == null:
			continue
		e.set_physics_process(false)
		e.global_position = base + Vector3(-6.0 + 1.7 * i, 0, -1.0 - 1.3 * (i % 3))
		e.rotation.y = PI
	for ally in get_nodes_in_group("allies"):
		ally.set_physics_process(false)
	p.global_position = base + Vector3(1.2, 0.1, 7.5)
	if tag.contains("ayikla"):
		await _ayikla(tag, chapter, p)
		return
	var views := [0.0, PI * 0.5, PI, -PI * 0.5]
	for k in range(views.size()):
		p.rotation.y = views[k]
		await frames(6)
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in range(16):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		print("HIZ %s yil=%d yon=%d kare_ms=%.1f cizim=%d nesne=%d ucgen=%d doku_mb=%.0f gpu_mb=%.0f" % [tag, chapter, k, times[times.size() / 2],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])

## Ekran kartsız bilgisayar ASTC/BPTC dokuyu yazılımla çözer, telefon çözmez: sıkıştırmanın payını ayırmak için
## harita dokularını açık hale getirir. "duz": gölgelendirici yalnız kaplama çizer.
func _unpack(tag: String) -> void:
	var map := get_first_node_in_group("karakol_map")
	if map == null or map.get("gercek") == null:
		return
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
		if tag.contains("duz"):
			var sh := Shader.new()
			sh.code = "shader_type spatial; render_mode unshaded; uniform sampler2D alb : filter_linear_mipmap, repeat_enable; void fragment(){ ALBEDO = texture(alb, UV).rgb * 0.3; }"
			mat.shader = sh

## Yükü parçalarına ayırır: her satırda tek şey kapatılır, kare süresinin ne kadar düştüğü o parçanın payıdır.
func _olc(p: Node3D) -> float:
	var toplam := 0.0
	for yon in [0.0, PI]:
		p.rotation.y = yon
		await frames(3)
		var sure: Array[float] = []
		var once := Time.get_ticks_usec()
		for i in range(9):
			await RenderingServer.frame_post_draw
			var simdi := Time.get_ticks_usec()
			sure.append((simdi - once) / 1000.0)
			once = simdi
		sure.sort()
		toplam += sure[4] * 0.5
	return toplam

func _ayikla(tag: String, chapter: int, p: Node3D) -> void:
	var map := get_first_node_in_group("karakol_map")
	var env: Environment = (map.get_node("WorldEnvironment") as WorldEnvironment).environment
	var tam := await _olc(p)
	print("AYIKLA %s yil=%d tam=%.1f" % [tag, chapter, tam])
	var yaz := func(ad: String) -> void:
		var ms: float = await _olc(p)
		print("AYIKLA %s yil=%d %s pay=%.1f ms (%%%.0f)" % [tag, chapter, ad, tam - ms, (tam - ms) / tam * 100.0])
	env.adjustment_enabled = false
	await yaz.call("renk_tablosu")
	env.adjustment_enabled = true
	env.glow_enabled = false
	await yaz.call("isima")
	env.glow_enabled = true
	for ad in ["Kul", "GokKubbesi"]:
		var dugum := map.find_child(ad, true, false) as Node3D
		if dugum != null:
			dugum.visible = false
			await yaz.call(ad)
			dugum.visible = true
	var insan: Array = get_nodes_in_group("enemies") + [p]
	for n in insan:
		n.visible = false
	await yaz.call("insanlar")
	for n in insan:
		n.visible = true
	var harita: Node3D = map.gercek
	var oteki: Array = []
	for mi in current_scene.find_children("*", "MeshInstance3D", true, false):
		if not harita.is_ancestor_of(mi) and mi.is_visible_in_tree() and not insan.any(func(n: Node) -> bool: return n.is_ancestor_of(mi)):
			oteki.append(mi)
	for mi in oteki:
		mi.visible = false
	await yaz.call("arac_ve_esya")
	for mi in oteki:
		mi.visible = true
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.set_meta("acikti", layer.visible)
		layer.visible = false
	await yaz.call("ekran_yazilari")
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = layer.get_meta("acikti")
	var mats: Array = harita.materials
	var eski := {}
	for mat in mats:
		eski[mat] = mat.shader
	var degis := func(ad: String, donustur: Callable) -> void:
		var bellek := {}
		for mat in mats:
			var kod: String = eski[mat].code
			if not bellek.has(kod):
				var yeni: String = donustur.call(kod)
				if yeni == kod:
					bellek[kod] = eski[mat]
				else:
					var sh := Shader.new()
					sh.code = yeni
					bellek[kod] = sh
			mat.shader = bellek[kod]
		await yaz.call(ad)
		for mat in mats:
			mat.shader = eski[mat]
	await degis.call("harita_pusu", func(k: String) -> String: return k.replace("	FOG = pus_al(CAMERA_POSITION_WORLD, wp);", ""))
	await degis.call("kisi_golgesi", func(k: String) -> String: return k.replace("#define GOVDE", "//"))
	await degis.call("bitki", func(k: String) -> String: return "shader_type spatial; void vertex(){ VERTEX = vec3(0.0); }" if k.contains("#define BITKI") else k)
	await degis.call("tel_ve_leke", func(k: String) -> String: return "shader_type spatial; void vertex(){ VERTEX = vec3(0.0); }" if k.contains("#define TEL") else k)
	await degis.call("harita_kaplamasi", func(_k: String) -> String: return "shader_type spatial; render_mode unshaded; uniform sampler2D alb : filter_linear_mipmap, repeat_enable; void fragment(){ ALBEDO = texture(alb, UV).rgb * 0.3; }")
	await degis.call("harita_hepsi", func(_k: String) -> String: return "shader_type spatial; void vertex(){ VERTEX = vec3(0.0); }")
