extends Node
## Gecenin müziği: sakin, dalga ve lider parçaları arasında yumuşak geçiş. Açılış anonsu sürerken
## susar; anons ve kendi müziği olduğu gibi çalar.

const DIR := "res://assets/audio/gercek/"
const TRACKS := {"calm": ["muzik_sakin.ogg", -13.0], "wave": ["muzik_dalga.ogg", -10.0], "boss": ["muzik_lider.ogg", -9.0]}
const FADE := 26.0
var state := ""
var _players := {}

static func ensure_bus() -> int:
	var index := AudioServer.get_bus_index("Muzik")
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, "Muzik")
		var config := ConfigFile.new()
		config.load("user://settings.cfg")
		set_level(float(config.get_value("audio", "music", 0.8)))
	return index

static func set_level(value: float) -> void:
	var index := AudioServer.get_bus_index("Muzik")
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
		AudioServer.set_bus_mute(index, value <= 0.01)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_bus()

func play(next: String) -> void:
	state = next
	if next == "" or _players.has(next):
		return
	var p := AudioStreamPlayer.new()
	var track := load(DIR + str(TRACKS[next][0])) as AudioStream
	if track is AudioStreamOggVorbis:
		(track as AudioStreamOggVorbis).loop = true
	p.stream = track
	p.bus = "Muzik"
	p.volume_db = -50.0
	add_child(p)
	_players[next] = p

func sting(file: String, volume_db := -4.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(DIR + file)
	p.bus = "Muzik"
	p.volume_db = volume_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _process(delta: float) -> void:
	for key in _players:
		var p: AudioStreamPlayer = _players[key]
		var goal := float(TRACKS[key][1]) if key == state else -50.0
		p.volume_db = move_toward(p.volume_db, goal, FADE * delta * (1.6 if key == state else 1.0))
		if key == state and not p.playing:
			p.play()
		elif key != state and p.playing and p.volume_db <= -49.0:
			p.stop()
