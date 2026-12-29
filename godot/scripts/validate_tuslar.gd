extends SceneTree
## Yalnız geçici bir test profiliyle kullanın.
const L := preload("res://scripts/tus_duzeni.gd")
var failed := 0
var count := 0

func _initialize() -> void:
	if OS.get_environment("RN_TEST") != "1":
		quit(2)
		return
	call_deferred("run")

func check(ok: bool, name: String) -> void:
	count += 1
	if not ok:
		push_error(name)
		failed += 1
	else:
		print("OK ",name)

func touch(at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = at
	event.pressed = pressed
	return event

func run() -> void:
	root.size = Vector2i(2400,1080)
	var view := Vector2(1600,720)
	var defaults := L.read()
	for width in [1280,1600]:
		for slot in [0,1]:
			var dims := Vector2(width,720)
			var safe := Vector2(37,24)
			var points := L.standard(dims,safe,slot)
			var good := true
			for key in points:
				if not L.valid(key,points[key],points,dims,safe):
					print(key," ",points[key])
					good = false
			check(good,"safe %s preset %s" % [width,slot])
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	for i in 5:
		await process_frame
	current_scene._show_controls()
	current_scene._show_editor()
	await process_frame
	var editor := current_scene.get_node("TusEditor")
	var start: Vector2 = editor.icons.fire.get_global_rect().get_center()
	check(start.distance_to(view - Vector2(149.6,153.6)) < 0.5,"default fire position")
	editor._input(touch(start,true))
	var event := InputEventScreenDrag.new()
	event.index = 2
	event.position = Vector2(1250,340)
	editor._input(event)
	editor._input(touch(event.position,false))
	var want := event.position
	check(editor.icons.fire.get_global_rect().get_center().distance_to(want) < 0.5,"drag and release")
	editor._adjust(0.1,-0.2)
	check(is_equal_approx(editor.points.fire.z,66) and is_equal_approx(editor.icons.fire.modulate.a,0.8),"size and alpha")
	editor._take(want,4)
	editor._drag(Vector2(1400,200),2)
	check(editor.icons.fire.get_global_rect().get_center().distance_to(want) < 0.5,"second finger ignored")
	editor._drag(editor.icons.bat.get_global_rect().get_center(),4)
	check(editor.bad and editor.icons.fire.get_global_rect().get_center().distance_to(want) < 0.5,"overlap blocked")
	editor._next()
	check(editor.points.focus.y <= 200 and editor.points.fire.z == 60,"independent preset")
	editor._next()
	editor._save()
	await process_frame
	var saved := L.read()
	var custom := L.layout(saved,view,Vector2.ZERO)
	check(absf(custom.fire.x - want.x) < 0.5 and is_equal_approx(custom.fire.z,66),"durable values")
	current_scene._show_editor()
	await process_frame
	var other := current_scene.get_node("TusEditor")
	other._reset()
	check(other.points.fire.z == 60,"reset current draft")
	other.finished.emit()
	check(L.read() == saved,"cancel preserves file")
	root.get_node("NetworkManager").chapter = 1
	Engine.set_meta("rn_anons_heard",true)
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	for i in 4:
		await process_frame
	var hud := get_first_node_in_group("hud")
	check(hud._gun.get_global_rect().get_center().distance_to(want) < 0.5 and is_equal_approx(hud._gun.modulate.a,0.8),"in-game HUD matches preview")
	check(hud._gun._hit(want) and not hud._gun._hit(start),"moved touch region")
	L.write(defaults)
	paused = false
	current_scene.queue_free()
	for i in 5:
		await process_frame
	print("LAYOUT RESULT checks=",count," failures=",failed)
	quit(0 if failed == 0 else 1)
