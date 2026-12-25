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
