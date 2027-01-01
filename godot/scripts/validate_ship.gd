extends SceneTree
## Isolated test profile only. Real engine menu -> mission; no production saves or network.
const YEARS := preload("res://scripts/purge_years.gd")
const Q := preload("res://scripts/graphics_quality.gd")
var failures:=0
var checks:=0
var capture:=false
var out: String
var p: Node3D
var director: Node
var spawner: Node

func _initialize()->void:
	if OS.get_environment("RN_TEST")!="1":
		quit(2)
		return
	out=OS.get_environment("RN_SHIP_SHOTS")
	capture=out!="" and DisplayServer.get_name()!="headless"
	_run.call_deferred()

func verify(ok:bool, text:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("SHIP CHECK: "+text)
	else:
		print("SHIP OK: ",text)

func frames(n:int)->void:
	for i in range(n):
		await process_frame

func load_map(chapter:int)->void:
	paused=false
	var net:=root.get_node("NetworkManager")
	net.chapter=chapter
	net.set_player_side("defense")
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(7)
	p=get_first_node_in_group("player")
	director=get_first_node_in_group("director")
	spawner=current_scene.get_node("EnemySpawner")
	spawner.timer=9999.0
	p.invulnerable=99999.0
	director.skip_intro()

func shot(name:String,pos:Vector3,yaw:float,pitch:float=0.0)->void:
	p.global_position=pos
	p.rotation.y=yaw
	p.get_node("CameraPivot").rotation.x=pitch
	await frames(10)
	if not capture:
		return
	var calls:=0.0
	var primitives:=0.0
	var start:=Time.get_ticks_usec()
	for i in range(12):
		await RenderingServer.frame_post_draw
		calls+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var fps:=12.0/((Time.get_ticks_usec()-start)/1000000.0)
	print("SHIP PERF ",name," quality=",Q.quality()," calls=",calls/12," primitives=",primitives/12," FPS=",fps)
	var image:=root.get_texture().get_image()
	if image != null:
		verify(image.save_png(out+"/"+name+".png")==OK,"render "+name)

func _run()->void:
	var quality:=int(OS.get_environment("RN_SHIP_QUALITY"))
	Q.save_quality(quality)
	verify(YEARS.plan(1).name=="KARAKOL OPERASYONU" and YEARS.plan(2).name=="SON FERİBOT","old year names")
	verify(YEARS.plan(YEARS.SHIP_CHAPTER).get("ship",false),"independent chapter")
	verify(YEARS.open_until()==1 and YEARS.is_open(YEARS.SHIP_CHAPTER),"new mission does not unlock annual progression")
	if capture:
		await load_map(2)
		await shot("before-harbor",Vector3(0,.2,20),0,-.05)
	var existing:=FileAccess.open("user://save_game.dat",FileAccess.WRITE)
	existing.store_string('{"sentinel":"existing annual slot"}')
	existing.close()
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(6)
	var menu:=current_scene
	menu._on_home_action("story")
	await frames(3)
	var found:=false
	for b in menu._years.find_children("*","Button",true,false):
		if "MAVİ UFUK" in b.text:
			found=true
			b.pressed.emit()
			break
	verify(found,"reachable ship button in story menu")
	await frames(4)
	verify(menu._chapter==YEARS.SHIP_CHAPTER,"briefing selected")
	menu._start_map("story")
	await scene_changed
	await frames(10)
	p=get_first_node_in_group("player")
	director=get_first_node_in_group("director")
	spawner=current_scene.get_node("EnemySpawner")
	verify(director.ship,"new ship map via actual menu")
	spawner.timer=9999.0
	p.invulnerable=99999.0
	director.skip_intro()
	await frames(8)
	var map:=get_first_node_in_group("karakol_map")
	verify(map.is_ship and current_scene.find_child("MaviUfuk",true,false)!=null,"ship geometry installed")
	verify(current_scene.find_child("AçıkDeniz",true,false)!=null,"visible ocean")
	verify(get_nodes_in_group("loot_containers").size()==3,"three accessible caches")
	verify(p._ship_view and p.get_node("CameraPivot/SpringArm3D").spring_length==0.0,"first person camera")
	verify(is_instance_valid(p._ship_weapon) and p._ship_weapon.visible,"existing textured game viewmodel")
	var routes:=0
	for body in get_nodes_in_group("loot_containers"):
		var a: Vector2i=map.ship_map._closest(p.global_position)
		var b: Vector2i=map.ship_map._closest(body.global_position)
		if map.ship_map.paths.get_id_path(a,b).size()>1:routes+=1
	verify(routes==3,"path from spawn to all caches")
	# Render real game views, no mock image.
	if capture:
		await shot("after-atrium",Vector3(0,.2,9.4),0,.10)
		await shot("after-corridor",Vector3(0,.2,26.4),0,.02)
		await shot("after-cabin",Vector3(-3.3,.2,17.4),PI*.5,0)
		await shot("after-restaurant",Vector3(0,.2,-13.3),0,.02)
		await shot("after-deck",Vector3(11.5,.2,22.0),-.42,.08)
		await shot("after-kitchen",Vector3(8.8,.2,-23.2),0,.01)
		await shot("after-stair",Vector3(5.65,3.37,-5.2),PI,.02)
	# Test persistence without destroying prior annual save.
	verify(root.get_node("SaveManager").save_game(),"ship save")
	verify(FileAccess.file_exists("user://save_ship.dat"),"separate ship slot")
	verify("existing annual slot" in FileAccess.get_file_as_string("user://save_game.dat"),"annual slot unchanged")
	# Exercise actual synthetic gamepad mapping: project controller code unchanged and camera pivot used.
	var old_yaw:float=p.rotation.y
	var old_pitch:float=p.get_node("CameraPivot").rotation.x
	# Same PadLook static method called by existing controller route.
	var pad_look:=preload("res://scripts/gamepad_look.gd")
	pad_look.apply_look(p,p.get_node("CameraPivot"),Vector2(.45,.35),2.8,.12,false)
	verify(absf(p.rotation.y-old_yaw)>.01 and absf(p.get_node("CameraPivot").rotation.x-old_pitch)>.01,"two-axis gamepad camera mapping")
	# Signed values preserve up/down and left/right, test platform helper both directions.
	var after_pitch:float=p.get_node("CameraPivot").rotation.x
	pad_look.apply_look(p,p.get_node("CameraPivot"),Vector2(-.45,-.60),2.8,.12,false)
	verify(p.get_node("CameraPivot").rotation.x>after_pitch,"right stick upward pitch")
	# Real motion/collision, not a teleport to the upper gallery.
	if not capture:
		p.global_position=Vector3(5.65,.20,5.3)
		p.rotation.y=0
		p.get_node("CameraPivot").rotation.x=0
		p.velocity=Vector3.ZERO
		Input.action_press("move_forward")
		for n in range(100):
			await physics_frame
		Input.action_release("move_forward")
		verify(p.global_position.y>2.7,"walkable stair ramp")
		p.global_position=Vector3(0,.20,6.3)
		p.velocity=Vector3.ZERO
	for box in get_nodes_in_group("loot_containers"):
		box.searched=true
	director.tick(.3)
	director.tick(.3)
	verify(director.stage==director.Stage.WAVES,"cache stage progresses")
	if not capture:
		director.tick(6.0)
		verify(director.wave==1 and director.wave_active,"first wave starts")
		for turn in range(100):
			await physics_frame
			if spawner.pending()==0:break
		verify(spawner.pending()==0 and director._wave_alive()>0,"wave enemies enter ship")
		# Check that a new ship save roundtrips independently from annual save.
		verify(root.get_node("SaveManager").save_game(),"ship checkpoint saved")
		var resume_data: Variant=JSON.parse_string(FileAccess.get_file_as_string("user://save_ship.dat"))
		verify(resume_data is Dictionary and int(resume_data.chapter)==YEARS.SHIP_CHAPTER,"ship checkpoint owns correct chapter")
		verify(root.get_node("SaveManager").resume(true),"resume from isolated ship save")
		await scene_changed
		await frames(12)
		p=get_first_node_in_group("player")
		director=get_first_node_in_group("director")
		verify(director.ship and director.stage==director.Stage.WAVES,"ship checkpoint roundtrip")
		verify("existing annual slot" in FileAccess.get_file_as_string("user://save_game.dat"),"annual slot unchanged after resume")
	# Validate record isolation without altering game rules or faking a full played wave.
	director._save_record(1200,true,2)
	verify(YEARS.stars_of(YEARS.SHIP_CHAPTER)==2 and YEARS.open_until()==1,"record isolation")
	verify("existing annual slot" in FileAccess.get_file_as_string("user://save_game.dat"),"old save survives")
	print("SHIP RESULT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
