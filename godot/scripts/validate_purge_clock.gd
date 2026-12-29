extends SceneTree
const Clock:=preload("res://scripts/purge_clock.gd")
const Broadcast:=preload("res://scripts/world_broadcast.gd")
var status:String=""
var urgent:Array[String]=[]
var changed:Array[bool]=[]

func _initialize()->void:
	call_deferred("_test")

func _at(b:Node, day:int, hour:int, minute:int, second:int=0)->void:
	b._update_clock_at(day*Clock.DAY_SECONDS+hour*3600+minute*60+second-b.TURKEY_OFFSET_SECONDS)

func _test()->void:
	assert(Clock.WINDOW_LABEL=="19:00–07:00")
	assert(Clock.NIGHT_MINUTES==720)
	assert(not Clock.is_night(18*3600+59*60+59))
	assert(Clock.is_night(19*3600))
	assert(Clock.is_night(0))
	assert(Clock.is_night(7*3600-1))
	assert(not Clock.is_night(7*3600))
	assert(Clock.until_end(19*3600)==12*3600)
	assert(Clock.until_start(7*3600)==12*3600)
	assert(Clock.minute_label(Clock.mission_minute(0,420))=="19:00")
	assert(Clock.minute_label(Clock.mission_minute(175,420))=="00:00")
	assert(Clock.minute_label(Clock.mission_minute(210,420))=="01:00")
	assert(Clock.minute_label(Clock.mission_minute(420,420))=="06:59")
	assert(Clock.minute_label(Clock.mission_minute(900,420))=="06:59")
	assert(Clock.minute_label(Clock.mission_minute(0,420,0.0))=="06:00")
	assert(Clock.minute_label(Clock.mission_minute(0,420,.5))=="06:30")
	assert(Clock.minute_label(Clock.mission_minute(0,420,1.0,true))=="07:00")
	var b:=Broadcast.new()
	# Do not attach to SceneTree; no actual clock, network or live notification.
	b.broadcast_changed.connect(func(message:String,is_urgent:bool):
		if is_urgent: urgent.append(message)
		else: status=message)
	b.phase_changed.connect(func(value:bool):changed.append(value))
	_at(b,12,18,59,59); assert(not b.is_purge_night and status.ends_with("00:00:01"))
	_at(b,12,19,0); assert(b.is_purge_night and status.ends_with("12:00:00") and urgent.size()==1 and "19:00" in urgent[0])
	_at(b,12,23,59,59); assert(urgent.size()==1)
	_at(b,13,0,0); assert(b.is_purge_night and urgent.size()==1 and status.ends_with("07:00:00"))
	_at(b,13,6,59,59); assert(b.is_purge_night and urgent.size()==1 and status.ends_with("00:00:01"))
	_at(b,13,7,0); assert(not b.is_purge_night and urgent.size()==2 and "07:00" in urgent[1] and status.ends_with("12:00:00"))
	_at(b,13,7,0,1); assert(urgent.size()==2 and changed==[true,false])
	b.free()
	var director_script:=load("res://scripts/game_director.gd") as GDScript
	var d:Node=director_script.new()
	d.elapsed=0.0
	assert(Clock.minute_label(d._mission_clock_minute())=="19:00")
	d.elapsed=210.0
	assert(Clock.minute_label(d._mission_clock_minute())=="01:00")
	d.stage=d.Stage.EXTRACT; d.hold_left=float(d.plan.hold)*.5
	assert(Clock.minute_label(d._mission_clock_minute())=="06:30")
	d.finished=true;d.won=true
	assert(Clock.minute_label(d._mission_clock_minute())=="07:00")
	d.free()
	print("PURGE CLOCK RESULT failures=0: 19:00 start / midnight no false ending / 07:00 end / 12h window / campaign + dawn / deterministic broadcast")
	quit(0)
