extends Node

## Centralized UI and progression sound effects manager using Kenney CC0 audio assets.

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

const SOUND_PATHS := {
	"click": "res://assets/audio/ui/click_002.ogg",
	"select": "res://assets/audio/ui/select_002.ogg",
	"open": "res://assets/audio/ui/open_002.ogg",
	"close": "res://assets/audio/ui/close_002.ogg",
	"tick": "res://assets/audio/ui/tick_001.ogg",
	"skill_up": "res://assets/audio/ui/maximize_006.ogg",
	"money": "res://assets/audio/ui/confirmation_004.ogg",
	"trust": "res://assets/audio/ui/confirmation_002.ogg",
	"sleep": "res://assets/audio/ui/minimize_006.ogg",
	"error": "res://assets/audio/ui/error_004.ogg",
	"level_complete": "res://assets/audio/ui/bong_001.ogg",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SOUND_PATHS:
		var path: String = SOUND_PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)

func play(sound_name: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if muted or not _streams.has(sound_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.volume_db = volume_db
			p.pitch_scale = pitch_scale
			p.play()
			return
	_players[0].stream = _streams[sound_name]
	_players[0].volume_db = volume_db
	_players[0].pitch_scale = pitch_scale
	_players[0].play()

func toggle_mute() -> bool:
	muted = not muted
	return muted
