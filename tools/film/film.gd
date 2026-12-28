extends "res://scripts/validate_sim.gd"
## Tanıtım çekimi: oyunun kendisi, kendi ekranı ve kendi sesiyle; oyuncuyu deneme botu oynar.
## godot --write-movie kare/f.png --fixed-fps 30 --script res://_film.gd -- <bölüm> <dalga> <ısınma sn> <çekim sn> <tohum>
var smooth := 0.0

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var chapter := int(args[0])
	var net := root.get_node("NetworkManager")
	seed(int(args[4]))
	immortal = true
	net.chapter = chapter
	net.set_player_side("defense")
	Engine.set_meta("rn_anons_heard", true)
	root.get_node("SaveManager")._busy = true
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	for i in range(4):
		await physics_frame
	d = get_first_node_in_group("director")
	p = get_first_node_in_group("player")
	map = get_first_node_in_group("karakol_map")
	bag = p.get_node("InventoryManager")
	d.skip_intro()
	d.caches_found = 3
	d.restore_checkpoint({"stage": 1, "wave": int(args[1]) - 1, "active": false, "break": 1.0, "score": 2400, "kills": 9, "tasks": 255})
	yaw = p.rotation.y
	smooth = yaw
	var warm := float(args[2])
	var length := float(args[3])
	var at := 0.0
	var step := 1.0 / Engine.physics_ticks_per_second
	var filming := false
	while at < warm + length and not d.finished:
		_think(step)
		smooth = lerp_angle(smooth, yaw, 0.16)
		p.rotation.y = smooth
		p.health = maxf(p.health, 46.0)
		if at >= warm and not filming:
			filming = true
			RenderingServer.render_loop_enabled = true
			print("CEKIM ", Engine.get_frames_drawn(), " ", Engine.get_process_frames())
		await physics_frame
		at += step
	print("BITTI ", Engine.get_process_frames())
	quit(0)
