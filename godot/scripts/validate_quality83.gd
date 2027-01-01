extends SceneTree
## Isolated real engine render/quality comparison, supported in baseline and final tree.
const YEARS := preload("res://scripts/purge_years.gd")
const Q := preload("res://scripts/graphics_quality.gd")
var failures := 0
var checks := 0
var chapter: int
var p: Node3D
var d: Node
var map: Node3D
var render := false
var updated := false
var grade := 1
var out := ""

func _initialize() -> void:
	if OS.get_environment("RN_TEST")!="1":
		quit(2)
		return
	out=OS.get_environment("RN_QUALITY_SHOTS")
	render=out!="" and DisplayServer.get_name()!="headless"
	updated=OS.get_environment("RN_QUALITY_VARIANT")!="before"
	grade=int(OS.get_environment("RN_QUALITY_LEVEL"))
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: print("QUALITY OK ",why)
	else:
		failures += 1
		push_error("QUALITY FAIL "+why)

func frames(n: int)->void:
	for i in range(n): await process_frame

func load_chapter(c: int) -> void:
	paused=false
	seed(73102+c)
	var net:=root.get_node("NetworkManager")
	net.chapter=c
	net.set_player_side("defense")
	root.get_node("SaveManager")._busy=false
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(8)
	p=get_first_node_in_group("player")
	d=get_first_node_in_group("director")
	map=get_first_node_in_group("karakol_map")
	if not is_instance_valid(p) or not is_instance_valid(d) or not is_instance_valid(map):
		check(false,"map load "+str(c))
		return
	current_scene.get_node("EnemySpawner").timer=9999.0
	p.invulnerable=99999.0
	d.skip_intro()
	await frames(6)
	check(int(d.plan.chapter)==c and get_nodes_in_group("loot_containers").size()==3,"chapter "+str(c)+" actual scene + caches")
	check(is_equal_approx(root.scaling_3d_scale,Q.render_scale(grade)),"chapter "+str(c)+" graphics viewport")
	if updated:
		var air:=map.get_node_or_null("QualityAtmosphere")
		check(is_instance_valid(air) and air.count>0 and air.get_node_or_null("AmbientAirBatch")!=null,"chapter "+str(c)+" quality air")
	d._phase_timer=0.0
	d._phase_label.modulate.a=0.0
	d._phase_band.modulate.a=0.0
	d._subtitle_timer=0.0
	d._subtitle.modulate.a=0.0
	d._lines.clear()

func shot(label: String, at: Vector3, yaw: float, pitch:float=.02) -> void:
	p.global_position=at
	p.rotation.y=yaw
	p.get_node("CameraPivot").rotation.x=pitch
	p.velocity=Vector3.ZERO
	await frames(8)
	if not render: return
	var calls:=0.0
	var tris:=0.0
	var start:=Time.get_ticks_usec()
	for i in range(6):
		await RenderingServer.frame_post_draw
		calls+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var fps:=6.0/maxf(.0001,(Time.get_ticks_usec()-start)/1000000.0)
	print("QUALITY PERF ",label," quality=",grade," calls=",calls/6.0," primitives=",tris/6.0," FPS=",fps)
	var img:=root.get_texture().get_image()
	check(img!=null and img.save_png(out+"/"+label+".png")==OK,"capture "+label)

