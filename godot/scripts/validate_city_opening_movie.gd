extends SceneTree
## Deterministic real Godot scene capture, with the app's actual city geometry,
## timeline and overlays. It never samples a still-image slideshow.
const FPS:=24.0
const FRAMES:=528
var intro:Node
var frame:=0
var started:=false

func _initialize()->void:
	call_deferred("_start")

func _start()->void:
	intro=(load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(intro)
	current_scene=intro
	await process_frame
	intro.set_process(false)
	intro.get("_anons").stop()
	intro.get("_bed").stop()
	# Avoid shipping UI controls burned into the video; mobile draws its own ATLA.
	intro.get("_skip").hide()
	intro._set_timeline(0.0)
	await RenderingServer.frame_post_draw
	started=true
	print("REAL CITY MOVIE CAPTURE START 528 FRAMES 24FPS")

func _process(_delta:float)->bool:
	if not started: return false
	intro._set_timeline(float(frame)/FPS)
	frame+=1
	if frame>=FRAMES:
		print("REAL CITY MOVIE CAPTURE COMPLETE 528 FRAMES")
		return true
	return false
