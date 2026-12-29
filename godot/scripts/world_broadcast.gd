extends Node
## Daily shared-world clock (Turkey UTC+3). Clients derive identical phase from Unix time.
signal broadcast_changed(message: String, urgent: bool)
signal phase_changed(is_purge: bool)

const Clock := preload("res://scripts/purge_clock.gd")
const TURKEY_OFFSET_SECONDS := 3 * 60 * 60
const PURGE_START := Clock.START_SECONDS
const PURGE_END := Clock.END_SECONDS
var is_purge_night := false
var _phase_known := false
var _last_second := -1
var _last_announcement_key := ""
var _last_news_minute := -1

func _ready() -> void:
	_last_second = int(Time.get_unix_time_from_system())
	_update_clock_at(_last_second)

func _process(_delta: float) -> void:
	var now := int(Time.get_unix_time_from_system())
	if now == _last_second:
		return
	_last_second = now
	_update_clock_at(now)

func _update_clock() -> void:
	_update_clock_at(int(Time.get_unix_time_from_system()))

## Explicit time input allows boundary regression without changing device time.
func _update_clock_at(unix_seconds:int) -> void:
	var local_seconds := unix_seconds + TURKEY_OFFSET_SECONDS
	var seconds_today := posmod(local_seconds, Clock.DAY_SECONDS)
	var day_number := floori(float(local_seconds) / float(Clock.DAY_SECONDS))
	var night_now := Clock.is_night(seconds_today)
	var was_night := is_purge_night
	var previously_known := _phase_known
	_phase_known=true
	if night_now != is_purge_night:
		is_purge_night = night_now
		phase_changed.emit(is_purge_night)
	var until_start := Clock.until_start(seconds_today)
	var until_end := Clock.until_end(seconds_today)
	if night_now:
		# Midnight does not end the event or start a new event; key is the
		# calendar date on which this particular fictional night began.
		var key := "start_%d" % Clock.night_start_day(seconds_today,day_number)
		if _last_announcement_key != key:
			_last_announcement_key=key
			_announce("DİKKAT. RESET NIGHT ARINMA DÖNEMİ %s'DA BAŞLAMIŞTIR. Normal şehir hayatı %s'YE KADAR durmuştur." % [Clock.START_LABEL,Clock.END_LABEL],true)
		_set_status("ARINMA AKTİF  •  BİTİŞE " + _format_time(until_end))
	else:
		# Announce completion only on the real 07:00 boundary, not midnight.
		var morning_key:="end_%d" % day_number
		if ((previously_known and was_night) or (not previously_known and seconds_today>=PURGE_END and seconds_today<PURGE_END+60)) and _last_announcement_key!=morning_key:
			_last_announcement_key=morning_key
			_announce("RESET NIGHT ARINMA DÖNEMİ SONA ERMİŞTİR. Saat %s. Kurmaca şehirde günlük hayat yeniden başlamıştır." % Clock.END_LABEL,true)
		_set_status("NORMAL HAYAT  •  ARINMAYA " + _format_time(until_start))
		var minute := floori(float(local_seconds)/60.0)
		var day_minute:=floori(float(seconds_today)/60.0)
		if minute != _last_news_minute and seconds_today >= 12 * 60 * 60 and seconds_today < PURGE_START and day_minute % 30 == 0:
			_last_news_minute=minute
			var remaining_hours:=ceili(float(until_start)/3600.0)
			if remaining_hours<=6:
				_announce("Son dakika. Bu yılki RESET NIGHT arınmasına %d saatten az süre kaldı. Başlangıç saati %s, şafak %s." % [remaining_hours,Clock.START_LABEL,Clock.END_LABEL],false)

func _format_time(total_seconds: int) -> String:
	var hours := int(total_seconds / 3600)
	var minutes := int((total_seconds % 3600) / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]

func _set_status(value: String) -> void:
	broadcast_changed.emit(value, false)

func _announce(value: String, urgent: bool) -> void:
	broadcast_changed.emit(value, urgent)

func _status_for(seconds_today:int)->String:
	if Clock.is_night(seconds_today):
		return "ARINMA AKTİF  •  BİTİŞE " + _format_time(Clock.until_end(seconds_today))
	return "NORMAL HAYAT  •  ARINMAYA " + _format_time(Clock.until_start(seconds_today))

func current_status() -> String:
	var local_seconds := posmod(int(Time.get_unix_time_from_system()) + TURKEY_OFFSET_SECONDS, Clock.DAY_SECONDS)
	return _status_for(local_seconds)