func _run()->void:
	Q.save_quality(grade)
	if updated:
		save_camera(false)
	var source:=OS.get_environment("RN_QUALITY_CHAPTERS")
	if source=="": source="1,2,3,4,7,9001"
	var requested:=source.split(",",false)
	for requested_chapter in requested:
		chapter=int(requested_chapter)
		await load_chapter(chapter)
		if not is_instance_valid(p): continue
		var y:= Vector3(0,.2,1.5) if not map.is_harbor else Vector3(0,.2,6.0)
		var rot:= PI if not map.is_harbor else 0.0
		if map.is_ship: 
			y=Vector3(0,.2,9.4)
			rot=0.0
		await shot("year-%04d"%chapter,y,rot,.02)
		if render and chapter==9001:
			await shot("ship-deck",Vector3(11.5,.2,22.0),-.42,.08)
		if updated and not render and chapter==1:
			var yaw:=p.rotation.y
			var old_pitch:float=p.get_node("CameraPivot").rotation.x
			var pad:=preload("res://scripts/gamepad_look.gd")
			pad.apply_look(p,p.get_node("CameraPivot"),Vector2(.45,.35),2.8,.12,false)
			check(absf(p.rotation.y-yaw)>.01 and absf(p.get_node("CameraPivot").rotation.x-old_pitch)>.01,"both controller axes")
			var after_pitch:float=p.get_node("CameraPivot").rotation.x
			pad.apply_look(p,p.get_node("CameraPivot"),Vector2(-.45,-.60),2.8,.12,false)
			check(p.get_node("CameraPivot").rotation.x>after_pitch,"signed Y")
			p.toggle_crouch()
			check(p.crouched,"crouch")
			p.toggle_crouch()
			check(not p.crouched,"stand")
			var before:=p.global_position
			Input.action_press("move_forward")
			for i in range(30): await physics_frame
			Input.action_release("move_forward")
			check(p.global_position.distance_to(before)>.1,"movement")
			var sfx:=root.get_node("Sfx")
			check(sfx.stream("wet_step") is AudioStreamWAV and sfx.stream("deck_step") is AudioStreamWAV and sfx.stream("sea_air") is AudioStreamWAV,"new original ambience and Foley")
		if updated and not render and chapter==9001:
			check(p._ship_view and p.get_node("CameraPivot/SpringArm3D").spring_length==0.0,"ship first-person retained")
	if updated and not render:
		save_camera(true)
		await load_chapter(1)
		check(p._ship_view and p.get_node("CameraPivot/SpringArm3D").spring_length==0.0,"optional old-level first person")
		check(is_instance_valid(p._ship_weapon) and is_instance_valid(p._view_sleeve),"viewmodel and original sleeve")
		save_camera(false)
	elif updated and render and requested.has("1"):
		save_camera(true)
		await load_chapter(1)
		await shot("optional-fps-city",Vector3(0,.2,1.5),PI,.02)
		save_camera(false)
	if updated and requested.has("1"):
		await prop_menu()
	print("QUALITY RESULT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)


func save_camera(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://graphics_settings.cfg")
	cfg.set_value("graphics","first_person",on)
	cfg.save("user://graphics_settings.cfg")

# The new fictional props are checked through the real loadout menu and game.
func prop_menu()->void:
	var net:=root.get_node("NetworkManager")
	net.chapter=1
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(5)
	var menu:=current_scene
	for id in ["mt76","kartal50"]:
		menu._show_weapons(id)
		await frames(10)
		check(menu._weapon==id and is_instance_valid(menu._focus),"menu weapon "+id)
		if render:
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(out+"/weapon-menu-"+id+".png")==OK,"actual menu render "+id)
		menu._focus.pressed.emit()
		await frames(5)
		var key := "primary" if id=="mt76" else "weapon"
		check(root.get_node("PlayerProfile").loadout[key]==id,"equip menu "+id)
	save_camera(true)
	await load_chapter(1)
	check(p.primary_id=="mt76" and p.secondary_id=="kartal50","selected models entered game")
	check(p._ship_view and is_instance_valid(p._ship_weapon),"first person new primary")
	if render:
		await shot("weapon-in-game-mt76",Vector3(0,.2,1.5),PI,.02)
	p.equip_slot(1)
	for i in range(10): await process_frame
	check(p.current_gun_id()=="kartal50" and p._ship_weapon_id=="kartal50","secondary visual switch")
	if render:
		await shot("weapon-in-game-kartal50",Vector3(0,.2,1.5),PI,.02)
	var sfx:=root.get_node("Sfx")
	check(sfx.stream("mt76_fx") is AudioStreamWAV and sfx.stream("kartal_fx") is AudioStreamWAV,"fictional new sound streams")
	save_camera(false)
