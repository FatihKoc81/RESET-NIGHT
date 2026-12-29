extends RefCounted
## One fictional night schedule for the daily world, campaign clock, radio and UI.
## 19:00 inclusive — next day 07:00 exclusive, fixed Turkey UTC+3.
const START_HOUR:=19
const END_HOUR:=7
const START_SECONDS:=START_HOUR*3600
const END_SECONDS:=END_HOUR*3600
const DAY_SECONDS:=86400
const DAY_MINUTES:=1440
const START_MINUTE:=START_HOUR*60
const END_MINUTE:=END_HOUR*60
const NIGHT_MINUTES:=720
const START_LABEL:="19:00"
const END_LABEL:="07:00"
const WINDOW_LABEL:="19:00–07:00"

static func is_night(seconds_today:int)->bool:
	var s:=posmod(seconds_today,DAY_SECONDS)
	return s>=START_SECONDS or s<END_SECONDS

static func until_start(seconds_today:int)->int:
	return posmod(START_SECONDS-seconds_today,DAY_SECONDS)

static func until_end(seconds_today:int)->int:
	return posmod(END_SECONDS-seconds_today,DAY_SECONDS)

static func night_start_day(seconds_today:int,day_number:int)->int:
	return day_number-1 if posmod(seconds_today,DAY_SECONDS)<END_SECONDS else day_number

static func minute_label(minute:int)->String:
	var m:=posmod(minute,DAY_MINUTES)
	return "%02d:%02d" % [floori(float(m)/60.0),m%60]

static func before_start(minutes:int)->String:
	return minute_label(START_MINUTE-maxi(0,minutes))

## Keep prior mission difficulty and actual objective pacing. Campaign's
## nominal elapsed time compresses 12 fictional hours, final hold represents
## the final fictional hour, and daylight arrives only on objective completion.
## No cap wrap to a second night even if a mission takes longer than nominal.
static func mission_minute(elapsed:float,nominal_duration:float,dawn_progress:float=-1.0,complete:=false)->int:
	if complete: return END_MINUTE
	var progress:=clampf(elapsed/maxf(1.0,nominal_duration),0.0,1.0)
	var advanced:=mini(NIGHT_MINUTES-1,floori(progress*float(NIGHT_MINUTES)))
	if dawn_progress>=0.0:
		var dawn:=clampf(dawn_progress,0.0,1.0)
		var final_hour:=mini(NIGHT_MINUTES-1,NIGHT_MINUTES-60+floori(dawn*60.0))
		advanced=maxi(advanced,final_hour)
	return posmod(START_MINUTE+advanced,DAY_MINUTES)
